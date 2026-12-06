
from flask import Flask, jsonify, request
from flask.json.provider import DefaultJSONProvider  # for date format
from dotenv import load_dotenv
from psycopg.rows import dict_row
import psycopg
import datetime  # for date format
import os

load_dotenv()


# dates as yyyy-mm-dd for frontend
class ISODateJSONProvider(DefaultJSONProvider):
    @staticmethod
    def default(o):
        if isinstance(o, datetime.date):
            return o.isoformat()
        return DefaultJSONProvider.default(o)


# serve frontend pages from flask
FRONTEND_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "frontend")

app = Flask(__name__, static_folder=FRONTEND_DIR, static_url_path="")
app.json = ISODateJSONProvider(app)


@app.route("/", methods=["GET"])
def index():
    return app.send_static_file("index.html")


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

@app.route("/offers", methods = ["GET"])
def get_offers():
    search = request.args.get("search", "")
    search_pattern = "%" + search + "%"
    food_type = request.args.get("type", "")  # category dropdown

    try:
        with get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute("""
                SELECT
                    fo.food_offer_id,
                    d.donor_name,
                    fc.food_name,
                    fc.food_type,
                    fo.offer_quantity,
                    fo.donation_date,
                    fo.use_by_date,
                    als.remaining_quantity
                FROM food_offer AS fo
                JOIN donor AS d
                    ON fo.donor_id = d.donor_id
                JOIN food_category AS fc
                    ON fo.food_id = fc.food_id
                JOIN allocation_summary AS als
                    ON fo.food_offer_id = als.food_offer_id
                WHERE fo.use_by_date >= CURRENT_DATE
                    AND als.remaining_quantity > 0
                    AND (
                        fc.food_name ILIKE %s
                        OR d.donor_name ILIKE %s
                        OR fc.food_type ILIKE %s
                    )
                    AND (%s = '' OR fc.food_type = %s)  -- category filter
                ORDER BY fo.use_by_date ASC,
                         fo.food_offer_id ASC
                """, (search_pattern, search_pattern, search_pattern,
                      food_type, food_type))

                offers = cursor.fetchall()

            return jsonify(offers), 200

    except psycopg.Error:
        app.logger.exception("Failed to retrieve food offers")
        return jsonify(
            {"error": "Unable to retrieve food offers"}
        ), 500

# site list for claim page dropdown
@app.route("/sites", methods=["GET"])
def get_sites():
    try:
        with get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute("""
                SELECT site_id, site_name
                FROM partner_site
                ORDER BY site_name ASC
                """)
                sites = cursor.fetchall()

        return jsonify(sites), 200

    except psycopg.Error:
        app.logger.exception("Failed to retrieve partner sites")
        return jsonify(
            {"error": "Unable to retrieve partner sites"}
        ), 500


@app.route("/allocations", methods=["POST"])
def create_allocation():
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify(
            {"error": "Invalid or missing JSON input"}
        ), 400

    food_offer_id = data.get("food_offer_id")
    site_id = data.get("site_id")
    allocate_quantity = data.get("allocate_quantity")

    # Validate input
    for value in (food_offer_id, site_id, allocate_quantity):
        if type(value) is not int or value <= 0:
            return jsonify(
                {"error": "All fields must be positive integers"}
            ), 400

    try:
        with get_connection() as conn:
            with conn.cursor() as cursor:

                # Check remaining food quantity
                cursor.execute("""
                    SELECT als.remaining_quantity
                    FROM allocation_summary AS als
                    JOIN food_offer AS fo
                        ON als.food_offer_id = fo.food_offer_id
                    WHERE fo.food_offer_id = %s
                        AND fo.use_by_date >= CURRENT_DATE
                """, (food_offer_id,))

                offer = cursor.fetchone()

                if offer is None:
                    return jsonify(
                        {"error": "Food offer does not exist or has expired"}
                    ), 404

                if allocate_quantity > offer["remaining_quantity"]:
                    return jsonify(
                        {"error": "Not enough food remaining"}
                    ), 400

                # Insert the new allocation
                cursor.execute("""
                    INSERT INTO allocation (
                        food_offer_id,
                        site_id,
                        allocate_quantity
                    )
                    VALUES (%s, %s, %s)
                    RETURNING allocation_id,
                              food_offer_id,
                              site_id,
                              allocate_quantity
                """, (food_offer_id, site_id, allocate_quantity))

                allocation = cursor.fetchone()

                # units left for claim page
                allocation["remaining_quantity"] = (
                    offer["remaining_quantity"] - allocate_quantity
                )

            conn.commit()

        return jsonify({
            "message": "Allocation created successfully",
            "allocation": allocation
        }), 201

    except psycopg.errors.ForeignKeyViolation:
        return jsonify(
            {"error": "Invalid food offer or partner site ID"}
        ), 400

    except psycopg.errors.UniqueViolation:
        return jsonify(
            {"error": "This site already has an allocation for this offer"}
        ), 409

    except psycopg.Error:
        app.logger.exception("Failed to create allocation")
        return jsonify(
            {"error": "Database operation failed"}
        ), 500

if __name__ == "__main__":
    app.run()
