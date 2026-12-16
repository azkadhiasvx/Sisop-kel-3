# Sisop-kel-3 — Multi-Tier Infrastructure & Automated Deployment

Proyek Team-Based Project (UK5 Milestone 2, Milestone 3, & Final Handover) Mata Kuliah Sistem Operasi, Program Studi D4 Teknologi Informasi dan Kecerdasan Artifisial, Sekolah Vokasi UNS.

## 1. Project Overview
Sistem otomasi deployment arsitektur web **3-tier** yang idempoten, aman, dan terisolasi menggunakan satu skrip orkestrator (`deploy.sh`) untuk lingkungan **Ubuntu 24.04 LTS** dan **RHEL/Rocky Linux**.

| No | NIM | Nama Anggota | Peran | Branch Git |
| :--- | :--- | :--- | :--- | :--- |
| 1 | 21116152610016 | Aqila Azka Dhiasyauqi | Integrator & Master Orchestrator | `feat/deploy-orchestrator` |
| 2 | 21116152610011 | Alya Mukhbita Susanto | Provisioning & Dependencies | `feat/provisioning-deps` |
| 3 | 21116152610023 | Celin Aynun Nahr | Backend, Systemd & Nginx Gateway | `feat/systemd-nginx` |
| 4 | 21116152610027 | Dienysa Octavia Arditaputri | Security Hardening, FIM & Log Governance | `feat/security-hardening` |
| 5 | 21116152610005 | Ahmad Nabil Aqlany | QA, Chaos Testing & Documentation | `feat/qa-docs` |

## 2. System Architecture

```mermaid
flowchart TD
    Client["Internet / Client"] -->|HTTP Port 80| FW["firewalld Perimeter<br/>(Allow: 22, 80, 443 | Block: 8000, 3306)"]

    subgraph Server["Application Server (RHEL / Rocky Linux + SELinux Enforcing)"]
        direction TB
        FW --> T1["Tier 1: Nginx Reverse Proxy<br/>(/etc/nginx/conf.d/webapp.conf)<br/>SELinux: httpd_can_network_connect=1"]
        
        T1 -->|Localhost HTTP<br/>127.0.0.1:8000| T2["Tier 2: Python Gunicorn Backend (3 Workers)<br/>systemd: webapp.service (user: webapp)<br/>Sandboxed: ProtectSystem=strict, PrivateTmp=true"]
        
        T2 -->|Localhost TCP<br/>127.0.0.1:3306| T3["Tier 3: Isolated MariaDB<br/>(/etc/my.cnf.d/database.cnf)<br/>bind-address = 127.0.0.1"]

        subgraph Ops["Security Hardening, Monitoring & Backup"]
            direction LR
            FIM["Cron & FIM (check_integrity.sh)<br/>SHA-256 Baseline -> auth.alert"]
            Backup["Encrypted Backup (backup_db.sh)<br/>mysqldump + GPG -> /var/backups/db"]
            Log["Log Governance<br/>logrotate (/etc/logrotate.d/stack)"]
        end

        T3 -.->|mysqldump| Backup
        T2 -.->|App Logs| Log
    end
```

### Architecture Components

| Tier / Layer | Komponen | Deskripsi |
| :--- | :--- | :--- |
| **Perimeter** | `firewalld` & SELinux | Menyaring trafik publik (membuka port `22`, `80`, `443`; memblokir `8000` dan `3306`) serta mengaktifkan `httpd_can_network_connect=1` agar Nginx dapat meneruskan trafik secara lokal. |
| **Tier 1** | Nginx Reverse Proxy | Mendengarkan trafik pada port publik `80` (`/etc/nginx/conf.d/webapp.conf`) dan meneruskan permintaan HTTP ke *backend* lokal beserta *header* IP asli klien. |
| **Tier 2** | Python Gunicorn Backend | Menjalankan 3 *workers* melalui `webapp.service` di bawah akun *non-root* khusus `webapp` pada `127.0.0.1:8000`, terisolasi dengan *kernel sandboxing* (`ProtectSystem=strict`, `PrivateTmp=true`, `NoNewPrivileges=true`). |
| **Tier 3** | Isolated MariaDB | Menyimpan data aplikasi pada `127.0.0.1:3306` (`/etc/my.cnf.d/database.cnf`) dengan konfigurasi `bind-address = 127.0.0.1`, `skip-name-resolve=1`, dan `local-infile=0`. |
| **Security & Ops** | FIM, Logrotate & Backup | Menjalankan pengecekan integritas SHA-256 setiap jam (`check_integrity.sh` -> `auth.alert`), merotasi log layanan (`/etc/logrotate.d/stack`), dan membuat cadangan database terenkripsi GPG (`backup_db.sh`). |

### Request Flow

1. Klien mengirimkan permintaan (*request*) HTTP ke server melalui port `80`, yang kemudian disaring terlebih dahulu oleh perimeter `firewalld`.
2. Nginx menerima permintaan tersebut dan meneruskannya secara internal ke `127.0.0.1:8000` (diizinkan oleh kebijakan SELinux `httpd_can_network_connect=1`).
3. *Worker* Python Gunicorn (`webapp.service`) yang berjalan dalam lingkungan terisolasi (*sandboxed*) memproses logika aplikasi.
4. Saat membutuhkan penyimpanan atau pengambilan data, *backend* terhubung ke MariaDB secara eksklusif melalui antarmuka *loopback* lokal di `127.0.0.1:3306`.
5. Respons dikembalikan melalui Gunicorn dan Nginx menuju klien, sementara `logrotate`, pemeriksaan integritas SHA-256 (FIM) per jam, serta pencadangan `mysqldump` terenkripsi GPG berjalan secara asinkron di latar belakang.

