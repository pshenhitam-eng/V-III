#!/usr/bin/env bash
# Regression test untuk oc-switch + mcp-setup.
# Fokus pada bug yang pernah diperbaiki: validasi versi, symlink aktif,
# config rusak, MCP, izin backup, dan stripping JSONC.
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OC="$DIR/oc-switch"
MCP="$DIR/mcp-setup.py"
S="$(mktemp -d "${TMPDIR:-/tmp}/oc-switch-test.XXXXXX")"
trap 'rm -rf "$S"' EXIT

export HOME="$S/home"
mkdir -p "$HOME"

pass=0; fail=0
ok()  { pass=$((pass+1)); echo "PASS: $1"; }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }

mkver() {
  local v="$1"
  mkdir -p "$HOME/.opencode/versions/$v"
  printf '#!/bin/sh\necho "opencode-%s"\n' "$v" > "$HOME/.opencode/versions/$v/opencode"
  chmod +x "$HOME/.opencode/versions/$v/opencode"
}
mkver 1.0.0; mkver 2.0.0

# 1. list
out=$("$OC" list 2>&1)
if grep -q "1.0.0" <<<"$out" && grep -q "2.0.0" <<<"$out"; then ok "list"; else bad "list: $out"; fi

# 2. use + current + shim
"$OC" use 2.0.0 >/dev/null 2>&1
out=$("$OC" current 2>&1)
if grep -q "2.0.0" <<<"$out"; then ok "use/current"; else bad "use/current: $out"; fi
out=$("$HOME/.opencode/bin/opencode2" 2>&1)
if [[ "$out" == "opencode-2.0.0" ]]; then ok "shim"; else bad "shim: $out"; fi

# 3. remove versi aktif -> symlink bersih
"$OC" remove 2.0.0 >/dev/null 2>&1
if [[ ! -e "$HOME/.opencode/bin/opencode" && ! -L "$HOME/.opencode/bin/opencode" ]]; then
  ok "remove aktif: symlink bersih"
else
  bad "remove aktif: symlink tertinggal"
fi
out=$("$OC" current 2>&1)
if grep -q "Belum ada" <<<"$out"; then ok "current setelah remove"; else bad "current setelah remove: $out"; fi

# 4. path traversal ditolak
mkdir -p "$HOME/.config/x"; touch "$HOME/.config/x/penting"
"$OC" remove ../../.config >/dev/null 2>&1; rc=$?
if [[ $rc -ne 0 && -f "$HOME/.config/x/penting" ]]; then ok "traversal ditolak"; else bad "traversal (rc=$rc)"; fi

# 5. versi invalid ditolak sebelum unduh
out=$("$OC" install abc 2>&1); rc=$?
if [[ $rc -ne 0 ]] && grep -q "tidak valid" <<<"$out"; then ok "install versi invalid"; else bad "install versi invalid (rc=$rc)"; fi

# 6. help tanpa efek samping
rm -rf "$HOME/.opencode"
"$OC" help >/dev/null 2>&1
if [[ ! -d "$HOME/.opencode" ]]; then ok "help tanpa mkdir"; else bad "help membuat folder"; fi

# 7. HOME dengan spasi -> shim tetap benar
SP="$S/rumah saya"
mkdir -p "$SP/.opencode/versions/1.0.0"
printf '#!/bin/sh\necho ok-spasi\n' > "$SP/.opencode/versions/1.0.0/opencode"
chmod +x "$SP/.opencode/versions/1.0.0/opencode"
HOME="$SP" "$OC" use 1.0.0 >/dev/null 2>&1
out=$("$SP/.opencode/bin/opencode2" 2>&1)
if [[ "$out" == "ok-spasi" ]]; then ok "shim path berspasi"; else bad "shim spasi: $out"; fi

# 8. config gagal diparse tidak ditimpa
CFG="$S/cfg/opencode.jsonc"; mkdir -p "$S/cfg"
printf '\xef\xbb\xbf{"model":"lama","providers":{"x":1}}\n' > "$CFG"
OPENCODE_CONFIG="$CFG" "$OC" model use baru >/dev/null 2>&1; rc=$?
if [[ $rc -ne 0 ]] && grep -q '"lama"' "$CFG"; then ok "parse gagal: config utuh"; else bad "parse gagal: config berubah (rc=$rc)"; fi

# 9. fallback tidak memilih model berbayar
FAKE="$S/fakebin"; mkdir -p "$FAKE"
printf '#!/bin/sh\nprintf "%%s\\n" opencode/berbayar-satu opencode/berbayar-dua\n' > "$FAKE/opencode"
chmod +x "$FAKE/opencode"
CFG2="$S/cfg2/opencode.json"; mkdir -p "$S/cfg2"
echo '{"model":"opencode/berbayar-satu"}' > "$CFG2"
out=$(PATH="$FAKE:$PATH" OPENCODE_CONFIG="$CFG2" "$OC" model fallback 2>&1); rc=$?
if [[ $rc -ne 0 ]] && grep -q 'berbayar-satu' "$CFG2"; then ok "fallback menolak model berbayar"; else bad "fallback: rc=$rc out=$out"; fi

