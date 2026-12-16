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
