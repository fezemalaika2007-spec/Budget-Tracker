
import re

from flask import Blueprint, request, jsonify

from services.auth_service import (
    register_user,
    login_user,
    forgot_password_request,
    reset_user_password,
    google_sign_in_user
)


# ==========================================================
# AUTHENTICATION BLUEPRINT
# ==========================================================

auth_bp = Blueprint(
    "auth",
    __name__,
    url_prefix="/api/auth"
)


# ==========================================================
# COMMON VALIDATION FUNCTIONS
# ==========================================================

def valid_email(email):

    pattern = r"^[^@\s]+@[^@\s]+\.[^@\s]+$"

    return bool(re.match(pattern, email))


def api_response(message, status_code=200, **extra):

    return jsonify({
        "message": message,
        **extra
    }), status_code


# ==========================================================
# 1. USER REGISTRATION
# ==========================================================

@auth_bp.route("/register", methods=["POST"])
def register():

    data = request.get_json(silent=True) or {}

    full_name = data.get("full_name", "").strip()
    email = data.get("email", "").strip().lower()
    password = data.get("password", "")
    confirm_password = data.get("confirm_password", "")

    # Validate required fields.
    if not all([
        full_name,
        email,
        password,
        confirm_password
    ]):

        return api_response(
            "Please fill in all fields.",
            400
        )

    # Validate email.
    if not valid_email(email):

        return api_response(
            "Please enter a valid email address.",
            400
        )

    # Validate password length.
    if len(password) < 6:

        return api_response(
            "Password must contain at least 6 characters.",
            400
        )

    # Validate password confirmation.
    if password != confirm_password:

        return api_response(
            "Passwords do not match.",
            400
        )

    # Delegate registration to authentication service.
    result = register_user(
        full_name=full_name,
        email=email,
        password=password
    )

    return api_response(
        result["message"],
        result["status"],
        **result.get("data", {})
    )


# ==========================================================
# 2. USER LOGIN
# ==========================================================

@auth_bp.route("/login", methods=["POST"])
def login():

    data = request.get_json(silent=True) or {}

    email = data.get("email", "").strip().lower()
    password = data.get("password", "")

    # Validate required fields.
    if not email or not password:

        return api_response(
            "Please enter your email and password.",
            400
        )

    # Validate email.
    if not valid_email(email):

        return api_response(
            "Please enter a valid email address.",
            400
        )

    # Delegate login to authentication service.
    result = login_user(
        email=email,
        password=password
    )

    return api_response(
        result["message"],
        result["status"],
        **result.get("data", {})
    )


# ==========================================================
# 3. FORGOT PASSWORD
# ==========================================================

@auth_bp.route("/forgot-password", methods=["POST"])
def forgot_password():

    data = request.get_json(silent=True) or {}

    email = data.get("email", "").strip().lower()

    # Validate email input.
    if not email:

        return api_response(
            "Please enter your email address.",
            400
        )

    if not valid_email(email):

        return api_response(
            "Please enter a valid email address.",
            400
        )

    # Delegate password recovery to service.
    result = forgot_password_request(
        email=email
    )

    return api_response(
        result["message"],
        result["status"],
        **result.get("data", {})
    )


# ==========================================================
# 4. RESET PASSWORD
# ==========================================================

@auth_bp.route("/reset-password", methods=["POST"])
def reset_password():

    data = request.get_json(silent=True) or {}

    token = data.get("token", "")
    new_password = data.get("new_password", "")
    confirm_password = data.get("confirm_password", "")

    if not all([
        token,
        new_password,
        confirm_password
    ]):

        return api_response(
            "All fields are required.",
            400
        )

    if len(new_password) < 6:

        return api_response(
            "Password must contain at least 6 characters.",
            400
        )

    if new_password != confirm_password:

        return api_response(
            "Passwords do not match.",
            400
        )

    result = reset_user_password(
        token=token,
        new_password=new_password
    )

    return api_response(
        result["message"],
        result["status"]
    )


# ==========================================================
# 5. GOOGLE SIGN-IN
# ==========================================================

@auth_bp.route("/google", methods=["POST"])
def google_sign_in():

    data = request.get_json(silent=True) or {}

    google_token = data.get("id_token", "")

    if not google_token:

        return api_response(
            "Google authentication token is required.",
            400
        )

    # Delegate Google authentication to service.
    result = google_sign_in_user(
        google_token=google_token
    )

    return api_response(
        result["message"],
        result["status"],
        **result.get("data", {})
    )
