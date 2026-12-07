#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

BASELINE_FILE="/var/log/sys_baseline.sha256"

if [[ ! -f "${BASELINE_FILE}" ]]; then
    echo "[ERR] Baseline FIM belum ditemukan di ${BASELINE_FILE}" >&2
    exit 1
fi

if ! sha256sum --status -c "${BASELINE_FILE}"; then
    logger -p auth.alert "[SECURITY ALERT] Perubahan file konfigurasi ilegal terdeteksi!"
    echo "[ALERT] Integritas file gagal! Cek journalctl / syslog." >&2
    exit 1
fi

echo "[OK] Integritas seluruh file kritis terjaga."
