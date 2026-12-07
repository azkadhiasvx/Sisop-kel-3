bash
#!/usr/bin/env bash
# Modul fungsi security hardening, firewalld, logrotate, dan FIM (di-source oleh deploy.sh)

configure_security() {
    log_info "Menerapkan firewalld multi-zone (hanya port 22, 80, 443 di public)..."
    sudo systemctl enable --now firewalld
    sudo firewall-cmd --permanent --zone=public --add-service=ssh >/dev/null
    sudo firewall-cmd --permanent --zone=public --add-service=http >/dev/null
    sudo firewall-cmd --permanent --zone=public --add-service=https >/dev/null
    sudo firewall-cmd --permanent --zone=public --remove-port=3306/tcp >/dev/null 2>&1 || true
    sudo firewall-cmd --permanent --zone=public --remove-port=8000/tcp >/dev/null 2>&1 || true
    sudo firewall-cmd --reload

    log_info "Menutup legacy network services yang rentan..."
    local legacy_svcs=(telnet.socket rsh.socket rexec.socket tftp.socket avahi-daemon)
    for svc in "${legacy_svcs[@]}"; do
        if systemctl is-active --quiet "${svc}" 2>/dev/null; then
            sudo systemctl stop "${svc}" && sudo systemctl disable "${svc}"
        fi
    done

    log_info "Menegakkan permission file otentikasi sensitif..."
    sudo chmod 0600 /etc/shadow /etc/gshadow
    sudo chmod 0644 /etc/passwd /etc/group
    sudo chmod 0440 /etc/sudoers

    log_info "Mengunci akun sistem tidak aktif..."
    local lock_users=(bin daemon adm lp sync shutdown halt mail operator games ftp)
    for usr in "${lock_users[@]}"; do
        if id "${usr}" &>/dev/null; then
            sudo passwd -l "${usr}" >/dev/null 2>&1 || true
        fi
    done

    # Izinkan Nginx melakukan proxy ke localhost jika SELinux aktif (RHEL/Rocky)
    if command -v setsebool &>/dev/null && sestatus 2>/dev/null | grep -qi "enabled"; then
        sudo setsebool -P httpd_can_network_connect 1
    fi

    log_info "Memasang konfigurasi logrotate & skrip FIM..."
    sudo install -m 0644 "${SCRIPT_DIR}/configs/logrotate-stack" /etc/logrotate.d/stack
    sudo install -m 0750 "${SCRIPT_DIR}/scripts/check_integrity.sh" /usr/local/bin/check_integrity.sh

    # Buat baseline SHA-256 hanya untuk file yang tersedia
    local fim_targets=()
    for f in /etc/passwd /etc/shadow /etc/ssh/sshd_config /etc/nginx/nginx.conf /etc/systemd/system/webapp.service; do
        [[ -f "${f}" ]] && fim_Gtargets+=("${f}")
    done
    if [[ "${#fim_targets[@]}" -gt 0 ]]; then
        sudo sha256sum "${fim_targets[@]}" | sudo tee /var/log/sys_baseline.sha256 >/dev/null
        sudo chmod 0600 /var/log/sys_baseline.sha256
    fi

    # Jadwalkan cron FIM setiap jam secara idempoten
    echo "0 * * * * root /usr/local/bin/check_integrity.sh" | sudo tee /etc/cron.d/fim_check >/dev/null
    sudo chmod 0644 /etc/cron.d/fim_check

    log_ok "Security hardening, logrotate, dan FIM berhasil dikonfigurasi."
}
