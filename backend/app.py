
from flask import Flask, jsonify
from dotenv import load_dotenv
from psycopg.rows import dict_row
import psycopg
import os

load_dotenv()

app = Flask(__name__)


def get_connection():
    return psycopg.connect(
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT"),
        dbname=os.getenv("DB_NAME"),
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        row_factory=dict_row
    )


@app.route("/health", methods=["GET"])
def health():
    try:
        with get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute("SELECT current_database()")
                result = cursor.fetchone()

        return jsonify(result), 200

    except psycopg.Error:
        return jsonify(
            {"error": "Database connection failed"}
        ), 500


if __name__ == "__main__":
    app.run()