# 10. MCP local -> remote membersihkan command/environment
CFG3="$S/cfg3/opencode.json"; mkdir -p "$S/cfg3"
cat > "$CFG3" <<'JSON'
{"mcp":{"servers":{"opencode_console":{"type":"local","command":["node","s.js"],"environment":{"TOKEN":"x"},"disabled":true}}}}
JSON
OPENCODE_CONFIG="$CFG3" python3 "$MCP" "opencode_console|https://opencode.ai/console/mcp" >/dev/null 2>&1
if python3 - "$CFG3" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
e=d["mcp"]["servers"]["opencode_console"]
assert e["type"]=="remote" and "command" not in e and "environment" not in e and e["disabled"] is False, e
PY
then ok "MCP local->remote bersih"; else bad "MCP local->remote"; fi

# 11. oauth:false + headers dipertahankan
CFG4="$S/cfg4/opencode.json"; mkdir -p "$S/cfg4"
cat > "$CFG4" <<'JSON'
{"mcp":{"servers":{"opencode_console":{"type":"remote","url":"https://opencode.ai/console/mcp","oauth":false,"headers":{"X":"y"}}}}}
JSON
OPENCODE_CONFIG="$CFG4" python3 "$MCP" "opencode_console|https://opencode.ai/console/mcp" >/dev/null 2>&1
if python3 - "$CFG4" <<'PY'
import json,sys
e=json.load(open(sys.argv[1]))["mcp"]["servers"]["opencode_console"]
assert e.get("oauth") is False and e.get("headers")=={"X":"y"}, e
PY
then ok "oauth:false + headers dipertahankan"; else bad "oauth:false + headers"; fi

# 12. mcp bertipe salah tidak traceback
CFG5="$S/cfg5/opencode.json"; mkdir -p "$S/cfg5"; echo '{"mcp":null}' > "$CFG5"
out=$(OPENCODE_CONFIG="$CFG5" python3 "$MCP" "opencode_console|https://opencode.ai/console/mcp" 2>&1); rc=$?
if [[ $rc -eq 0 ]] && ! grep -q Traceback <<<"$out"; then ok "mcp:null tidak crash"; else bad "mcp:null rc=$rc out=$out"; fi

# 13. backup mempertahankan izin 600
CFG6="$S/cfg6/opencode.json"; mkdir -p "$S/cfg6"; chmod 700 "$S/cfg6"
echo '{"mcp":{"servers":{"opencode_console":{"type":"remote","url":"lama"}}}}' > "$CFG6"
chmod 600 "$CFG6"
OPENCODE_CONFIG="$CFG6" python3 "$MCP" "opencode_console|https://opencode.ai/console/mcp" >/dev/null 2>&1
perm=$(stat -c %a "$CFG6.bak" 2>/dev/null)
if [[ "$perm" == "600" ]]; then ok "backup tetap 600"; else bad "backup perm=$perm"; fi

# 14. strip JSONC tidak merusak string
if python3 - "$MCP" <<'PY'
import importlib.util, json, sys
spec = importlib.util.spec_from_file_location("m", sys.argv[1])
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
d = json.loads(m.strip_jsonc('{"a": "halo, ] dunia", "b": [1,2,],}'))
assert d["a"] == "halo, ] dunia", d
assert d["b"] == [1,2], d
PY
then ok "strip JSONC aman di dalam string"; else bad "strip JSONC"; fi

# 15. prompt diawali '-' tidak diteruskan sebagai opsi CLI
FAKE2="$S/fakebin2"; mkdir -p "$FAKE2"
cat > "$FAKE2/opencode" <<'SH'
#!/bin/sh
if [ "$1" = "api" ] && [ "$2" = "get" ]; then
  echo '{"data":[{"id":"build","description":"build agent"},{"id":"tomivier","description":"persona indonesia"}]}'
  exit 0
fi
if [ "$1" = "run" ]; then
  printf '%s\n' "$@" > "$ASK_LOG"
  echo "jawaban palsu"
  exit 0
fi
exit 0
SH
chmod +x "$FAKE2/opencode"
CFG7="$S/cfg7/opencode.json"; mkdir -p "$S/cfg7"
echo '{"default_agent":"build","model":"opencode/free-x"}' > "$CFG7"
ASK_LOG="$S/ask.log"
PATH="$FAKE2:$PATH" ASK_LOG="$ASK_LOG" OPENCODE_CONFIG="$CFG7" "$OC" ask --help >/dev/null 2>&1
if [[ "$(tail -n 1 "$ASK_LOG" 2>/dev/null)" == " --help" ]]; then
  ok "prompt '-' tidak jadi opsi"
else
  bad "prompt '-' jadi opsi: $(tail -n 1 "$ASK_LOG" 2>/dev/null)"
fi

echo "== $pass lulus, $fail gagal =="
[[ $fail -eq 0 ]]
