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
    Client["Internet / Client"] -->|Port 80/443 TCP| Server

    subgraph Server["Application Server"]
        direction TB
        T1["Tier 1: Nginx Reverse Proxy<br/>(/etc/nginx/conf.d/webapp.conf)"] -->|Localhost HTTP 127.0.0.1:8000| T2["Tier 2: Python/Gunicorn Backend<br/>(systemd: webapp.service, user: webapp)"]
        T2 -->|Localhost TCP 127.0.0.1:3306| T3["Tier 3: Isolated MariaDB<br/>(bind-address = 127.0.0.1)"]
    end
```
