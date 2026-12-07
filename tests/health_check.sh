#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

FULL_MODE=false
if [[ "${1:-}" == "--full" ]]; then
    FULL_MODE=true
fi

echo "=== MEMULAI HEALTH CHECK SISTEM KELOMPOK 3 ==="

# 1. Cek status service aktif
for svc in nginx mariadb webapp.service; do
    if systemctl is-active --quiet "${svc}"; then
        echo "[PASS] Service ${svc} berstatus active"
    else
        echo "[FAIL] Service ${svc} TIDAK aktif!" >&2
        exit 1
    fi
done

# 2. Cek respons Nginx Gateway -> Backend -> DB
if curl -sSf http://127.0.0.1/health >/dev/null; then
    echo "[PASS] Endpoint http://127.0.0.1/health merespons 200 OK"
else
    echo "[FAIL] Endpoint http://127.0.0.1/health gagal merespons 200 OK!" >&2
    exit 1
fi

# 3. Cek isolasi port (3306 & 8000 wajib hanya di 127.0.0.1, bukan 0.0.0.0)
if ss -tulpn | grep -E '0\.0\.0\.0:(3306|8000)|[::]:(3306|8000)' >/dev/null; then
    echo "[FAIL] Port internal (3306 atau 8000) terekspos ke 0.0.0.0!" >&2
    exit 1
else
    echo "[PASS] Port 3306 & 8000 terisolasi pada loopback (127.0.0.1)"
fi

# 4. Cek penggunaan Swap (< 500 MB)
SWAP_USED=$(free -m | awk '/^Swap:/{print $3}')
if [[ "${SWAP_USED:-0}" -lt 500 ]]; then
    echo "[PASS] Pemakaian Swap normal (${SWAP_USED} MB < 500 MB)"
else
    echo "[FAIL] Pemakaian Swap tinggi (${SWAP_USED} MB)!" >&2
    exit 1
fi

# 5. Pengecekan tambahan (--full)
if [[ "${FULL_MODE}" == true ]]; then
    echo "--- Menjalankan Verifikasi Tambahan (--full) ---"
    if command -v systemd-analyze >/dev/null 2>&1; then
        systemd-analyze security webapp.service | tail -n 3
    fi
    if [[ -x /usr/local/bin/check_integrity.sh ]]; then
        sudo /usr/local/bin/check_integrity.sh
    fi
fi

echo "=== SELURUH HEALTH CHECK LULUS (EXIT 0) ==="