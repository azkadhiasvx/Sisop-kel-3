python
import os
import logging
import pymysql
from flask import Flask, jsonify

app = Flask(__name__)

# Pastikan log tidak membocorkan kredensial database
logging.basicConfig(
    filename="/var/log/webapp/app.log",
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
def get_db_connection():
    return pymysql.connect(
        host="127.0.0.1",
        port=3306,
        user=os.environ.get("DB_USER", ""),
        password=os.environ.get("DB_PASS", ""),
        database=os.environ.get("DB_NAME", ""),
        connect_timeout=3,
    )


@app.route("/")
def index():
    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
        conn.close()
        return jsonify({"status": "running", "database": "connected"}), 200
    except Exception:
        app.logger.error("Koneksi database gagal saat mengakses /")
        return (
            jsonify(
                {
                    "status": "service_unavailable",
                    "message": "Layanan sedang mengalami gangguan koneksi database.",
                }
            ),
            503,
        )
@app.route("/health")
def health():
    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
        conn.close()
        return jsonify({"status": "healthy"}), 200
    except Exception:
        app.logger.error("Health check database gagal")
        return jsonify({"status": "unhealthy"}), 503


if __name__ == "__main__":
    port = int(os.environ.get("APP_PORT", "8000"))
    app.run(host="127.0.0.1", port=port)
        