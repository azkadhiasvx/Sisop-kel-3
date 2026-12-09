#!/usr/bin/env bash
# Modul provisioning user sistem & direktori kerja aplikasi (di-source oleh deploy.sh)

setup_users() {
    log_info "Menyiapkan group dan user sistem 'webapp'..."
    if ! getent group webapp >/dev/null 2>&1; then
        sudo groupadd -r webapp
        log_ok "Group 'webapp' berhasil dibuat."
    else
        log_info "Group 'webapp' sudah tersedia."
    fi

    if ! id -u webapp >/dev/null 2>&1; then
        sudo useradd -r -g webapp -s /sbin/nologin -d /var/www/webapp -m -c "Web Application Daemon" webapp
        log_ok "User sistem 'webapp' (/sbin/nologin) berhasil dibuat."
    else
        log_info "User sistem 'webapp' sudah tersedia."
    fi

    log_info "Menyiapkan direktori aplikasi dan log dengan izin 0750..."
    sudo install -d -o webapp -g webapp -m 0750 /var/www/webapp
    sudo install -d -o webapp -g webapp -m 0750 /var/www/webapp/data
    sudo install -d -o webapp -g webapp -m 0750 /var/log/webapp
    log_ok "Direktori kerja dan permission selesai dikonfigurasi."
}