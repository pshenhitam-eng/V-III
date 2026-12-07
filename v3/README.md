# Installer v3 (lokal) — rantai versi

Disajikan di:

```
http://tomivier.202.67.45.36.nip.io/v3/install
http://tomivier.202.67.45.36.nip.io/v3/install-standalone.sh
```

Versi **standalone** (`install-standalone.sh`) adalah satu file, sudah
menyertakan helper MCP di dalamnya — tidak perlu `mcp-setup.py` terpisah.
Versi dua file (`install` + `mcp-setup.py`) tetap disimpan sebagai referensi.

Bukan endpoint resmi `opencode.ai` (domain milik Anomaly; `/v3/install` di sana 404).

## Logika rantai

1. Kumpulkan semua rilis **stabil** `>= 1.16.0` dari:
   - `@opencode/cli-<target>` (V2, 2.x)
   - `@opencode-ai/cli-<target>` (V1, 1.x)
2. Urutkan menurun: versi terbaru → bawah, sampai batas `1.16.0`.
3. Coba satu per satu; yang pertama tersedia di npm dipasang ke
   folder instalasi (default `$HOME/.opencode/bin`, diubah lewat `--dir`
    atau `OPENCODE_INSTALL_DIR`). Shim `opencode2` dibuat juga.
4. Kalau semua gagal, proses berhenti dengan pesan kegagalan.

## Setup MCP bawaan

Setelah CLI terpasang, script otomatis menjalankan `setup_mcp()`:

- Endpoint: `https://opencode.ai/console/mcp` (MCP Console resmi, OAuth)
- Nama: `opencode_console`
- Jika sudah terdaftar → tidak ditimpa
- Jika belum → ditambahkan dengan `opencode mcp add opencode_console --global --url ...`
- Status dicek dengan `opencode mcp list`
- Validasi field juga dijalankan oleh `v3/mcp-setup.py`: memastikan
  `type: "remote"`, `url` sesuai, `oauth` tidak `false`, dan `disabled` tidak
  `true`. Perubahan disimpan dengan backup `.bak`.

Opsi: `--dir <path>` (folder instalasi custom, atau env `OPENCODE_INSTALL_DIR`),
`--skip-mcp` (lewati setup MCP), dan `--mcp-only` (hanya setup MCP).

Verifikasi di mesin ini: `✓ opencode_console  connected`; `--mcp-only`
mendeteksi server yang sudah ada dan tidak mengubahnya.

## Upgrade cepat

```bash
/upgradeV3                       # versi terbaru
/upgradeV3 --version 1.16.0      # versi tertentu
upgradeV3 --help
```

Script `/upgradeV3` menyegarkan cache installer dari GitHub lalu menjalankan
installer. Cache fallback tetap dipakai saat offline.

## CLI wrapper

Satu perintah tanpa mengetik URL panjang:

```bash
install-v3-opencode --list
install-v3-opencode --dir /opt/opencode/bin
install-v3-opencode --version 1.16.0 --no-modify-path
```

File: `bin/install-v3-opencode` (symlink di `/usr/local/bin`).

Variasi Termux — `pkg install opencodev3`:

```bash
pkg install opencodev3
pkg install opencodev3 --list
```

File `bin/pkg` membungkus `pkg` asli. Hanya `install opencodev3` yang
ditangani wrapper; perintah `pkg` lain diteruskan ke
`/data/data/com.termux/files/usr/bin/pkg.real`.

Versi nyata: wrapper **tidak** memaksa `--version`, jadi installer memilih
rilis terbaru yang tersedia (`2.4.5` saat ini) dan menurun otomatis bila
tidak tersedia. Folder default: `$HOME/.opencode/bin`, bisa diubah lewat
`OPENCODEV3_DIR`. Argumen tambahan setelah `opencodev3` diteruskan, misalnya
`pkg install opencodev3 --skip-mcp --no-modify-path`.

Kumpulan CLI juga bisa dipasang lewat:

```bash
pkg install termux-tools
termux-tools status
termux-tools update
termux-tools uninstall
```

