#!/usr/bin/env bash
# Modul deteksi OS dan instalasi dependensi non-interaktif (di-source oleh deploy.sh)

install_deps() {
    log_info "Mendeteksi distribusi OS dari /etc/os-release..."
    # shellcheck source=/dev/null
    source /etc/os-release
    local os_id="${ID:-unknown}"

    case "${os_id}" in
        ubuntu|debian)
            log_info "OS terdeteksi: ${os_id} (Debian/Ubuntu family). Menginstal paket..."
            export DEBIAN_FRONTEND=noninteractive
            sudo -E apt-get update -y
            sudo -E apt-get install -y \
                nginx mariadb-server python3 python3-pip \
                gettext-base curl firewalld apache2-utils gnupg logrotate
            ;;
        rhel|rocky|almalinux|fedora)
            log_info "OS terdeteksi: ${os_id} (RHEL family). Menginstal paket..."
            sudo dnf install -y \
                nginx mariadb-server python3 python3-pip \
                gettext curl firewalld httpd-tools gnupg logrotate
            ;;
        *)
            log_err "Distro OS '${os_id}' belum didukung!"
            exit 1
            ;;
    esac

    log_ok "Seluruh paket dependensi berhasil diinstal."
}