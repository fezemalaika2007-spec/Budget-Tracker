
from datetime import timedelta
from email.message import EmailMessage
import os
import smtplib

from flask_jwt_extended import create_access_token, decode_token
from werkzeug.security import generate_password_hash, check_password_hash
from models import db
from models.user import User


# USER REGISTRATION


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



# USER LOGIN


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


# FORGOT PASSWORD


def _send_reset_email(recipient_email, reset_token):
    """Send a password reset token to the user's email via SMTP."""
    smtp_host = os.getenv("SMTP_HOST", "smtp.gmail.com")
    smtp_port = int(os.getenv("SMTP_PORT", "587"))
    smtp_user = os.getenv("SMTP_USER", "").strip()
    smtp_password = os.getenv("SMTP_PASSWORD", "").strip()
    smtp_from = os.getenv("SMTP_FROM", smtp_user).strip()

    if not smtp_user or not smtp_password:
        return False, "Email service is not configured on the server."

    msg = EmailMessage()
    msg["Subject"] = "Budget Tracker - Password Reset Token"
    msg["From"] = smtp_from
    msg["To"] = recipient_email
    msg.set_content(
        "Hello,\n\n"
        "You requested a password reset for your Budget Tracker account.\n"
        "Copy and paste the reset token below into the app (valid for 30 minutes):\n\n"
        f"{reset_token}\n\n"
        "If you did not request this, you can safely ignore this email.\n"
    )

    try:
        with smtplib.SMTP(smtp_host, smtp_port, timeout=15) as server:
            server.starttls()
            server.login(smtp_user, smtp_password)
            server.send_message(msg)
        return True, None
    except Exception:
        return False, "Failed to send reset email. Please try again later."


def forgot_password_request(email):
    user = User.query.filter_by(email=email).first()

    # Return the same response whether or not the account exists.
    response = {
        "message": "If an account exists for this email, a password reset token has been sent to your email.",
        "status": 200
    }

    if user:
        reset_token = create_access_token(
            identity=str(user.id),
            expires_delta=timedelta(minutes=30),
            additional_claims={"purpose": "password_reset"}
        )
        sent, error_message = _send_reset_email(user.email, reset_token)
        if not sent:
            status_code = 501 if "not configured" in (error_message or "") else 500
            return {
                "message": error_message,
                "status": status_code
            }

    return response

# RESET PASSWORD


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