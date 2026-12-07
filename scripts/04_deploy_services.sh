#!/usr/bin/env bash
# Modul fungsi layanan database, aplikasi, Nginx, dan systemd (di-source oleh deploy.sh)

setup_database() {
    log_info "Mengonfigurasi MariaDB dengan loopback binding..."
    if [[ -d /etc/my.cnf.d ]]; then
        sudo cp "${SCRIPT_DIR}/configs/database.cnf" /etc/my.cnf.d/99-hardening.cnf
    elif [[ -d /etc/mysql/mariadb.conf.d ]]; then
        sudo cp "${SCRIPT_DIR}/configs/database.cnf" /etc/mysql/mariadb.conf.d/99-hardening.cnf
    fi

    sudo systemctl enable --now mariadb
    sudo systemctl restart mariadb

    sudo mysql -u root <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`;
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL
    log_ok "MariaDB siap dan terisolasi di 127.0.0.1:3306."
}

deploy_app() {
    log_info "Menyalin aplikasi backend ke /var/www/webapp..."
    sudo install -m 0640 -o webapp -g webapp "${SCRIPT_DIR}/app/app.py" /var/www/webapp/app.py
    sudo install -m 0640 -o webapp -g webapp "${SCRIPT_DIR}/app/requirements.txt" /var/www/webapp/requirements.txt
    sudo install -m 0600 -o webapp -g webapp "${SCRIPT_DIR}/.env" /var/www/webapp/.env

    sudo python3 -m pip install --break-system-packages --quiet -r /var/www/webapp/requirements.txt 2>/dev/null \
        || sudo python3 -m pip install --quiet -r /var/www/webapp/requirements.txt
    log_ok "Aplikasi backend berhasil di-deploy."
}

render_nginx_config() {
    log_info "Merender konfigurasi Nginx Reverse Proxy..."
    export APP_PORT DOMAIN_NAME
    envsubst '${APP_PORT} ${DOMAIN_NAME}' < "${SCRIPT_DIR}/configs/nginx.conf.template" \
        | sudo tee /etc/nginx/conf.d/webapp.conf > /dev/null

    # Hapus site default jika ada agar tidak bentrok port 80
    sudo rm -f /etc/nginx/sites-enabled/default
    sudo nginx -t
    sudo systemctl enable --now nginx
    sudo systemctl reload nginx
    log_ok "Nginx Reverse Proxy aktif."
}

install_systemd_unit() {
    log_info "Memasang unit systemd webapp.service..."
    sudo install -m 0644 "${SCRIPT_DIR}/systemd/webapp.service" /etc/systemd/system/webapp.service
    sudo systemctl daemon-reload
    sudo systemctl enable --now webapp.service
    sudo systemctl restart webapp.service
    log_ok "Service webapp.service berjalan."
}