Baik layanan *backend* aplikasi (`127.0.0.1:8000`) maupun basis data (`127.0.0.1:3306`) secara sengaja diikat (*bound*) pada antarmuka *loopback* lokal dan diblokir pada tingkat *firewall*, sehingga mencegah akses langsung dari jaringan eksternal.
## 3. Repository Structure

```text
Sisop-kel-3/
├── README.md
├── RUNBOOK.md
├── deploy.sh
├── env.example
├── .gitignore
│
├── app/
│   ├── app.py
│   └── requirements.txt
│
├── systemd/
│   └── webapp.service
│
├── configs/
│   ├── nginx.conf.template
│   └── database.cnf
│
├── scripts/
│   ├── 01_setup_users.sh
│   ├── 02_install_deps.sh
│   ├── 03_configure_sec.sh
│   ├── 04_deploy_services.sh
│   ├── backup_db.sh
│   └── check_integrity.sh
│
└── tests/
    └── health_check.sh
```

### Penjelasan Singkat Struktur Folder

* **`deploy.sh` & `env.example`**: Skrip utama untuk menjalankan seluruh proses instalasi secara otomatis, beserta templat pengaturan variabel lingkungan (`.env`) seperti port aplikasi, nama domain, dan kredensial database.
* **`RUNBOOK.md`**: Panduan operasional harian, langkah pemulihan (*recovery*), dan solusi penanganan kendala (*troubleshooting*) server.
* **`app/`**: Berisi kode utama aplikasi web Python (`app.py`) beserta daftar pustaka yang dibutuhkan (`requirements.txt`).
* **`configs/`**: Menyimpan templat pengaturan *reverse proxy* Nginx (`nginx.conf.template`) dan pengaturan keamanan database MariaDB (`database.cnf`).
* **`systemd/`**: Berisi berkas layanan (`webapp.service`) agar aplikasi Gunicorn bisa berjalan otomatis di latar belakang dengan pembatasan akses (*sandboxing*).
* **`scripts/`**: Kumpulan skrip otomatisasi yang dibagi sesuai fungsinya—mulai dari pembuatan akun pengguna (`01`), instalasi paket (`02`), pengamanan sistem (`03`), hingga aktivasi layanan (`04`), ditambah skrip *backup* terenkripsi (`backup_db.sh`) dan pemantauan integritas file (`check_integrity.sh`).
* **`tests/`**: Berisi skrip pengujian otomatis (`health_check.sh`) untuk memastikan seluruh layanan berjalan normal setelah proses instalasi selesai.

### Deployment Execution Order

Saat skrip utama `deploy.sh` dijalankan, sistem akan mengeksekusi tahapan instalasi dan konfigurasi secara berurutan dari atas ke bawah sebagai berikut:

```text
deploy.sh
 ├── load_env & preflight_checks (Validasi file .env, hak akses root, & kelengkapan file)
 ├── scripts/01_setup_users.sh
 ├── scripts/02_install_deps.sh
 ├── scripts/03_configure_sec.sh
 ├── scripts/04_deploy_services.sh
 └── tests/health_check.sh
```
## 4. Prerequisites

Sebelum menjalankan proses instalasi (*deployment*), pastikan server atau mesin virtual (*Virtual Machine*) yang digunakan sudah memenuhi beberapa syarat dasar berikut:

* **Sistem Operasi yang Didukung**: Menggunakan distro Linux berbasis **Debian/Ubuntu** (`ubuntu`, `debian`) atau keluarga **RHEL** (`rhel`, `rocky`, `almalinux`, `fedora`).
* **Hak Akses Administrator**: Memiliki akses `root` atau akun pengguna dengan hak istimewa `sudo`.
* **Koneksi Internet Aktif**: Dibutuhkan untuk mengunduh paket sistem dan pustaka Python saat instalasi berlangsung.
* **Git Terpasang**: Digunakan untuk mengunduh (*clone*) repositori proyek ini ke dalam server.
* **Berkas Konfigurasi `.env`**: Sudah menyalin templat `env.example` menjadi `.env` dan menyesuaikan isinya (seperti kredensial database dan konfigurasi dasar).

### Required Dependencies

Kamu tidak perlu menginstal paket-paket pendukung secara manual satu per satu. Skrip `scripts/02_install_deps.sh` akan otomatis mendeteksi jenis sistem operasi servermu dan memasang seluruh paket berikut:

| Paket / Dependensi | Fungsi Utama |
| :--- | :--- |
| **Nginx** | Bertindak sebagai *reverse proxy* yang menerima trafik publik dan meneruskannya ke aplikasi lokal. |
| **MariaDB Server** | Sistem manajemen basis data (*database*) untuk menyimpan data aplikasi. |
| **Python 3 & `python3-pip`** | Lingkungan utama (*runtime*) untuk menjalankan kode backend aplikasi beserta manajer paketnya. |
| **`gettext` / `gettext-base`** | Menyediakan utilitas `envsubst` untuk mengisi variabel konfigurasi ke dalam templat secara otomatis. |
| **`firewalld`** | Mengatur pembatasan akses jaringan (*firewall*) agar hanya port tertentu saja yang terbuka ke publik. |
| **`gnupg`** | Digunakan untuk mengenkripsi hasil cadangan (*backup*) database agar datanya tetap aman. |
| **`logrotate`** | Mengelola dan merotasi berkas catatan (*log*) sistem secara berkala agar kapasitas penyimpanan tidak penuh. |
| **`curl`** | Dipakai oleh skrip pengujian untuk mengecek status kesehatan (*health check*) layanan HTTP. |
| **`apache2-utils` / `httpd-tools`** | Menyediakan utilitas pendukung tambahan untuk pengelolaan dan pengujian web server. |
## 5. Installation and Quick Start

