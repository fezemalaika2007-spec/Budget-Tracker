
from datetime import datetime, timezone

from models import db


class User(db.Model):

    # Database table name
    __tablename__ = "users"

    # Primary key
    id = db.Column(
        db.Integer,
        primary_key=True
    )

    # User's full name
    full_name = db.Column(
        db.String(150),
        nullable=False
    )

    # User's email address (must be unique)
    email = db.Column(
        db.String(150),
        unique=True,
        nullable=False,
        index=True
    )

    # Hashed password (never store plain-text passwords)
    password_hash = db.Column(
        db.String(255),
        nullable=True
    )

    # Google authentication ID
    google_id = db.Column(
        db.String(255),
        unique=True,
        nullable=True
    )

    # Account creation date
    created_at = db.Column(
        db.DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    # Last account update
    updated_at = db.Column(
        db.DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    # Represent the user object
    def __repr__(self):
        return f"<User {self.email}>"

    # Convert user information into a dictionary
    def to_dict(self):

        return {
            "id": self.id,
            "full_name": self.full_name,
            "email": self.email,
            "created_at": (
                self.created_at.isoformat()
                if self.created_at else None
            )
        }
