
import os

from flask import Flask, jsonify
from flask_cors import CORS
from flask_jwt_extended import JWTManager
from dotenv import load_dotenv

from models import db
from models.user import User
from routes.auth_route import auth_bp

load_dotenv()

app = Flask(__name__)

# Database configuration
database_url = os.getenv("DATABASE_URL")
if not database_url:
    raise RuntimeError("DATABASE_URL is required")
if database_url.startswith("postgres://"):
    database_url = "postgresql://" + database_url[len("postgres://"):]
if database_url.startswith("postgresql://"):
    database_url = database_url.replace(
        "postgresql://",
        "postgresql+psycopg2://",
        1
    )
app.config["SQLALCHEMY_DATABASE_URI"] = database_url
app.config["SQLALCHEMY_TRACK_MODIFICATIONS"] = False

# JWT configuration
jwt_secret = os.getenv("JWT_SECRET_KEY")
if not jwt_secret:
    raise RuntimeError("JWT_SECRET_KEY is required")
app.config["JWT_SECRET_KEY"] = jwt_secret
app.config["JWT_ACCESS_TOKEN_EXPIRES"] = 60 * 60

# Initialize extensions
cors_origins = os.getenv("CORS_ORIGINS")
CORS(
    app,
    resources={r"/api/*": {"origins": cors_origins.split(",") if cors_origins else "*"}},
    supports_credentials=False
)
db.init_app(app)
jwt = JWTManager(app)

# Register routes
app.register_blueprint(auth_bp)

# Health check
@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "message": "Budget Tracker API is running!"
    }), 200

# Create database tables
with app.app_context():
    db.create_all()

    # SQLite does not update existing tables through db.create_all().
    # Migrate the original users table before the application accepts requests.
    if app.config["SQLALCHEMY_DATABASE_URI"].startswith("sqlite"):
        with db.engine.begin() as connection:
            columns = {
                row[1]: row
                for row in connection.exec_driver_sql(
                    "PRAGMA table_info(users)"
                ).fetchall()
            }

            if "name" in columns and "full_name" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users RENAME COLUMN name TO full_name"
                )
                columns = {
                    row[1]: row
                    for row in connection.exec_driver_sql(
                        "PRAGMA table_info(users)"
                    ).fetchall()
                }

            if "google_id" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD COLUMN google_id VARCHAR(255)"
                )
                columns["google_id"] = True

            if "created_at" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD COLUMN created_at DATETIME"
                )
                connection.exec_driver_sql(
                    "UPDATE users SET created_at = CURRENT_TIMESTAMP "
                    "WHERE created_at IS NULL"
                )

            if "updated_at" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD COLUMN updated_at DATETIME"
                )
                connection.exec_driver_sql(
                    "UPDATE users SET updated_at = CURRENT_TIMESTAMP "
                    "WHERE updated_at IS NULL"
                )

if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5000,
        debug=os.getenv("FLASK_DEBUG", "0").lower() in {"1", "true", "yes"}
    )
