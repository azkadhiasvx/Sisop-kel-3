# Technical Runbook — Sistem Multi-Tier Kelompok 3

## Bab 1: Ikhtisar Arsitektur
- **Aliran Data**: Client -> Nginx (`80/443`) -> Gunicorn/Flask (`127.0.0.1:8000`) -> MariaDB (`127.0.0.1:3306`).
- **Matriks Port**:
  - `22/tcp`: SSH (Terbuka di zona `public`)
  - `80/tcp`, `443/tcp`: HTTP/HTTPS Nginx (Terbuka di zona `public`)
  - `8000/tcp`: Backend Gunicorn (Hanya `127.0.0.1`)
  - `3306/tcp`: MariaDB (Hanya `127.0.0.1`)

## Bab 2: Prasyarat Sistem
- **Hardware Minimum**: 2 vCPU, 2 GB RAM, 20 GB Disk.
- **OS Didukung**: Ubuntu 24.04 LTS / RHEL 10 / Rocky Linux 9+.
- **Dependensi**: `nginx`, `mariadb-server`, `python3`, `firewalld`, `gnupg`, `logrotate`.

## Bab 3: Prosedur Deployment
1. Clone repo ke `/tmp/tbp-deploy`.
2. Salin `env.example` ke `.env`, ubah `DB_PASS`, lalu `chmod 600 .env`.
3. Jalankan `sudo bash deploy.sh --env=production`.
4. Verifikasi dengan `bash tests/health_check.sh --full`.

## Bab 4: SOP Pemeliharaan Berkala
- **Rotasi Log**: Otomatis harian via `/etc/logrotate.d/stack` (retensi 30 hari, kompresi gzip, izin `0640`).
- **File Integrity Monitoring**: Otomatis tiap jam via `/etc/cron.d/fim_check`.
- **Backup Database**: Jalankan `sudo bash scripts/backup_db.sh` (tersimpan di `/var/backups/db/` terenkripsi GPG).
- **Restore Darurat**:
  ```bash
  sudo systemctl stop nginx
  gpg --decrypt /var/backups/db/mariadb_backup_latest.sql.gpg > /tmp/restore.sql
  sudo mysql -u root "${DB_NAME}" < /tmp/restore.sql && rm -f /tmp/restore.sql
  sudo systemctl start nginx

## Bab 5: Playbook Troubleshooting
1. Backend Service Crash:
Cek: systemctl status webapp.service dan journalctl -u webapp.service -n 30.
Verifikasi: Restart=always otomatis membangkitkan PID baru dalam < 5 detik.
2. Database Down (HTTP 503):
Cek: sudo systemctl status mariadb dan sudo ss -tulpn | grep 3306.
Aksi: sudo systemctl restart mariadb, lalu cek curl -i [http://127.0.0.1/health](http://127.0.0.1/health).
3. Disk Penuh:
Cek: df -h dan du -sh /var/log/*.
Aksi: sudo journalctl --vacuum-time=3d dan sudo logrotate -f /etc/logrotate.d/stack.

## Bab 6: Lampiran & Audit Trail
Hasil systemd-analyze security webapp.service (Skor <= 3.5 OK).
Hasil nmap -p- -sV -T4 <IP_VM> (Hanya port 22 & 80 terbuka).
Hasil ab -n 5000 -c 100 http://<IP_VM>/ (Failed requests: 0, RPS > 500).
Bukti uji Chaos (kill -9 & pkill -9 mariadbd).