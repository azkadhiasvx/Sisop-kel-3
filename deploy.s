#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
TARGET_ENV="production"

for arg in "$@"; do
    case "${arg}" in
        --env=*)
            TARGET_ENV="${arg#*=}"
            ;;
        *)
            printf '[ERR]  Argumen tidak dikenal: %s\n' "${arg}" >&2
            exit 1
            ;;
    esac
done

log_info() { printf '[INFO] %s\n' "$*"; }
log_ok()   { printf '[OK]   %s\n' "$*"; }
log_err()  { printf '[ERR]  %s\n' "$*" >&2; }

error_handler() {
    local line_no="$1"
    local last_cmd="$2"
    log_err "Perintah '${last_cmd}' gagal pada baris ${line_no}."
    exit 1
}

trap 'error_handler "${LINENO}" "${BASH_COMMAND}"' ERR
trap 'log_info "Eksekusi dibatalkan oleh pengguna."; exit 130' INT TERM

load_env() {
    if [[ ! -f "${ENV_FILE}" ]]; then
        log_err "File .env tidak ditemukan. Jalankan: cp env.example .env && chmod 600 .env"
        exit 1
    fi

    chmod 600 "${ENV_FILE}"
    set -a
    # shellcheck source=/dev/null
    source "${ENV_FILE}"
    set +a

    : "${APP_PORT:?Variabel APP_PORT wajib diisi di .env}"
    : "${DOMAIN_NAME:?Variabel DOMAIN_NAME wajib diisi di .env}"
    : "${DB_NAME:?Variabel DB_NAME wajib diisi di .env}"
    : "${DB_USER:?Variabel DB_USER wajib diisi di .env}"
    : "${DB_PASS:?Variabel DB_PASS wajib diisi di .env}"
    log_ok "Environment variables (${TARGET_ENV}) berhasil dimuat."
}

preflight_checks() {
    if [[ ! -f /etc/os-release ]]; then
        log_err "File /etc/os-release tidak ditemukan. OS tidak dikenali."
        exit 1
    fi

    if [[ "${EUID}" -ne 0 ]] && ! sudo -n true 2>/dev/null; then
        log_err "Jalankan skrip dengan sudo atau sebagai root."
        exit 1
    fi

    local required_files=(
        "app/app.py"
        "systemd/webapp.service"
        "configs/nginx.conf.template"
        "configs/database.cnf"
        "scripts/01_setup_users.sh"
        "scripts/02_install_deps.sh"
        "scripts/03_configure_sec.sh"
        "scripts/04_deploy_services.sh"
        "tests/health_check.sh"
    )

    for rel_path in "${required_files[@]}"; do
        if [[ ! -f "${SCRIPT_DIR}/${rel_path}" ]]; then
            log_err "File wajib belum tersedia: ${rel_path}"
            exit 1
        fi
    done

    log_ok "Preflight checks lulus."
}

main() {
    log_info "Memulai deployment Multi-Tier Kelompok 3 (${TARGET_ENV})..."
    load_env
    preflight_checks

    # shellcheck source=scripts/01_setup_users.sh
    source "${SCRIPT_DIR}/scripts/01_setup_users.sh"
    # shellcheck source=scripts/02_install_deps.sh
    source "${SCRIPT_DIR}/scripts/02_install_deps.sh"
    # shellcheck source=scripts/03_configure_sec.sh
    source "${SCRIPT_DIR}/scripts/03_configure_sec.sh"
    # shellcheck source=scripts/04_deploy_services.sh
    source "${SCRIPT_DIR}/scripts/04_deploy_services.sh"

    setup_users
    install_deps
    setup_database
    configure_security
    deploy_app
    render_nginx_config
    install_systemd_unit

    log_info "Menjalankan verifikasi akhir..."
    bash "${SCRIPT_DIR}/tests/health_check.sh"
    log_ok "Deployment selesai tanpa error."
}

main "$@"
