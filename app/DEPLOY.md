# Deploy volty (backend di laptop)

Semua perintah dijalankan dari folder `app/`. Tunnel membuat api bisa diakses siapa saja yang tahu URL-nya (tanpa login), jadi nyalakan hanya saat dibutuhkan.

## Named tunnel (URL tetap, disarankan)

Butuh domain sendiri yang DNS-nya dikelola Cloudflare.

1. Di dashboard Cloudflare Zero Trust, buka Networks > Tunnels, buat tunnel jenis Cloudflared, lalu salin tokennya.
2. Tambahkan public hostname, misalnya `api.<domain>`, dengan service `HTTP` ke `api:8000`.
3. Isi `CLOUDFLARE_TUNNEL_TOKEN` di `.env` (jangan di-commit).
4. Nyalakan:
   ```powershell
   docker compose up -d
   docker compose --profile tunnel up -d cloudflared
   docker compose logs -f cloudflared
   ```
5. Cek `https://api.<domain>/health` dari HP lewat data seluler.

Matikan: `docker compose --profile tunnel stop cloudflared`.

## Quick tunnel (tanpa domain)

```powershell
docker run --rm --network app_default cloudflare/cloudflared tunnel --url http://api:8000
```

URL `https://<acak>.trycloudflare.com` muncul di log dan berganti setiap kali dijalankan ulang, jadi Flutter web dan APK harus diarahkan ulang. Tekan Ctrl+C untuk mematikan. Nama network `app_default` bisa dicek dengan `docker network ls`.

## CORS_ORIGINS

Isi di `.env` dengan alamat asal Flutter web, dipisah koma, tanpa `/` di akhir:

```
CORS_ORIGINS=https://<nama>.vercel.app,http://localhost:3000
```

Yang diisi adalah alamat frontend, bukan alamat tunnel. APK Android tidak terpengaruh CORS. Setelah mengubah `.env`, jalankan `docker compose up -d api`.

URL tunnel dipakai di Flutter sebagai `API_BASE_URL` saat build.

## Backup database

Lakukan sebelum demo dan user testing. Container `db` harus menyala.

```powershell
powershell -ExecutionPolicy Bypass -File .\backup_db.ps1
```

Hasilnya `backups/volty_<tanggal_jam>.dump` (format custom `pg_dump`, tidak ikut git). Salin juga ke luar laptop.

Pulihkan (menimpa isi database yang sekarang). Hentikan api dan worker dulu:

```powershell
docker compose stop api worker
docker compose cp backups/<file>.dump db:/tmp/restore.dump
docker compose exec -T db sh -c 'pg_restore -U $POSTGRES_USER -d $POSTGRES_DB --clean --if-exists /tmp/restore.dump'
docker compose up -d api worker
```

## Sebelum demo

Matikan sleep otomatis di Windows dan siapkan hotspot cadangan.