Ikuti langkah-langkah berikut secara berurutan untuk menyiapkan dan menjalankan aplikasi di server Linux-mu.

### Step 1. Clone the Repository

Unduh repositori proyek ini ke dalam server dan masuk ke direktori utamanya:

```bash
git clone [https://github.com/azkadhiasvx/Sisop-kel-3.git](https://github.com/azkadhiasvx/Sisop-kel-3.git)
cd Sisop-kel-3
```

### Step 2. Create the Environment File

Salin berkas templat `env.example` menjadi `.env`:

```bash
cp env.example .env
```

### Step 3. Configure Environment Variables

Buka berkas `.env` menggunakan editor teks (seperti `nano`) untuk menyesuaikan konfigurasi database dan aplikasi:

```bash
nano .env
```

Contoh isi konfigurasi di dalam berkas `.env`:

```env
DB_NAME=webapp_db
DB_USER=webapp_user
DB_PASS=GANTI_DENGAN_PASSWORD_AMAN
APP_PORT=8000
DOMAIN_NAME=_
ENV_MODE=production
```

> **Catatan Penting:** Pastikan kamu mengganti nilai `DB_PASS` dengan kata sandi yang kuat dan unik. Berkas `.env` menyimpan kredensial sensitif dan sudah didaftarkan di `.gitignore` agar tidak ikut terunggah ke Git.

### Step 4. Execute Deployment

Berikan izin eksekusi pada skrip utama dan jalankan menggunakan hak akses `root` atau `sudo`:

```bash
chmod +x deploy.sh
sudo ./deploy.sh
```

Saat dijalankan, skrip `deploy.sh` akan melakukan tahapan berikut secara otomatis:

1. Memuat variabel dari berkas `.env` dan memeriksa kelengkapan file proyek serta hak akses `root`.
2. Membuat pengguna sistem khusus aplikasi (`webapp`) dan struktur direktori kerja (`scripts/01_setup_users.sh`).
3. Menginstal seluruh paket pendukung sistem dan pustaka Python yang dibutuhkan (`scripts/02_install_deps.sh`).
4. Mengonfigurasi keamanan database MariaDB, aturan *firewall*, serta izin berkas (`scripts/03_configure_sec.sh`).
5. Menyiapkan layanan *systemd* untuk Gunicorn dan mengaktifkan *reverse proxy* Nginx (`scripts/04_deploy_services.sh`).
6. Menjalankan pengujian otomatis akhir untuk memastikan seluruh layanan aktif (`tests/health_check.sh`).

### Step 5. Verify Deployment

Meskipun skrip `deploy.sh` sudah menjalankan pengujian otomatis di akhir proses, kamu bisa memverifikasi kondisi sistem secara manual kapan saja dengan perintah berikut:

**1. Pengecekan Standar (Layanan, Port, Swap, & Endpoint):**

```bash
bash tests/health_check.sh
```

**2. Pengecekan Lengkap (Termasuk Audit Keamanan *Systemd* & Integritas File):**

```bash
sudo bash tests/health_check.sh --full
```

**Hasil yang diharapkan (*Expected Result*):** Seluruh pemeriksaan menampilkan status **`[PASS]`** tanpa ada pesan **`[FAIL]`**.

Kamu juga bisa menguji akses ke aplikasi secara langsung melalui browser atau perintah `curl`:

* **Halaman Utama Aplikasi** (mengembalikan status koneksi aplikasi & database dalam format JSON):
  ```bash
  curl http://localhost/
  ```
  *Respon yang diharapkan:* `{"database":"connected","status":"running"}`

* **Endpoint Pemeriksaan Kesehatan (*Health Check*):**
  ```bash
  curl http://localhost/health
  ```
  *Respon yang diharapkan:* `{"status":"healthy"}`
  
## 6. Configuration

### 6.1 Environment Variables

Seluruh pengaturan utama aplikasi dan database dimuat dari berkas `.env` (yang disalin ke `/var/www/webapp/.env` dengan hak akses ketat `0600` saat proses *deployment* berlangsung):

| Variabel | Contoh Nilai | Keterangan | Sifat |
| :--- | :--- | :--- | :--- |
| `DB_NAME` | `webapp_db` | Nama database MariaDB yang dibuat dan dipakai oleh aplikasi. | Wajib (*Required*) |
| `DB_USER` | `webapp_user` | Nama pengguna (*username*) database khusus aplikasi. | Wajib (*Required*) |
| `DB_PASS` | *Rahasia* | Kata sandi untuk akun database `DB_USER` dan akun `root` MariaDB. | Wajib (*Required*) |
| `APP_PORT` | `8000` | Port lokal tempat layanan backend Gunicorn berjalan. | Opsional (*default*: `8000`) |
| `DOMAIN_NAME` | `_` | Nama domain atau *server_name* pada konfigurasi *virtual host* Nginx. | Opsional (*default*: `_`) |
| `ENV_MODE` | `production` | Penanda mode lingkungan aplikasi yang sedang dijalankan. | Opsional (*default*: `production`) |

### 6.2 Important System Paths

Berikut adalah daftar direktori dan berkas konfigurasi penting yang dibuat serta dikelola oleh skrip otomatisasi di dalam server:

