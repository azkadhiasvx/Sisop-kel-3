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

| Tier / Layer | Component | Description |
| :--- | :--- | :--- |
| **Perimeter** | `firewalld` & SELinux | Filters public traffic (allows ports `22`, `80`, `443`; blocks `8000` and `3306`) and enables `httpd_can_network_connect=1` so Nginx can proxy locally. |
| **Tier 1** | Nginx Reverse Proxy | Listens on public port `80` (`/etc/nginx/conf.d/webapp.conf`) and forwards HTTP requests to the local backend with real client IP headers. |
| **Tier 2** | Python Gunicorn Backend | Runs 3 workers via `webapp.service` under the dedicated non-root `webapp` user on `127.0.0.1:8000`, isolated with kernel sandboxing (`ProtectSystem=strict`, `PrivateTmp=true`, `NoNewPrivileges=true`). |
| **Tier 3** | Isolated MariaDB | Stores application data on `127.0.0.1:3306` (`/etc/my.cnf.d/database.cnf`) with `bind-address = 127.0.0.1`, `skip-name-resolve=1`, and `local-infile=0`. |
| **Security & Ops** | FIM, Logrotate & Backup | Runs hourly SHA-256 integrity checks (`check_integrity.sh` -> `auth.alert`), rotates service logs (`/etc/logrotate.d/stack`), and creates GPG-encrypted database backups (`backup_db.sh`). |

### Request Flow

1. A client sends an HTTP request to the server on port `80`, which passes through the `firewalld` perimeter.
2. Nginx receives the request and forwards it internally to `127.0.0.1:8000` (permitted by SELinux policy).
3. The sandboxed Python Gunicorn workers (`webapp.service`) process the application logic.
4. When data persistence is required, the backend connects to MariaDB strictly over the local loopback interface at `127.0.0.1:3306`.
5. The response is returned back through Gunicorn and Nginx to the client, while `logrotate`, hourly SHA-256 FIM, and GPG-encrypted `mysqldump` operate asynchronously in the background.

Both the application backend (`127.0.0.1:8000`) and database (`127.0.0.1:3306`) are intentionally bound to the local loopback interface and blocked at the firewall level, preventing any direct external access.
