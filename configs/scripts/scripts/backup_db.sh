bash
#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

BACKUP_DIR="/var/backups/db"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
RAW_SQL="/tmp/mariadb_backup_${TIMESTAMP}.sql"

sudo install -d -m 0700 "${BACKUP_DIR}"
mysqldump -u root "${DB_NAME:?DB_NAME belum diset}" > "${RAW_SQL}"

if [[ -n "${BACKUP_PASSPHRASE:-}" ]]; then
    gpg --batch --yes --passphrase "${BACKUP_PASSPHRASE}" -c -o "${BACKUP_DIR}/mariadb_backup_${TIMESTAMP}.sql.gpg" "${RAW_SQL}"
else
    gpg --batch --yes --passphrase "${DB_PASS:?DB_PASS belum diset}" -c -o "${BACKUP_DIR}/mariadb_backup_${TIMESTAMP}.sql.gpg" "${RAW_SQL}"
fi

ln -sfn "${BACKUP_DIR}/mariadb_backup_${TIMESTAMP}.sql.gpg" "${BACKUP_DIR}/mariadb_backup_latest.sql.gpg"
rm -f "${RAW_SQL}"
echo "[OK] Backup terenkripsi tersimpan di ${BACKUP_DIR}/mariadb_backup_${TIMESTAMP}.sql.gpg"
