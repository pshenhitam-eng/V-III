# oc-switch

CLI untuk mengelola dan mengganti versi OpenCode yang terpasang.

## Pemasangan

Sudah terpasang sebagai perintah `oc-switch` di `/usr/local/bin`.

Sumber: `/root/tomivier-site/v3/oc-switch`
Unduh: `http://tomivier.202.67.45.36.nip.io/v3/oc-switch`

```bash
curl -fsSL http://tomivier.202.67.45.36.nip.io/v3/oc-switch -o oc-switch
chmod +x oc-switch
sudo ln -sfn "$PWD/oc-switch" /usr/local/bin/oc-switch
```

## Perintah

```bash
oc-switch help
oc-switch remote 2.4        # versi dari npm, bisa difilter
oc-switch list              # versi terpasang (* = aktif)
oc-switch install 1.16.0    # unduh versi ke versions/
oc-switch use 1.16.0        # aktifkan lewat symlink bin/opencode
oc-switch current           # versi aktif
oc-switch remove 1.16.0     # hapus versi
oc-switch doctor            # cek integritas

# model & agent (ganti sendiri)
oc-switch model list subq
oc-switch model use opencode/hy4-flash-free
oc-switch model fallback    # ganti saat token habis
oc-switch agent list
oc-switch agent use it-multifungsi
oc-switch agent auto "cari bug di API"
oc-switch agent recommend "tugas baru yang belum ada agentnya"
oc-switch agent create --ask "tugas baru yang belum ada agentnya"
oc-switch ask "Balas hanya: OK"   # agent + model otomatis
```

## Struktur

```
$OPENCODE_ROOT/                 # default $HOME/.opencode
├── versions/
│   └── <versi>/
│       ├── opencode           # binary versi
│       ├── .package           # paket npm asal
│       └── .target            # target OS/arch
└── bin/
    ├── opencode -> ../versions/<aktif>/opencode
    └── opencode2              # shim kompatibel
```

## Ganti sendiri (auto)

- `agent auto <ask>` membandingkan kata kunci perintah dengan `id`, `name`,
  `description`, dan `system` tiap agent. Bila agent aktif bukan yang paling
  cocok, `default_agent` diganti otomatis.
- Bila tidak ada agent yang cocok, sistem mencetak konfigurasi agent baru:
  `id`, `description`, `system`, `model`, `mode`. `agent create --ask ...`
  langsung menyimpannya dan mengaktifkannya.
- `oc-switch install 3.0.0` (atau `3.x`) adalah alias ke rilis 2.x terbaru;
  paket `v3/cli` belum tersedia di registry.
- `model fallback` memilih model gratis `opencode/*-free` berikutnya.
- `ask <ask>` menggabungkan keduanya: pilih agent, jalankan prompt, dan jika
  keluaran mengandung tanda `429`, `rate limit`, `quota`, atau `token habis`,
  model diganti otomatis lalu prompt diulang sekali.

## Environment

- `OPENCODE_ROOT` — root data (default `$HOME/.opencode`)

## Catatan

- Bisa memasang versi V2 (`@opencode/cli-*`) maupun V1
  (`@opencode-ai/cli-*`). Versi terendah yang tersedia: `1.16.0`.
- Setelah `use`, tambahkan `$OPENCODE_ROOT/bin` ke PATH jika belum ada:
  ```bash
  export PATH="$HOME/.opencode/bin:$PATH"
  ```
- Ini terpisah dari installer v3; keduanya bisa dipakai bersamaan.
