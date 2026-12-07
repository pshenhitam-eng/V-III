#!/usr/bin/env bash
# OpenCode v3 installer — rantai versi V2 -> V1, turun sampai batas 1.16.0.
#
# File mandiri: tidak memerlukan mcp-setup.py terpisah
# URL lokal: http://tomivier.202.67.45.36.nip.io/v3/install-standalone.sh
# Bukan endpoint resmi opencode.ai (milik Anomaly; /v3/install di sana 404).
#
# Rantai: ambil semua rilis stabil >= 1.16.0 dari dua paket npm:
#   - @opencode/cli-<target>        (V2, 2.x)
#   - @opencode-ai/cli-<target>     (V1, 1.x)
# lalu coba dari versi terbaru ke bawah sampai 1.16.0 (atau yang terendah
# benar-benar tersedia di registry).

set -euo pipefail

SCRIPT_SOURCE="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SOURCE" 2>/dev/null || echo .)" && pwd -P)"
BASE="https://opencode.ai"
REGISTRY="https://registry.npmjs.org"
INSTALL_DIR="${OPENCODE_INSTALL_DIR:-${HOME}/.opencode/bin}"
V2_SCOPE="@opencode"
V1_SCOPE="@opencode-ai"
MIN_VERSION="1.16.0"

MUTED='\033[0;2m'
RED='\033[0;31m'
ORANGE='\033[38;5;214m'
NC='\033[0m'

msg()  { echo -e "${MUTED}$1${NC}"; }
warn() { echo -e "${ORANGE}$1${NC}" >&2; }
die()  { echo -e "${RED}ERROR: $1${NC}" >&2; exit 1; }

print_banner() {
  echo -e ""
  echo -e "${MUTED}█▀▀█ █▀▀█ █▄▄█ ▀█▀ █  █ ▀█▀ █▀▀▀ █▀▀█${NC}"
  echo -e "${MUTED}  █  █░░█ █▀▀█  █  █  █  █  █▀▀  █▀▀▄${NC}"
  echo -e "${MUTED}  ▀  ▀▀▀▀ ▀  ▀  ▀   ▀▀   ▀  ▀▀▀▀ ▀  ▀${NC}"
  echo -e ""
}

usage() {
  cat <<EOF
OpenCode v3 installer (V2 -> V1, turun sampai 1.16.0)

Usage: install.sh [options]

Options:
  -h, --help              Bantuan ini
  -v, --version <v>       Mulai dari versi ini, lalu turun ke bawah
  -d, --dir <path>        Folder instalasi custom (default: $HOME/.opencode/bin)
                          Bisa juga lewat env OPENCODE_INSTALL_DIR
      --list              Tampilkan rantai versi, jangan pasang
      --no-modify-path    Jangan ubah file shell config
      --skip-mcp          Lewati setup MCP bawaan
      --mcp-only          Hanya setup MCP (tanpa pasang CLI)

Contoh:
  curl -fsSL http://tomivier.202.67.45.36.nip.io/v3/install | bash
  curl -fsSL .../v3/install | bash -s -- --version 2.3.0
  curl -fsSL .../v3/install | bash -s -- --dir /opt/opencode/bin
  curl -fsSL .../v3/install | bash -s -- --list
EOF
}

start_version=""
custom_dir=""
list_only=false
no_modify_path=false
skip_mcp=false
mcp_only=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -v|--version)
      [[ -n "${2:-}" ]] || die "--version butuh argumen"
      start_version="${2#v}"
      if [[ "$start_version" == 3.* ]]; then
        msg "Catatan: rilis 3.x belum tersedia; alias ke rilis terbaru 2.x."
        start_version=""
      fi
      shift 2 ;;
    -d|--dir)
      [[ -n "${2:-}" ]] || die "--dir butuh argumen"
      custom_dir="$2"; shift 2 ;;
    --list) list_only=true; shift ;;
    --no-modify-path) no_modify_path=true; shift ;;
    --skip-mcp) skip_mcp=true; shift ;;
    --mcp-only) mcp_only=true; shift ;;
    *) warn "Opsi tidak dikenal: $1"; shift ;;
  esac
done

