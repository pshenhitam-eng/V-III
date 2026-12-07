# tomivier-site

```
█▀▀█ █▀▀█ █▄▄█ ▀█▀ █  █ ▀█▀ █▀▀▀ █▀▀█
  █  █░░█ █▀▀█  █  █  █  █  █▀▀  █▀▀▄
  ▀  ▀▀▀▀ ▀  ▀  ▀   ▀▀   ▀  ▀▀▀▀ ▀  ▀
```

Halaman pribadi Tomivier + panduan domain gratis lewat **DuckDNS**, sekaligus
installer **OpenCode v3** (rantai V2 → V1, batas `1.16.0`).

## V3 (OpenCode installer)

```bash
curl -fsSL http://tomivier.202.67.45.36.nip.io/v3/install-standalone.sh | bash -s -- --list
```

Dokumentasi lengkap: [`v3/README.md`](v3/README.md) · [`v3/SWITCH.md`](v3/SWITCH.md)

## Uji

```bash
./test.sh    # syntax check semua script shell
```


## Alamat aktif tanpa pendaftaran (nip.io)

```
http://tomivier.202.67.45.36.nip.io/
```

DNS wildcard nip.io langsung mengarahkan nama itu ke IP `202.67.45.36`
(terverifikasi). Tidak perlu login/token. Catatan: alamat ini mengikuti IP,
jadi berubah kalau IP publik berubah.

## Cara cepat

```bash
cd /root/tomivier-site
cp .env.example .env        # isi DUCKDNS_TOKEN dari duckdns.org
./start.sh                 # web server + updater DuckDNS sekaligus
```

## CLI DuckDNS

```bash
node duckdns.mjs claim tomivier    # cek ketersediaan + instruksi
node duckdns.mjs set tomivier <token>
node duckdns.mjs update           # update IP publik sekarang
node duckdns.mjs status           # cek DNS vs IP publik
node duckdns.mjs watch 300        # update tiap 5 menit
```

Catatan: pendaftaran subdomain tidak bisa 100% lewat CLI karena DuckDNS
memakai login OAuth di webnya. CLI ini menangani sisanya (token, update IP,
status).

## 1. Klaim subdomain gratis

1. Buka <https://www.duckdns.org> dan login (GitHub/Google/Twitter).
2. Buat subdomain, misalnya `tomivier` → hasilnya `tomivier.duckdns.org`.
3. Salin **token** yang ditampilkan di halaman tersebut.
4. Update IP dari server ini:

```bash
cd /root/tomivier-site
DUCKDNS_DOMAIN=tomivier DUCKDNS_TOKEN=<token> ./duckdns-update.sh
```

Cek hasilnya:

```bash
getent hosts tomivier.duckdns.org
```

## 2. Update IP otomatis

Tanpa cron, jalankan loop bawaan (update tiap 5 menit):

```bash
cd /root/tomivier-site
DUCKDNS_DOMAIN=tomivier DUCKDNS_TOKEN=<token> ./ddns-watch.sh
```

Atau kalau tersedia cron:

```cron
*/5 * * * * DUCKDNS_DOMAIN=tomivier DUCKDNS_TOKEN=<token> /root/tomivier-site/duckdns-update.sh >/dev/null 2>&1
```

## 3. Sajikan halaman

Server sudah berjalan di port 80:

```bash
python3 -m http.server 80 --directory /root/tomivier-site
```

Setelah DNS aktif, buka `http://tomivier.duckdns.org/` (port 80 harus terbuka di
firewall). IP publik server ini: `202.67.45.36`.

## Alternatif gratis lain

- `tomivier.is-a.dev` — daftar via PR di <https://github.com/is-a-dev/register>
- `tomivier.eu.org` — daftar di <https://nic.eu.org> (perlu review)
- `tomivier.github.io` — GitHub Pages jika punya akun GitHub

## Supervisor

Layanan dijalankan dan dijaga oleh supervisord:

```bash
supervisorctl status tomivier-web tomivier-ddns
supervisorctl restart tomivier-web
supervisorctl restart tomivier-ddns
```

Konfigurasi: `/etc/supervisor/conf.d/tomivier-site.conf`
Log: `/var/log/supervisor/tomivier-{web,ddns}.{out,err}.log`

`tomivier-ddns` sengaja tetap RUNNING walau token belum diisi — ia menunggu
konfigurasi, lalu otomatis mulai update setelah `node duckdns.mjs set ...`.

## Catatan

DuckDNS hanya menyediakan **DNS**, bukan hosting. Halaman tetap
disajikan dari server ini.