| Jalur (*Path*) | Fungsi Utama |
| :--- | :--- |
| `/var/www/webapp` | Direktori utama aplikasi tempat kode `app.py` dan `.env` disimpan. |
| `/var/www/webapp/data` | Direktori penyimpanan data aplikasi dengan izin tulis terbatas untuk user `webapp`. |
| `/var/log/webapp` | Direktori penyimpanan catatan (*log*) aktivitas aplikasi web. |
| `/etc/systemd/system/webapp.service` | Berkas unit *systemd* yang mengatur layanan Gunicorn beserta pembatasan keamanannya. |
| `/etc/nginx/conf.d/webapp.conf` | Berkas konfigurasi *reverse proxy* Nginx hasil *rendering* dari `nginx.conf.template`. |
| `/etc/mysql/mariadb.conf.d/99-hardening.cnf` | Berkas pengamanan (*hardening*) MariaDB untuk sistem operasi berbasis **Debian/Ubuntu**. |
| `/etc/my.cnf.d/99-hardening.cnf` | Berkas pengamanan (*hardening*) MariaDB untuk sistem operasi berbasis **RHEL/Rocky/AlmaLinux**. |
| `/etc/logrotate.d/stack` | Aturan rotasi berkas *log* aplikasi agar kapasitas penyimpanan server tidak cepat penuh. |
| `/usr/local/bin/check_integrity.sh` | Skrip pemantau integritas sistem (*File Integrity Monitoring*) yang dijalankan berkala via cron (`/etc/cron.d/fim_check`). |

### 6.3 Technical Design Decisions

Beberapa keputusan teknis utama yang diterapkan dalam arsitektur dan skrip *deployment* proyek ini:

#### A. Penggunaan `Wants=` dibandingkan `Requires=` pada *systemd*

Pada berkas unit `systemd/webapp.service`, layanan aplikasi dikonfigurasi menggunakan:

```ini
After=network.target mariadb.service
Wants=mariadb.service
```

* **`Wants=`** membentuk ketergantungan yang bersifat lunak (*weak dependency*): *systemd* akan berupaya menjalankan `mariadb.service` bersamaan dengan aplikasi, tetapi layanan aplikasi tidak langsung diblokir untuk menyala jika database mengalami keterlambatan *startup*.
* **`Requires=`** membentuk ketergantungan keras (*strong dependency*), di mana kegagalan pada database akan langsung menghentikan layanan aplikasi secara paksa.
* Pendekatan `Wants=` dipilih agar layanan backend tetap dapat berjalan mandiri dan melaporkan status kesehatannya secara informatif melalui *endpoint* aplikasi saat koneksi database sedang dipulihkan.

#### B. Penanganan Error Ketat dengan `set -Eeuo pipefail`

Seluruh skrip Bash di dalam proyek ini diawali dengan opsi pengaman berikut:

```bash
set -Eeuo pipefail
```

* **`-E`**: Memastikan mekanisme jebakan error (*ERR trap*) tetap diwariskan ke dalam fungsi-fungsi Bash sehingga pesan kesalahan dapat dilaporkan dengan akurat.
* **`-e`**: Menghentikan eksekusi skrip seketika apabila ada perintah yang gagal (*exit status* bukan nol).
* **`-u`**: Menganggap penggunaan variabel yang belum didefinisikan sebagai kesalahan agar tidak terjadi kekosongan nilai konfigurasi.
* **`-o pipefail`**: Memastikan rangkaian perintah berantai (*pipeline*) dianggap gagal jika salah satu perintah di tengahnya mengalami error.

#### C. Pembuatan Direktori Sekaligus Pengaturan Hak Akses dengan `install -d`

Alih-alih menjalankan perintah `mkdir`, `chown`, dan `chmod` secara terpisah, skrip `01_setup_users.sh` menggunakan perintah atomik `install -d`:

```bash
sudo install -d -o webapp -g webapp -m 0750 \
  /var/www/webapp \
  /var/www/webapp/data \
  /var/log/webapp
```

Cara ini membuat direktori sekaligus menetapkan pemilik (`webapp:webapp`) dan izin akses (`0750`) dalam satu langkah yang konsisten serta aman dijalankan berulang kali (*idempotent*).

#### D. Substitusi Variabel Terbatas dengan `envsubst`

Berkas `configs/nginx.conf.template` memuat variabel internal bawaan Nginx seperti `$host`, `$remote_addr`, dan `$scheme`. Jika `envsubst` dijalankan tanpa batasan, variabel bawaan Nginx tersebut akan ikut terhapus dan diganti string kosong. Oleh karena itu, skrip `04_deploy_services.sh` membatasi variabel yang disubstitusi secara eksplisit:

```bash
envsubst '${APP_PORT} ${DOMAIN_NAME}' \
  < configs/nginx.conf.template \
  > /etc/nginx/conf.d/webapp.conf
```

Dengan cara ini, hanya variabel `${APP_PORT}` dan `${DOMAIN_NAME}` saja yang diisi dari `.env`, sementara seluruh variabel internal Nginx tetap utuh.

## 7. Security Implementation

Proyek ini menerapkan pendekatan keamanan berlapis (*defense-in-depth*) untuk melindungi aplikasi web, basis data, dan sistem operasi server dari akses yang tidak sah.

### 7.1 Dedicated System User

Aplikasi backend dijalankan menggunakan akun pengguna sistem khusus yang memiliki hak akses minimal (*principle of least privilege*):

```text
User: webapp
Group: webapp
Shell: /sbin/nologin
```

* Akun `webapp` dibuat sebagai akun sistem (`useradd --system`) tanpa *home directory* dan menggunakan *shell* `/sbin/nologin`.
* Konfigurasi ini mencegah aplikasi berjalan dengan hak akses `root` serta memblokir upaya *login* interaktif ke server melalui akun aplikasi.

### 7.2 MariaDB Loopback Binding & Hardening

Berkas konfigurasi `configs/database.cnf` (yang disalin menjadi `99-hardening.cnf`) menerapkan pengaturan pengamanan berikut pada MariaDB:

