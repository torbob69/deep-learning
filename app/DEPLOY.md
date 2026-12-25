# Deploy volty ke VPS (VPSMurah)

Satu VPS menjalankan semuanya lewat Docker Compose: `db` (Postgres), `api`, `worker`, dan `caddy` (HTTPS). Frontend Flutter web ditaruh di hosting statis gratis, APK memanggil api langsung.

```
HP / browser --HTTPS--> Caddy (80/443) --> api:8000 --> db:5432
                                          worker ----> db  (harga, berita, forecast)
```

Tiap blok perintah diberi label **Di mana**, **User**, dan **Folder**. Ikuti label itu: `root` hanya dipakai di langkah 3 dan 4, selebihnya `deploy`. Prompt yang benar tertulis `deploy@torbob-22032:~/volty/app$`, bukan `root@...`. `docker compose` di bawah selalu memakai dua file: `docker-compose.yaml` dan `docker-compose.prod.yaml` (tanpa GPU, db tidak dibuka ke luar, Caddy untuk HTTPS).

## Kebutuhan server

Terukur di laptop: worker puncak 1,9 GB (model sentimen + Chronos-2), api sekitar 1 sampai 1,3 GB, Postgres 0,1 sampai 0,3 GB. Total sekitar 3,5 GB, jadi 4 GB RAM adalah batas bawah (dipakai 6 GB supaya lega); tetap tambahkan swap. Disk: image sekitar 10 GB, model 0,7 GB, database 150 MB. Pakai 40 GB atau lebih.