`termux-tools` mengunduh dirinya sendiri, `pkg`, `install-v3-opencode`, dan
`oc-switch` dari repo ke `$HOME/.termux-tools`, lalu membuat symlink di bin
Termux. Installer v3 juga dicache ke `$HOME/.termux-tools/install-standalone.sh`
sehingga `install-v3-opencode` tetap bisa dipakai saat offline; jalankan
`termux-tools update` untuk menyegarkannya. Unduhan dilakukan atomik dan
diverifikasi dengan `bash -n` sebelum dipasang.

Untuk mengembalikan `pkg` asli:
```bash
mv /data/data/com.termux/files/usr/bin/pkg.real \
   /data/data/com.termux/files/usr/bin/pkg
```

## Opsi

```bash
curl -fsSL http://tomivier.202.67.45.36.nip.io/v3/install | bash
curl -fsSL .../v3/install | bash -s -- --version 2.3.0   # mulai dari 2.3.0
curl -fsSL .../v3/install | bash -s -- --list             # lihat rantai saja
curl -fsSL .../v3/install | bash -s -- --dir /opt/opencode/bin
OPENCODE_INSTALL_DIR=/opt/opencode/bin curl -fsSL .../v3/install | bash
curl -fsSL .../v3/install | bash -s -- --no-modify-path
curl -fsSL .../v3/install | bash -s -- --mcp-only
curl -fsSL .../v3/install | bash -s -- --skip-mcp
```

Satu file tanpa helper terpisah:

```bash
curl -fsSL http://tomivier.202.67.45.36.nip.io/v3/install-standalone.sh | bash -s -- --list
```

## Verifikasi rantai (terjadi di mesin ini)

```bash
/root/tomivier-site/v3/install --list
```

Output: `2.4.5 ... 2.0.0` (V2), lalu `1.18.18 ... 1.16.0` (V1).

**Fakta penting:** `1.16.0` adalah versi 1.x terendah yang benar-benar tersedia
di registry npm untuk paket ini. Versi `0.x` tidak dimasukkan dalam rantai.

Belum ada rilis resmi `3.0.0` maupun paket `v3/cli` di registry. Karena itu
`--version 3.0.0` (atau `3.x`) diperlakukan sebagai **alias ke rilis 2.x
terbaru** (`2.4.5`), bukan versi nyata.

## Uji pemasangan (isolasi)

```bash
HOME=/tmp/oc-v3-test ./install --version 1.16.0 --no-modify-path
```

Hasil: versi 1.16.0 terunduh dari `@opencode-ai/cli-linux-arm64`, binary
`opencode` + shim `opencode2` terbentuk dan dapat dijalankan. Paket V1 lama
memakai nama internal `bin/lildax`, sehingga script mengambil executable
apa pun yang ada di `package/bin/`.

Catatan: unduhan npm kadang timeout, jadi curl memakai `--retry 3 --max-time 120`.

## File

| File | Fungsi |
|---|---|
| `install-standalone.sh` | Installer satu file (disarankan untuk uji coba) |
| `install` | Installer versi dua file |
| `mcp-setup.py` | Helper validasi MCP untuk versi dua file |
| `install-v3-opencode` | Wrapper curl|bash satu perintah (`bin/`) |
| `pkg` | Wrapper `pkg install opencodev3|termux-tools` (`bin/`) |
| `termux-tools` | Installer kumpulan CLI Termux (`bin/`) |
| `upgradeV3` | Upgrade cepat OpenCode v3 (`bin/`, `/upgradeV3`) |
| `oc-switch` | CLI pengelola/penukar versi OpenCode (lihat `SWITCH.md`) |
| `test-oc-switch.sh` | Regression test `oc-switch` + `mcp-setup.py` |
| `SWITCH.md` | Dokumentasi `oc-switch` |
| `README.md` | Dokumentasi ini |

`install-standalone.sh` dihasilkan dari `install` + `mcp-setup.py`. Kalau
mengubah versi dua file, jalankan ulang generator agar standalone ikut
terbarui.