```ini
[mysqld]
bind-address = 127.0.0.1
skip-name-resolve = 1
local-infile = 0
```

* **`bind-address = 127.0.0.1`**: Membatasi layanan MariaDB agar hanya menerima koneksi jaringan dari antarmuka lokal (*loopback*), sehingga tidak dapat diakses langsung dari jaringan publik.
* **`skip-name-resolve = 1`**: Menonaktifkan pencarian DNS balik (*reverse DNS lookup*) untuk mempercepat koneksi sekaligus mencegah potensi pemalsuan nama *host*.
* **`local-infile = 0`**: Menonaktifkan fitur pembacaan berkas lokal melalui perintah SQL (`LOAD DATA LOCAL INFILE`) untuk mencegah celah eksploitasi pembacaan file sensitif.
* Selain itu, skrip `03_configure_sec.sh` otomatis menghapus pengguna anonim, menonaktifkan *login* `root` jarak jauh, menghapus database `test`, dan memblokir port `3306` di *firewall*.

### 7.3 *systemd* Sandboxing

Unit layanan `systemd/webapp.service` dilengkapi dengan berbagai direktif isolasi keamanan (*sandboxing*) untuk membatasi ruang gerak proses aplikasi:

```ini
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
NoNewPrivileges=true

ReadWritePaths=/var/www/webapp/data /var/log/webapp

PrivateDevices=true
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=true
LockPersonality=true
CapabilityBoundingSet=
```

* **Isolasi Sistem Berkas**: Direktif `ProtectSystem=strict`, `ProtectHome=true`, dan `PrivateTmp=true` membuat seluruh sistem berkas menjadi *read-only* bagi aplikasi, kecuali direktori `/var/www/webapp/data` dan `/var/log/webapp` yang diizinkan melalui `ReadWritePaths`.
* **Pencegahan Eskalasi Hak Akses**: `NoNewPrivileges=true` dan pengosongan `CapabilityBoundingSet=` memastikan proses aplikasi maupun anak prosesnya tidak pernah bisa mendapatkan hak akses `root`.
* **Perlindungan Kernel & Jaringan**: Membatasi akses ke perangkat fisik (`PrivateDevices=true`), parameter kernel, dan membatasi protokol soket hanya untuk komunikasi jaringan standar (`AF_INET`, `AF_INET6`, `AF_UNIX`).

### 7.4 Firewall & System Hardening Configuration

Pengaturan `firewalld` pada `scripts/03_configure_sec.sh` hanya membuka port layanan publik yang benar-benar diperlukan dan memblokir akses eksternal ke layanan internal:

| Port | Protokol | Status Akses | Fungsi Utama |
| :--- | :--- | :--- | :--- |
| `22` | TCP | Terbuka (*Allowed*) | Administrasi server jarak jauh melalui SSH. |
| `80` | TCP | Terbuka (*Allowed*) | Trafik web publik HTTP menuju Nginx *reverse proxy*. |
| `443` | TCP | Terbuka (*Allowed*) | Trafik web publik terenkripsi HTTPS menuju Nginx. |
| `8000` | TCP | Diblokir dari Luar (*Loopback Only*) | Port internal backend Gunicorn (hanya diakses oleh Nginx lokal). |
| `3306` | TCP | Diblokir dari Luar (*Loopback Only*) | Port internal database MariaDB (hanya diakses oleh aplikasi lokal). |

Selain pembatasan jaringan, skrip keamanan juga menerapkan perlindungan tambahan berikut:
* **Penonaktifan Layanan Rentan**: Menghentikan dan menonaktifkan layanan warisan yang tidak aman seperti `telnet`, `rsh`, `vsftpd`, `tftp`, dan `snmpd` jika terpasang.
* **Perlindungan Kredensial & Akun Sistem**: Mengunci izin berkas `/etc/shadow` menjadi `0000`, mengatur hak akses berkas `/var/www/webapp/.env` menjadi `0600`, serta mengunci akun sistem bawaan dengan `UID < 1000`.
* **Pemantauan Integritas Berkas (*File Integrity Monitoring*)**: Membuat *baseline* hash SHA-256 (`/var/log/sys_baseline.sha256`) untuk berkas konfigurasi kritis dan menjalankan pemeriksaan otomatis setiap hari pukul 02.00 melalui `/etc/cron.d/fim_check`.

## 8. Testing and Verification

Bagian ini berisi prosedur pengujian serta ruang dokumentasi bukti (*evidence*) untuk memastikan seluruh layanan, isolasi keamanan, dan keandalan sistem berjalan sesuai standar.

### 8.1 Health Check

Jalankan skrip pengujian otomatis bawaan repositori:

```bash
# Pengecekan standar
bash tests/health_check.sh

# Pengecekan menyeluruh (termasuk audit keamanan systemd & integritas file)
sudo bash tests/health_check.sh --full
```

Skrip pengujian ini memverifikasi hal-hal berikut:
* Layanan `nginx`, `mariadb`, dan `webapp.service` berstatus aktif (`active`).
* Endpoint HTTP `http://127.0.0.1/health` merespons dengan status sukses.
* Port database `3306` dan backend `8000` hanya terikat pada antarmuka lokal (`127.0.0.1`) dan tidak terekspos ke publik.
* Kapasitas memori *swap* berada dalam batas aman (`< 80%`).
* *(Mode `--full`)* Skor eksposur keamanan `systemd-analyze security webapp.service` dan kesesuaian *hash* integritas berkas sistem (`check_integrity.sh`).

**Bukti Pengujian (*Test Evidence*):**