| | Pilihan |
|---|---|
| Penyedia | VPSMurah (https://www.vpsmurah.co.id/#rakit) |
| Spek | 3 vCPU, 6 GB RAM, 40 GB NVMe, **IP Dedicated** (port 80/443 harus terbuka untuk Caddy; jangan pilih IP NAT), lokasi Indonesia, sekitar Rp100.000 per bulan |
| OS | Ubuntu 24.04 LTS |
| Masa aktif | 1 bulan, bayar QRIS (bisa dari GoPay, OVO, ShopeePay, DANA) |
| Alamat api | domain gratis dari DuckDNS, HTTPS dari Caddy |

Tanyakan ke support VPSMurah sebelum bayar: akses root dan Docker boleh, harga bulan berikutnya sama atau tidak, dan apa yang terjadi pada data kalau telat memperpanjang.

## 1. Pesan VPS

1. Buka https://www.vpsmurah.co.id/#rakit, pilih lokasi Indonesia, jenis IP **IP Dedicated**, 3 vCPU, 6 GB RAM, NVMe 40 GB, Ubuntu 24.04, masa aktif 1 bulan.
2. Bayar lewat QRIS. Catat alamat IP, user (`root`), dan password dari halaman "VPS Saya".
3. Pasang pengingat untuk memperpanjang sebelum masa aktif habis.

## 2. Alamat gratis (DuckDNS)

HTTPS wajib: Flutter web di HTTPS tidak boleh memanggil api HTTP, dan Android memblokir HTTP biasa.

1. Buka https://www.duckdns.org, masuk dengan GitHub atau Google.
2. Buat subdomain, misalnya `volty-api`, dan isi kolom IP dengan IP VPS.
3. Alamat api menjadi `volty-api.duckdns.org`. Ini nilai `API_DOMAIN` di langkah 6.

## 3. Amankan server

**Di mana:** server. **User:** `root`. **Folder:** bebas.

```bash
ssh root@<IP-VPS>        # dari laptop; setelah masuk, prompt: root@torbob-22032

# user biasa untuk menjalankan aplikasi
adduser deploy
usermod -aG sudo deploy
rsync --archive --chown=deploy:deploy ~/.ssh /home/deploy   # kalau login memakai SSH key

# firewall: hanya SSH, HTTP, HTTPS
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

# swap 2 GB, supaya build dan puncak memori tidak mematikan proses
swapon --show            # kalau sudah ada /swapfile 2G, lewati dua baris di bawah
fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
grep -q swapfile /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
```

`adduser` dan `usermod` tidak memindahkan sesimu; kamu tetap `root` sampai keluar dan masuk lagi. Sebelum menutup sesi root, **tes dulu dari terminal baru di laptop**: `ssh deploy@<IP-VPS>`. Kalau gagal, perbaiki selagi sesi root masih terbuka, supaya tidak terkunci.

Mulai langkah 5 kerjakan sebagai `deploy` (`ssh deploy@<IP-VPS>`). Kalau hanya punya password, pakai itu, tapi ganti dengan SSH key dan matikan login password setelah berhasil (`PasswordAuthentication no` di `/etc/ssh/sshd_config`).

## 4. Pasang Docker

**Di mana:** server. **User:** `deploy` (pakai `sudo`; boleh juga `root`, tanpa `sudo`). **Folder:** bebas.

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker deploy
# batasi ukuran log supaya disk tidak penuh
echo '{"log-driver":"json-file","log-opts":{"max-size":"10m","max-file":"3"}}' | sudo tee /etc/docker/daemon.json
sudo systemctl restart docker
```

Keluar dan masuk lagi sebagai `deploy` supaya grup `docker` berlaku, lalu cek `docker compose version` dan `docker ps` (tanpa `sudo`, tanpa error izin).

## 5. Ambil kode dan model

**Di mana:** server. **User:** `deploy` (bukan `root`: clone sebagai root membuat folder milik root, dan `scp` sebagai `deploy` tidak menemukannya). **Folder:** `/home/deploy`.

```bash
cd ~
git clone --filter=blob:none --sparse https://github.com/torbob69/deep-learning volty
cd volty && git sparse-checkout set app && cd app
mkdir -p models
ls -a        # harus ada .env.example dan docker-compose.yaml
```

Kalau repo private, pakai token GitHub sebagai password, atau kirim folder `app/` dari laptop dengan `rsync`. Folder `models/` tidak ada di git (0,7 GB), jadi kirim dari laptop.

**Di mana:** laptop (PowerShell). **Folder:** root project, `C:\Deep Learning\project`. Folder tujuan di server harus sudah ada (dibuat `mkdir -p models` di atas).

```powershell
cd "C:\Deep Learning\project"
scp -r app/models/deberta-v3-base_headlines_seed45_cw_ls0.1 deploy@<IP-VPS>:~/volty/app/models/
```

Chronos-2 diunduh sendiri dari Hugging Face saat pertama dipakai (butuh internet keluar).

## 6. Isi `.env`

**Di mana:** server. **User:** `deploy`. **Folder:** `~/volty/app`.

```bash
cd ~/volty/app
cp .env.example .env
chmod 600 .env
nano .env
```

| Variabel | Isi |
|---|---|
| `POSTGRES_PASSWORD` | password kuat baru, bukan `change-me` |
| `ALPACA_API_KEY`, `ALPACA_API_KEY_SECRET` | key Alpaca (data harga dan berita) |
| `FINNHUB_API_KEY` | key Finnhub (cadangan berita) |
| `CORS_ORIGINS` | alamat Flutter web, tanpa `/` di akhir, mis. `https://volty.vercel.app` (APK tidak terpengaruh CORS) |
| `API_DOMAIN` | `volty-api.duckdns.org` (alamat DuckDNS tadi) |
| `GOOGLE_WEB_CLIENT_ID` | sama dengan yang dipakai di Flutter |
| `TRUST_PROXY_HEADERS` | biarkan `0` (itu hanya untuk Cloudflare Tunnel) |
| `CLOUDFLARE_TUNNEL_TOKEN` | kosongkan, tunnel tidak dipakai di server |

Jangan commit `.env`. File itu sudah di-ignore git.

## 7. Pulihkan database

Tanpa langkah ini database kosong dan worker harus mengisi riwayat dari nol (lama). Buat cadangan terbaru di laptop (`backup_db.ps1`, Docker Desktop harus menyala), lalu kirim.

**Di mana:** laptop (PowerShell). **Folder:** root project.

```powershell
scp backups/volty_<tanggal>.dump deploy@<IP-VPS>:~/volty/app/
```

**Di mana:** server. **User:** `deploy`. **Folder:** `~/volty/app`.

```bash
cd ~/volty/app
alias dc='docker compose -f docker-compose.yaml -f docker-compose.prod.yaml'
dc up -d db
dc cp volty_<tanggal>.dump db:/tmp/restore.dump
dc exec -T db sh -c 'pg_restore -U $POSTGRES_USER -d $POSTGRES_DB --clean --if-exists /tmp/restore.dump'
```

Pesan peringatan "does not exist, skipping" di database baru itu normal.

## 8. Jalankan

**Di mana:** server. **User:** `deploy`. **Folder:** `~/volty/app`. (Alias `dc` hilang kalau sesi ditutup; definisikan lagi dengan `alias` di langkah 7, atau simpan di `~/.bashrc`.)

```bash
dc up -d --build
dc ps
dc logs -f api worker caddy
```

Build pertama lama (10 sampai 20 menit, mengunduh torch dan beberapa GB) dan butuh swap tadi. Setelah naik:

```bash
curl https://volty-api.duckdns.org/health
```

Caddy mengurus sertifikat HTTPS sendiri; ini butuh DNS DuckDNS sudah menunjuk ke IP VPS dan port 80/443 terbuka. Worker menyusul harga yang terlewat otomatis begitu jalan.

## 9. Flutter

Build dengan alamat api server.

**Di mana:** laptop. **Folder:** folder Flutter project.

```bash
flutter build web --release --dart-define=API_URL=https://volty-api.duckdns.org
flutter build apk --release --dart-define=API_URL=https://volty-api.duckdns.org
```

Unggah folder `build/web` ke hosting statis gratis (Vercel, Netlify, atau Cloudflare Pages). Setelah alamatnya jadi, isi `CORS_ORIGINS` di `.env` VPS dengan alamat itu, lalu `dc up -d api`.

## Sehari-hari

| Perlu | Perintah |
|---|---|
| Status | `dc ps` dan `docker stats --no-stream` |
| Log | `dc logs --tail 100 -f worker` |
| Update kode | `git pull && dc up -d --build` |
| Restart | `dc restart api worker` |
| Matikan semua | `dc stop` (tetap mati sampai dinyalakan lagi) |

Container sudah `restart: unless-stopped`, jadi hidup lagi sendiri kalau VPS reboot atau Docker restart.

### Build ulang image backend

**Di mana:** server. **User:** `deploy`. **Folder:** `~/volty/app`. Pastikan perubahan sudah di-push ke GitHub dari laptop.

```bash
ssh deploy@<IP-VPS>
cd ~/volty/app
alias dc='docker compose -f docker-compose.yaml -f docker-compose.prod.yaml'
git pull
dc up -d --build api worker
dc ps
dc logs --tail 50 api worker
curl https://volty-app.duckdns.org/health
```

- `dc up -d --build` tanpa `api worker` membangun semua service; db dan caddy tidak perlu diganti kalau hanya backend yang berubah.
- Build mati atau "Killed": RAM habis, cek swap (`free -h`) lalu ulangi.
- Ada file baru di `backend/db/versions/`: cek `dc logs api` setelah naik untuk memastikan migrasi tidak error.
- `.env` dan folder `models/` tidak ikut `git pull`. Variabel baru ditambah manual di server; model yang berubah dikirim ulang dari laptop seperti di langkah 5.

### Cadangan harian

Jalankan `crontab -e` dan tambahkan:

```
0 3 * * * cd ~/volty/app && mkdir -p backups && docker compose -f docker-compose.yaml -f docker-compose.prod.yaml exec -T db sh -c 'pg_dump -U $POSTGRES_USER -d $POSTGRES_DB -Fc' > backups/volty_$(date +\%Y\%m\%d).dump && find backups -name 'volty_*.dump' -mtime +7 -delete
```

Salin cadangan keluar server secara berkala, dari laptop: `scp deploy@<IP-VPS>:~/volty/app/backups/volty_<tanggal>.dump backups/`. Cadangan yang hanya ada di VPS ikut hilang kalau VPS hilang.

Pulihkan: hentikan api dan worker (`dc stop api worker`), lakukan langkah 7, lalu `dc up -d api worker`.

## Kalau bermasalah

| Gejala | Penyebab dan jalan keluar |
|---|---|
| `scp`: "No such file" di server | Folder tujuan belum ada atau dibuat oleh `root` (home berbeda: `/root` vs `/home/deploy`). Buat sebagai `deploy`: `mkdir -p ~/volty/app/models` |
| `fallocate: Text file busy` | `/swapfile` sudah aktif; cek `swapon --show` |
| Build mati atau "Killed" | RAM habis. Pastikan swap aktif (`free -h`) dan ulangi `dc up -d --build` |
| Caddy tidak dapat sertifikat | DNS DuckDNS belum menunjuk ke IP, atau port 80/443 tertutup (`ufw status`). Lihat `dc logs caddy` |
| Flutter web: "Connection lost" | `CORS_ORIGINS` belum berisi alamat web Flutter, atau alamatnya diakhiri `/` |
| Harga tidak bergerak di akhir pekan | Wajar, pasar tutup; worker mengejar bar yang terlewat begitu sesi dibuka atau saat start |
| Worker mati berulang | `dc logs worker`; cek `free -h`, mungkin RAM kurang |
| Lupa memperpanjang VPS | Data bisa hilang. Perpanjang tiap bulan dan simpan cadangan di luar server |

## Keamanan

- Hanya Caddy (80 dan 443) yang terbuka ke luar. Postgres dan api hanya terlihat di jaringan Docker.
- `.env` bermode 600 dan tidak masuk git; ganti password database dari bawaan.
- Cloudflare Tunnel tidak dipakai di server. Kalau nanti pindah ke tunnel, jalankan hanya dengan `docker-compose.yaml` dan jangan nyalakan Caddy.
