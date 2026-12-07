#!/usr/bin/env python3
"""Validasi/melengkapi entri MCP bawaan di config global OpenCode.

Dipakai oleh installer v3. Hanya mengubah file jika ada field yang kurang.
Backup disimpan dengan suffix .bak sebelum perubahan.
"""

import json
import os
import re
import shutil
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
        if ch == ",":
            j = i + 1
            while j < n and text[j] in " \t\r\n":
                j += 1
            if j < n and text[j] in "}]":
                i += 1
                continue
        out.append(ch)
        i += 1
    return "".join(out)


def config_path() -> Path | None:
    override = os.environ.get("OPENCODE_CONFIG")
    if override:
        return Path(override)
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
            print(f"Argumen diabaikan (format harus nama|url): {arg}", file=sys.stderr)
            continue
        name, url = arg.split("|", 1)
        if not name or not url:
            print(f"Argumen diabaikan (nama/url kosong): {arg}", file=sys.stderr)
            continue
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
        return 2

    if not isinstance(data, dict):
        print("Config bukan objek JSON; dilewati.", file=sys.stderr)
        return 0

    data.setdefault("$schema", SCHEMA)
    mcp = data.get("mcp")
    if not isinstance(mcp, dict):
        if mcp is not None:
            print("Field 'mcp' bukan objek; diganti objek kosong.", file=sys.stderr)
        mcp = {}
        data["mcp"] = mcp
    servers = mcp.get("servers")
    if not isinstance(servers, dict):
        if servers is not None:
            print("Field 'mcp.servers' bukan objek; diganti objek kosong.", file=sys.stderr)
        servers = {}
        mcp["servers"] = servers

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
            for key in ("command", "environment"):
                entry.pop(key, None)
            fixes.append("type=remote")
        if entry.get("url") != url:
            entry["url"] = url
            fixes.append("url")
        if entry.get("oauth") is False and not entry.get("headers"):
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
        shutil.copy2(path, backup)
        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Config diperbarui. Backup: {backup}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