```text
[Tempelkan output terminal hasil menjalankan bash tests/health_check.sh --full di sini]
```

### 8.2 Idempotency Test

Skrip *deployment* harus dapat dijalankan berulang kali tanpa menimbulkan error, duplikasi konfigurasi, maupun perubahan tak terduga pada sistem:

```bash
sudo ./deploy.sh && echo "RUN 1 OK"

sha256sum \
  /etc/nginx/conf.d/webapp.conf \
  /etc/systemd/system/webapp.service \
  /var/www/webapp/.env \
  /var/www/webapp/app.py > /tmp/state1.txt

sudo ./deploy.sh && echo "RUN 2 OK"

sha256sum \
  /etc/nginx/conf.d/webapp.conf \
  /etc/systemd/system/webapp.service \
  /var/www/webapp/.env \
  /var/www/webapp/app.py > /tmp/state2.txt

diff /tmp/state1.txt /tmp/state2.txt && echo "STATE IDENTICAL"
```

Verifikasi tambahan untuk memastikan akun sistem dan validasi Nginx tetap konsisten:

```bash
getent passwd webapp | wc -l
sudo nginx -t
bash tests/health_check.sh
```

**Hasil yang diharapkan (*Expected Results*):**
* Kedua eksekusi `deploy.sh` selesai tanpa error (`RUN 1 OK` dan `RUN 2 OK`).
* Pengguna sistem `webapp` hanya terdaftar satu kali (`1`).
* Validasi sintaks konfigurasi Nginx berhasil (`syntax is ok` / `test is successful`).
* Nilai *hash* SHA-256 seluruh berkas konfigurasi identik antara eksekusi pertama dan kedua (`STATE IDENTICAL`).

**Bukti Pengujian (*Test Evidence*):**

```text
[Tempelkan output terminal hasil pengujian idempotency dua kali eksekusi di sini]
```

### 8.3 *systemd* Security Analysis

Jalankan perintah berikut untuk mengevaluasi tingkat isolasi (*sandboxing*) unit layanan aplikasi:

```bash
systemd-analyze security webapp.service
```

**Hasil yang diharapkan (*Expected Result*):** Nilai eksposur keamanan berada pada kategori aman (**skor ≤ 3.5 / SAFE** sesuai target pada `RUNBOOK.md`).

**Bukti Pengujian (*Test Evidence*):**

```text
[Tempelkan output terminal hasil systemd-analyze security webapp.service di sini]
```

### 8.4 Process Recovery Test (Chaos Testing)

Uji mekanisme pemulihan otomatis (*auto-restart*) pada `systemd` dengan menghentikan proses utama aplikasi secara paksa (`SIGKILL`):

```bash
MAIN_PID=$(systemctl show --property MainPID --value webapp.service)
echo "PID Awal: $MAIN_PID"

sudo kill -9 "$MAIN_PID"
sleep 5

systemctl status webapp.service | grep "Active: active (running)"
NEW_PID=$(systemctl show --property MainPID --value webapp.service)
echo "PID Baru: $NEW_PID"
```

**Hasil yang diharapkan (*Expected Result*):**
* Proses awal terhenti seketika setelah menerima sinyal `kill -9`.
* `systemd` mendeteksi kegagalan proses dan otomatis membangkitkan kembali `webapp.service` (`Restart=always`) dalam waktu kurang dari 5 detik dengan nomor `MainPID` yang baru.

**Bukti Pengujian (*Test Evidence*):**

```text
[Tempelkan output terminal hasil pengujian process recovery di sini]
```

### 8.5 ShellCheck & Load Verification

**1. Analisis Statis Skrip Bash (`ShellCheck`):**

```bash
shellcheck -x deploy.sh scripts/*.sh tests/*.sh
```

*Hasil yang diharapkan:* Tidak ditemukan peringatan (*warning*) atau kesalahan (*error*) sintaks pada seluruh skrip.

**2. Pengujian Beban HTTP (`ApacheBench`):**

```bash
ab -n 5000 -c 100 http://127.0.0.1/
```

*Hasil yang diharapkan:* Seluruh 5.000 permintaan berhasil dilayani (`Failed requests: 0`).

**Bukti Pengujian (*Test Evidence*):**

```text
[Tempelkan output terminal hasil ShellCheck dan ApacheBench di sini]
```

## 9. Troubleshooting

Bagian ini merangkum langkah-langkah diagnosis dan perbaikan cepat apabila terjadi kendala operasional pada server setelah proses *deployment* selesai.

### 9.1 SELinux Memblokir Koneksi Nginx ke Backend (502 Bad Gateway)

Pada sistem operasi berbasis **RHEL, Rocky Linux, atau AlmaLinux** dengan mode *SELinux Enforcing*, kebijakan keamanan bawaan secara default memblokir Nginx untuk meneruskan trafik jaringan ke proses backend lokal (`127.0.0.1:8000`).

Periksa status boolean SELinux saat ini:

```bash
getsebool httpd_can_network_connect
```

Jika hasilnya `off`, aktifkan izin koneksi jaringan untuk Nginx secara permanen:

```bash
sudo setsebool -P httpd_can_network_connect 1
```

### 9.2 Konflik Konfigurasi Situs Bawaan Nginx

Konfigurasi *virtual host* bawaan Nginx dapat bentrok dengan berkas `/etc/nginx/conf.d/webapp.conf` sehingga menampilkan halaman *welcome* bawaan Nginx alih-alih respons JSON aplikasi.

Pada **Ubuntu/Debian**, hapus tautan situs bawaan yang aktif:

```bash
sudo rm -f /etc/nginx/sites-enabled/default
```

