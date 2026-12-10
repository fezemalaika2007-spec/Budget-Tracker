
from datetime import timedelta
import os

from flask_jwt_extended import create_access_token, decode_token
from werkzeug.security import generate_password_hash, check_password_hash
from google.oauth2 import id_token
from google.auth.transport import requests

from models import db
from models.user import User


# -----------------------------------------
# USER REGISTRATION
# -----------------------------------------

def register_user(full_name, email, password):

    # Check whether the email already exists
    existing_user = User.query.filter_by(email=email).first()

    if existing_user:
        return {
            "message": "An account with this email already exists.",
            "status": 409
        }

    # Hash the password before saving it
    hashed_password = generate_password_hash(password)

    # Create a new user
    new_user = User(
        full_name=full_name,
        email=email,
        password_hash=hashed_password
    )

    try:
        db.session.add(new_user)
        db.session.commit()

        return {
            "message": "Registration successful.",
            "status": 201,
            "data": {
                "user": {
                    "id": new_user.id,
                    "full_name": new_user.full_name,
                    "email": new_user.email
                }
            }
        }

    except Exception:
        db.session.rollback()

        return {
            "message": "An error occurred during registration.",
            "status": 500
        }


# -----------------------------------------
# USER LOGIN
# -----------------------------------------

def login_user(email, password):

    # Find the user using their email
    user = User.query.filter_by(email=email).first()

    # Check whether the user exists
    if not user:
        return {
            "message": "Invalid email or password.",
            "status": 401
        }

    # Verify the entered password
    if not user.password_hash or not check_password_hash(user.password_hash, password):
        return {
            "message": "Invalid email or password.",
            "status": 401
        }

    # Generate JWT access token
    access_token = create_access_token(
        identity=str(user.id)
    )

    return {
        "message": "Login successful.",
        "status": 200,
        "data": {
            "access_token": access_token,
            "user": {
                "id": user.id,
                "full_name": user.full_name,
                "email": user.email
            }
        }
    }


# -----------------------------------------
# FORGOT PASSWORD
# -----------------------------------------

def forgot_password_request(email):
    user = User.query.filter_by(email=email).first()

    # Return the same response whether or not the account exists.
    response = {
        "message": "If an account exists for this email, a password reset token has been generated.",
        "status": 200
    }

    if user:
        reset_token = create_access_token(
            identity=str(user.id),
            expires_delta=timedelta(minutes=30),
            additional_claims={"purpose": "password_reset"}
        )
        response["data"] = {"reset_token": reset_token}

    return response


# -----------------------------------------
# RESET PASSWORD
# -----------------------------------------

def reset_user_password(token, new_password):
    try:
        claims = decode_token(token)
        if claims.get("purpose") != "password_reset":
            raise ValueError("Invalid password reset token")

        user = db.session.get(User, int(claims["sub"]))
        if not user:
            return {"message": "Reset token is invalid.", "status": 400}

        user.password_hash = generate_password_hash(new_password)
        db.session.commit()
        return {"message": "Password reset successful.", "status": 200}
    except Exception:
        db.session.rollback()
        return {"message": "Reset token is invalid or expired.", "status": 400}


# -----------------------------------------
# GOOGLE SIGN-IN
# -----------------------------------------

def google_sign_in_user(google_token):
    client_id = os.getenv("GOOGLE_CLIENT_ID")
    if not client_id:
        return {
            "message": "Google sign-in is not configured.",
            "status": 501
        }

    try:
        claims = id_token.verify_oauth2_token(
            google_token,
            requests.Request(),
            client_id
        )
    except ValueError:
        return {"message": "Invalid Google authentication token.", "status": 401}

    google_id = claims.get("sub")
    email = (claims.get("email") or "").strip().lower()
    full_name = claims.get("name") or email
    if not google_id or not email:
        return {"message": "Google account information is incomplete.", "status": 400}

    user = User.query.filter(
        (User.google_id == google_id) | (User.email == email)
    ).first()

    if user:
        user.google_id = google_id
        if not user.full_name:
            user.full_name = full_name
    else:
        user = User(full_name=full_name, email=email, google_id=google_id)
        db.session.add(user)

    try:
        db.session.commit()
        access_token = create_access_token(identity=str(user.id))
        return {
            "message": "Google sign-in successful.",
            "status": 200,
            "data": {
                "access_token": access_token,
                "user": {
                    "id": user.id,
                    "full_name": user.full_name,
                    "email": user.email
                }
            }
        }
    except Exception:
        db.session.rollback()
        return {"message": "An error occurred during Google sign-in.", "status": 500}