if [[ -n "$start_version" ]] && ! [[ "$start_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  die "Format versi tidak valid: $start_version (contoh: 2.3.0)"
fi

if [[ -n "$custom_dir" ]]; then
  INSTALL_DIR="$custom_dir"
fi
if [[ "$INSTALL_DIR" == "~" || "$INSTALL_DIR" == "~/"* ]]; then
  INSTALL_DIR="${HOME}${INSTALL_DIR#\~}"
fi
if [[ "$INSTALL_DIR" != /* ]]; then
  INSTALL_DIR="$PWD/$INSTALL_DIR"
fi
if ! mkdir -p "$INSTALL_DIR" 2>/dev/null; then
  die "Gagal membuat folder: $INSTALL_DIR (mungkin butuh sudo atau izin tulis)"
fi
INSTALL_DIR="$(cd "$INSTALL_DIR" && pwd -P)"
if [[ ! -w "$INSTALL_DIR" ]]; then
  die "Folder tidak bisa ditulis: $INSTALL_DIR"
fi

command -v curl >/dev/null || die "curl diperlukan"
command -v tar >/dev/null || die "tar diperlukan"
command -v python3 >/dev/null || die "python3 diperlukan untuk mengurutkan versi"

detect_target() {
  local raw_os arch combo
  raw_os="$(uname -s)"
  case "$raw_os" in
    Darwin*) os="darwin" ;;
    Linux*) os="linux" ;;
    MINGW*|MSYS*|CYGWIN*) os="windows" ;;
    *) die "OS tidak didukung: $raw_os" ;;
  esac
  arch="$(uname -m)"
  if [[ "$arch" == "aarch64" ]]; then arch="arm64"; fi
  if [[ "$arch" == "x86_64" ]]; then arch="x64"; fi

  local needs_baseline=false is_musl=false
  if [[ "$arch" == "x64" && "$os" == "linux" ]]; then
    if ! grep -qwi avx2 /proc/cpuinfo 2>/dev/null; then needs_baseline=true; fi
  fi
  if [[ "$os" == "linux" ]]; then
    if [[ -f /etc/alpine-release ]]; then is_musl=true; fi
    if command -v ldd >/dev/null 2>&1; then
      if ldd --version 2>&1 | grep -qi musl; then is_musl=true; fi
    fi
  fi

  combo="$os-$arch"
  case "$combo" in
    linux-x64|linux-arm64|darwin-x64|darwin-arm64|windows-x64|windows-arm64) ;;
    *) die "OS/Arsitektur tidak didukung: $combo" ;;
  esac

  TARGET="$combo"
  if [[ "$needs_baseline" == true ]]; then TARGET="$TARGET-baseline"; fi
  if [[ "$is_musl" == true ]]; then TARGET="$TARGET-musl"; fi
}

# Cetak: <version> <package> untuk semua rilis stabil >= MIN_VERSION,
# diurutkan menurun (V2 dulu, lalu V1).
build_chain() {
  python3 - "$TARGET" "$V2_SCOPE" "$V1_SCOPE" "$MIN_VERSION" "$start_version" <<'PY'
import json, re, sys, time, urllib.request

target, v2_scope, v1_scope, min_v, start = sys.argv[1:6]

def parse(v):
    m = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)", v)
    return tuple(map(int, m.groups())) if m else None

minimum = parse(min_v)
ceiling = parse(start) if start else None

rows = []
for scope, tag in ((v2_scope, "v2"), (v1_scope, "v1")):
    package = f"{scope}/cli-{target}"
    url = "https://registry.npmjs.org/" + package.replace("/", "%2f")
    data = None
    err = None
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=20) as r:
                data = json.load(r)
            break
        except Exception as e:
            err = e
            time.sleep(1 + attempt)
    if data is None:
        print(f"# gagal membaca {package}: {err}", file=sys.stderr)
        continue
    for version in data.get("versions", {}):
        key = parse(version)
        if key is None or key < minimum:
            continue
        if ceiling is not None and key > ceiling:
            continue
        rows.append((key, version, package))

seen = set()
for key, version, package in sorted(rows, key=lambda r: r[0], reverse=True):
    if version in seen:
        continue
    seen.add(version)
    print(f"{version} {package}")
PY
}

download_and_install() {
  local version="$1" package="$2" escaped tarball tmp
  escaped="${package//\//%2f}"
  tarball="$REGISTRY/$escaped/-/cli-$TARGET-$version.tgz"

  local code
  code="$(curl -fsSL --retry 3 --max-time 60 -o /dev/null -w '%{http_code}' "$tarball" || true)"
  if [[ "$code" != "200" ]]; then
    warn "  $version ($package): tidak tersedia ($code), lanjut ke versi bawahnya."
    return 1
  fi

  msg "  $version ($package): tersedia, mengunduh ..."
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  curl -fsSL --retry 3 --max-time 120 "$tarball" -o "$tmp/cli.tgz" || return 1
  tar -xzf "$tmp/cli.tgz" -C "$tmp" || return 1

  local binary="$tmp/package/bin/opencode"
  if [[ ! -f "$binary" ]]; then
    # Paket V1 lama memakai nama binary berbeda (mis. bin/lildax).
    binary="$(find "$tmp/package/bin" -maxdepth 1 -type f -perm -u+x 2>/dev/null | head -n 1)"
    [[ -n "$binary" ]] || binary="$(find "$tmp/package/bin" -maxdepth 1 -type f 2>/dev/null | head -n 1)"
  fi
  [[ -n "$binary" && -f "$binary" ]] || { warn "  binary tidak ditemukan di paket"; return 1; }

  # Ganti atomik: aman walau binary lama sedang dieksekusi.
  cp "$binary" "$INSTALL_DIR/opencode.new" || return 1
  chmod 755 "$INSTALL_DIR/opencode.new" || return 1
  mv -f "$INSTALL_DIR/opencode.new" "$INSTALL_DIR/opencode" || return 1
  cat > "$INSTALL_DIR/opencode2.new" <<'EOF'
#!/bin/sh
exec "$(dirname "$0")/opencode" "$@"
EOF
  chmod 755 "$INSTALL_DIR/opencode2.new" || return 1
  mv -f "$INSTALL_DIR/opencode2.new" "$INSTALL_DIR/opencode2" || return 1
  INSTALLED_VERSION="$version"
  INSTALLED_PACKAGE="$package"
}

# MCP bawaan yang langsung dikonfigurasi setelah CLI terpasang.
# Sumber: https://opencode.ai/docs/mcp-servers dan https://opencode.ai/console
DEFAULT_MCPS=(
  "opencode_console|https://opencode.ai/console/mcp"
)

setup_mcp() {
  local bin="$INSTALL_DIR/opencode"
  if [[ ! -x "$bin" ]]; then
    bin="$(command -v opencode || true)"
  fi
  if [[ -z "$bin" ]]; then
    warn "Setup MCP dilewati: binary opencode tidak ditemukan."
    return 0
  fi
  if ! "$bin" mcp list >/dev/null 2>&1; then
    warn "Setup MCP dilewati: '$bin mcp' tidak tersedia pada versi ini."
    return 0
  fi

  local current entry name url
  current="$("$bin" mcp list 2>/dev/null || true)"
  for entry in "${DEFAULT_MCPS[@]}"; do
    name="${entry%%|*}"
    url="${entry#*|}"
    if grep -qi -- "$name" <<< "$current"; then
      msg "MCP '$name' sudah ada, tidak ditimpa."
    else
      msg "Menambahkan MCP '$name' -> $url (global) ..."
      if "$bin" mcp add "$name" --global --url "$url" >/dev/null 2>&1; then
        msg "MCP '$name' berhasil ditambahkan."
      else
        warn "Gagal menambahkan MCP '$name'."
      fi
    fi
  done

  local helper
  helper="$(mktemp "${TMPDIR:-/tmp}/oc-mcp-setup.XXXXXX.py")"
  cat > "$helper" <<'MCP_SETUP_PY'
#!/usr/bin/env python3
"""Validasi/melengkapi entri MCP bawaan di config global OpenCode.

Dipakai oleh installer v3. Hanya mengubah file jika ada field yang kurang.
Backup disimpan dengan suffix .bak sebelum perubahan.
"""

import json
import os
import re
import sys
from pathlib import Path

SCHEMA = "https://opencode.ai/config.json"


def strip_jsonc(text: str) -> str:
    out = []
    i = 0
    n = len(text)
    in_string = False
    escaped = False
    while i < n:
        ch = text[i]
        if in_string:
            out.append(ch)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_string = False
            i += 1
            continue
        if ch == '"':
            in_string = True
            out.append(ch)
            i += 1
            continue
        if ch == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        out.append(ch)
        i += 1
    cleaned = "".join(out)
    cleaned = re.sub(r",(\s*[}\]])", r"\1", cleaned)
    return cleaned


def config_path() -> Path | None:
    base = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    for name in ("opencode.jsonc", "opencode.json"):
        path = base / "opencode" / name
        if path.exists():
            return path
    return None


def main() -> int:
    entries = []
    for arg in sys.argv[1:]:
        if "|" not in arg:
            continue
        name, url = arg.split("|", 1)
        entries.append((name, url))
    if not entries:
        print("Tidak ada entri MCP yang diberikan.", file=sys.stderr)
        return 1

    path = config_path()
    if path is None:
        print("Config global belum ada; Biarkan CLI yang membuatnya.")
        return 0

    raw = path.read_text(encoding="utf-8")
    try:
        data = json.loads(strip_jsonc(raw))
    except Exception as exc:
        print(f"Config {path} tidak bisa diparse: {exc}", file=sys.stderr)
        return 0

    if not isinstance(data, dict):
        print("Config bukan objek JSON; dilewati.", file=sys.stderr)
        return 0

    data.setdefault("$schema", SCHEMA)
    mcp = data.setdefault("mcp", {})
    servers = mcp.setdefault("servers", {})

    changed = False
    for name, url in entries:
        entry = servers.get(name)
        if entry is None:
            print(f"{name}: tidak ada di config global (mungkin config terkelola; tidak diubah).")
            continue
        if not isinstance(entry, dict):
            print(f"{name}: entri bukan objek; akan diperbaiki.")
            servers[name] = {"type": "remote", "url": url}
            changed = True
            continue

        fixes = []
        if entry.get("type") != "remote":
            entry["type"] = "remote"
            fixes.append("type=remote")
        if entry.get("url") != url:
            entry["url"] = url
            fixes.append("url")
        if entry.get("oauth") is False:
            entry.pop("oauth", None)
            fixes.append("oauth=dihapus (default true)")
        if entry.get("disabled") is True:
            entry["disabled"] = False
            fixes.append("disabled=false")

        if fixes:
            print(f"{name}: dilengkapi -> {', '.join(fixes)}")
            changed = True
        else:
            print(f"{name}: sudah lengkap.")

    if changed:
        backup = path.with_suffix(path.suffix + ".bak")
        backup.write_text(raw, encoding="utf-8")
        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Config diperbarui. Backup: {backup}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
MCP_SETUP_PY
  msg "Validasi/melengkapi field MCP di config global:"
  python3 "$helper" "${DEFAULT_MCPS[@]}" 2>&1 | sed 's/^/  /' || true
  rm -f "$helper"

  msg "Status MCP setelah setup:"
  "$bin" mcp list 2>/dev/null | sed 's/^/  /' || true
  msg "Jika status 'needs authentication', jalankan: opencode mcp auth opencode_console"
}

detect_target
mkdir -p "$INSTALL_DIR"

msg "Target: $TARGET | batas bawah: $MIN_VERSION | folder: $INSTALL_DIR"

if [[ "$mcp_only" == true ]]; then
  setup_mcp
  exit 0
fi

chain="$(build_chain)"
if [[ -z "$chain" ]]; then
  die "Tidak ada rilis stabil >= $MIN_VERSION untuk $TARGET."
fi

if [[ "$list_only" == true ]]; then
  echo "Rantai versi (terbaru -> $MIN_VERSION):"
  echo "$chain" | awk '{printf "  %-12s %s\n", $1, $2}'
  msg "Catatan: 1.16.0 adalah versi 1.x terendah yang tersedia di registry npm."
  exit 0
fi

INSTALLED_VERSION=""
INSTALLED_PACKAGE=""
attempts=0
while read -r version package; do
  [[ -n "$version" ]] || continue
  attempts=$((attempts + 1))
  (( attempts <= 200 )) || { warn "Batas 200 percobaan tercapai."; break; }
  if download_and_install "$version" "$package"; then
    break
  fi
done <<< "$chain"

if [[ -z "$INSTALLED_VERSION" ]]; then
  die "Semua versi dalam rantai gagal. Batas bawah 1.16.0 tidak dapat dicapai."
fi

msg "Terpasang: $INSTALLED_VERSION via $INSTALLED_PACKAGE ($attempts percobaan)."

if [[ "$skip_mcp" != true ]]; then
  setup_mcp
fi

if [[ "$no_modify_path" != true ]] && [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
  config="${HOME}/.bashrc"
  [[ -f "$config" ]] || config="${HOME}/.profile"
  if [[ -w "$config" ]]; then
    if grep -qF "export PATH=${INSTALL_DIR}:" "$config" 2>/dev/null; then
      msg "PATH sudah ada di $config"
    else
      echo -e "\n# opencode" >> "$config"
      echo "export PATH=${INSTALL_DIR}:\$PATH" >> "$config"
      msg "PATH ditambahkan ke $config"
    fi
  else
    warn "Tambahkan manual: export PATH=${INSTALL_DIR}:\$PATH"
  fi
fi

print_banner
msg "Selesai. Jalankan: opencode"