Pada **RHEL/Rocky/AlmaLinux**, pastikan tidak ada blok `server` port `80` yang bertabrakan di dalam `/etc/nginx/nginx.conf`, lalu validasi ulang seluruh konfigurasi Nginx:

```bash
sudo nginx -t
sudo nginx -T
sudo systemctl reload nginx
```

### 9.3 Kendala Akses Firewall

Apabila aplikasi tidak dapat diakses dari luar VM meskipun layanan berjalan normal, periksa aturan `firewalld` yang aktif pada server (skrip `03_configure_sec.sh` menggunakan `firewalld` sebagai perimeter utama):

```bash
sudo firewall-cmd --list-all
```

Pastikan layanan `ssh` (port `22`), `http` (port `80`), dan `https` (port `443`) sudah diizinkan di zona aktif:

```bash
sudo firewall-cmd --permanent --add-service=ssh
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --reload
```

> **Catatan:** Pastikan akses `ssh` selalu terdaftar sebelum memuat ulang atau mengaktifkan *firewall* agar koneksi remote ke VM tidak terputus.

### 9.4 Pemeriksaan & Pemulihan Layanan (*Service Troubleshooting*)

Jika terjadi gangguan pada salah satu komponen *3-tier* (Nginx, Gunicorn backend, atau MariaDB), gunakan perintah berikut untuk memeriksa status, membaca *log*, dan memulai ulang layanan:

**1. Periksa status dan *log* layanan aplikasi (`webapp.service`):**

```bash
sudo systemctl status webapp.service
sudo journalctl -u webapp.service -n 50 --no-pager
```

**2. Mulai ulang layanan aplikasi:**

```bash
sudo systemctl restart webapp.service
```

**3. Periksa status layanan Nginx & MariaDB:**

```bash
sudo systemctl status nginx
sudo systemctl status mariadb
```

**4. Periksa peringatan keamanan / integritas file (FIM):**

Jika menerima peringatan perubahan berkas konfigurasi sistem dari *cron* `check_integrity.sh`, periksa log autentikasi sistem:

```bash
sudo grep -i "FIM" /var/log/secure /var/log/auth.log 2>/dev/null || sudo journalctl -t logger -n 20
```

## 10. Git Collaboration and Contribution Log

Proyek ini menerapkan alur kerja kolaborasi berbasis *branch* (*feature-branch workflow*) untuk membagi tanggung jawab pengembangan secara terstruktur di antara kelima anggota tim.

### 10.1 Branch Structure

| Anggota / Akun GitHub | Branch | Fokus Tanggung Jawab |
| :--- | :--- | :--- |
| **Aqila Azka** (`azkadhiasvx`) | `feat/deploy-orchestrator` | Orkestrasi *deployment* utama (`deploy.sh`), inisialisasi repositori, dan konfigurasi `env.example`. |
| **Alya** (`alyanaa2011-arch`) | `feat/provisioning-deps` | Pembuatan akun sistem (`01_setup_users.sh`), instalasi dependensi multi-distro (`02_install_deps.sh`), dan konfigurasi MariaDB (`configs/database.cnf`). |
| **Celin** (`Michelin15`) | `feat/systemd-nginx` | Aplikasi backend Flask (`app/app.py`), unit layanan *systemd* (`systemd/webapp.service`), template Nginx, dan penyusunan dokumentasi `README.md`. |
| **Dienysa** (`dienysaardita19`) | `feat/security-hardening` | Pengamanan sistem & firewall (`03_configure_sec.sh`), pemantauan integritas file (FIM), *logrotate*, dan skrip *backup* terenkripsi (`backup_db.sh`). |
| **Ahmad Nabil** (`nabilaqlany98`) | `feat/qa-docs` | Pengujian otomatis (`tests/health_check.sh`) dan penyusunan buku panduan operasional (`RUNBOOK.md`). |

Branch `main` dijaga tetap stabil sebagai branch utama produksi. Seluruh perubahan dikembangkan di *feature branch* masing-masing dan digabungkan ke `main` melalui mekanisme **Pull Request (PR)** serta peninjauan (*code review*) oleh anggota tim lainnya.

### 10.2 Pull Request Review Chain

| Pull Request | Asal Branch | Ringkasan Perubahan | Peninjau / Merger |
| :--- | :--- | :--- | :--- |
| **PR #1** (`370c3db`) | `feat/deploy-orchestrator` | Penambahan `env.example` dan skrip orkestrator modular `deploy.sh`. | `azkadhiasvx` |
| **PR #2 & #3** (`a70f306`, `bfbf3ba`) | `feat/security-hardening` | Implementasi *hardening* keamanan CIS, FIM, `logrotate`, dan `backup_db.sh`. | `azkadhiasvx` |
| **PR #4** (`d7685d1`) | `feat/systemd-nginx` | Penambahan backend `app.py`, unit `webapp.service`, template Nginx, dan `04_deploy_services.sh`. | `dienysaardita91` |
| **PR #5** (`cbbded7`) | `feat/qa-docs` | Penambahan skrip pengujian `health_check.sh` dan dokumentasi `RUNBOOK.md`. | `azkadhiasvx` |
| **PR #6** (`9526f66`) | `feat/provisioning-deps` | Penambahan konfigurasi database, *provisioning* user, dan instalasi dependensi multi-distro. | `azkadhiasvx` |

### 10.3 Contribution Log

| Anggota (`GitHub`) | Kontribusi Utama | Berkas / Komponen | Kode Hash Commit |
| :--- | :--- | :--- | :--- |
| **Aqila Azka** (`azkadhiasvx`) | Orkestrasi *deployment*, konfigurasi lingkungan, dan integrasi *Pull Request* | `deploy.sh`, `env.example`, `.gitignore` | `3584022`, `ec0053b`, `0c1be96`, `934dffd`, `4680eb5` |
| **Alya** (`alyanaa2011-arch`) | *Provisioning* pengguna sistem, instalasi dependensi multi-distro, dan konfigurasi MariaDB | `scripts/01_setup_users.sh`, `scripts/02_install_deps.sh`, `configs/database.cnf` | `ab79d1c` |
| **Celin** (`Michelin15`) | Pengembangan backend Flask, konfigurasi *systemd* & Nginx, serta dokumentasi `README.md` | `app/app.py`, `systemd/webapp.service`, `configs/nginx.conf.template`, `scripts/04_deploy_services.sh`, `README.md` | `6dff23f`, `79f9e23`, `c15e1e1`, `d60bdd9` |
| **Dienysa** (`dienysaardita19`) | Implementasi keamanan CIS, firewall, FIM, rotasi *log*, dan skrip *backup* terenkripsi | `scripts/03_configure_sec.sh`, `scripts/backup_db.sh` | `cd23fbe`, `edb4c37` |
| **Ahmad Nabil** (`nabilaqlany98`) | Pengujian otomatis kesehatan sistem (*health check*) dan penyusunan *runbook* operasional | `tests/health_check.sh`, `RUNBOOK.md` | `9044f28` |

Riwayat lengkap kontribusi dan statistik *commit* di dalam repositori dapat diperiksa kapan saja menggunakan perintah:

```bash
git shortlog -sn --all
```
## 11. Project Acceptance Checklist

Proyek ini dinyatakan selesai dan siap diserahkan (*handover*) apabila seluruh kriteria penerimaan berikut telah terpenuhi:

- [ ] Proses *deployment* berhasil dijalankan pada mesin virtual (VM) Linux yang didukung (*Ubuntu 24.04 LTS* atau *RHEL/Rocky Linux*).
- [ ] Menjalankan `sudo ./deploy.sh` sebanyak dua kali berturut-turut tidak menghasilkan error (*idempotent*).
- [ ] Keempat modul skrip utama (`01_setup_users.sh`, `02_install_deps.sh`, `03_configure_sec.sh`, dan `04_deploy_services.sh`) tereksekusi dengan sukses.
- [ ] Aplikasi backend berjalan di bawah akun sistem khusus non-root (`webapp`) dengan *shell* `/sbin/nologin`.
- [ ] Layanan MariaDB hanya mendengarkan koneksi pada antarmuka lokal `127.0.0.1:3306` dan terblokir dari jaringan publik.
- [ ] Nginx berhasil bertindak sebagai *reverse proxy* meneruskan trafik HTTP dari port `80` ke backend lokal `127.0.0.1:8000`.
- [ ] Endpoint `http://localhost/health` mengembalikan respons HTTP `200` (`{"status":"healthy"}`).
- [ ] Skrip pengujian `tests/health_check.sh` melaporkan seluruh pemeriksaan berstatus `[PASS]`.
- [ ] Menghentikan layanan aplikasi secara sengaja menghasilkan status gagal pada pengujian *health check*.
- [ ] `systemd` secara otomatis membangkitkan kembali proses aplikasi (`webapp.service`) setelah dihentikan paksa (`kill -9`).
- [ ] Hasil audit keamanan `systemd-analyze security webapp.service` telah dicatat dan memenuhi target aman (**skor ≤ 3.5**).
- [ ] Analisis statis `ShellCheck` tidak menemukan peringatan (*warning*) atau kesalahan (*error*) pada seluruh skrip Bash.
- [ ] Konfigurasi dan *hash* berkas hasil *deployment* tetap identik setelah eksekusi kedua.
- [ ] Kelima anggota tim telah berkontribusi secara aktif melalui *commit* Git dan *Pull Request* di repositori.
- [ ] Tidak ada berkas kredensial sensitif (`.env` maupun kunci privat GPG) yang ikut terunggah ke dalam repositori.

## 12. `.gitignore`

Repositori ini mengecualikan berkas konfigurasi lingkungan sensitif, catatan *log* operasional, kunci enkripsi, dan artefak sementara Python agar tidak ikut terunggah ke Git:

```gitignore
# Environment variables and secrets
.env
*.env

# Deployment & application logs
deploy.log
*.log

# Python cache & virtual environments
__pycache__/
*.py[cod]
venv/
.venv/

# Backup & encryption keys
*.sql.gpg
*.asc
*.key
```

## 13. Project Information

* **Mata Kuliah (*Course*):** Sistem Operasi (Praktikum & Team-Based Project)
* **Milestone:** UK5 Milestone 2, Milestone 3, & Final Handover
* **Tahun Akademik (*Academic Year*):** 2026
* **Program Studi:** D4 Teknologi Informasi dan Kecerdasan Artifisial (TIKA-A), Sekolah Vokasi UNS
* **Ukuran Tim (*Team Size*):** 5 Anggota (Kelompok 3 — [Sisop-kel-3](https://github.com/azkadhiasvx/Sisop-kel-3))
* **Teknologi Utama (*Primary Technologies*):**
  * Bash Scripting (`set -Eeuo pipefail`)
  * Linux `systemd` (Service Sandboxing & Auto-Recovery)
  * Nginx (Reverse Proxy)
  * Python 3, Flask & Gunicorn (WSGI Backend)
  * MariaDB Server (Isolated Loopback Database)
  * `firewalld`, SELinux & GnuPG (Security Hardening & Encrypted Backup)
  * Git, GitHub Pull Requests & ShellCheck

---

*Dikembangkan sebagai bagian dari proyek mata kuliah Sistem Operasi — Kelompok 3 STARTIKA A (2026).*
