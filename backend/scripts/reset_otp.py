"""Enroll or reset the authenticator (TOTP) secret for a staff user.

Run it on the server, from the backend folder, with the app's own virtualenv:

    /opt/tervina/venv/bin/python -m scripts.reset_otp admin

It writes a new secret for that user in the database and prints the otpauth://
link once, on this terminal only. Nothing is written to a file and nothing is
sent anywhere. The user then adds the link (or the secret) to the authenticator
app and signs in again from the start.

Options:
    --unlock   also clear failed sign-in attempts and any lock on the account
    (no username)   list the staff usernames and exit

Safe to re-run: each run replaces the previous secret, so the old entry in the
authenticator app stops working.
"""
import sys

from sqlalchemy import select

from app.config import get_settings
from app.db import SessionLocal
from app.models import StaffUser
from app.security import new_totp_secret, totp_uri


def list_staff(db) -> None:
    rows = db.scalars(select(StaffUser).order_by(StaffUser.id)).all()
    if not rows:
        print("No staff users in the database.")
        return
    print("Staff users:")
    for u in rows:
        flags = []
        if u.is_super:
            flags.append("super")
        if not u.active:
            flags.append("disabled")
        flags.append("otp set" if u.otp_secret else "no otp")
        print(f"  {u.username:<24} {u.name:<24} {', '.join(flags)}")


def main(argv) -> int:
    names = [a for a in argv if not a.startswith("-")]
    unlock = "--unlock" in argv
    s = get_settings()
    db = SessionLocal()
    try:
        if not names:
            print(f"OTP mode in .env: {s.otp_mode}")
            list_staff(db)
            print("Usage: python -m scripts.reset_otp <username> [--unlock]")
            return 2

        username = names[0]
        u = db.scalar(select(StaffUser).where(StaffUser.username == username))
        if u is None:
            print(f"No staff user with username '{username}'.")
            list_staff(db)
            return 1

        secret = new_totp_secret()
        u.otp_secret = secret
        if unlock:
            u.failed_logins = 0
            u.locked_until = None
        db.commit()

        print(f"OTP mode in .env: {s.otp_mode}")
        if s.otp_mode != "totp":
            print("WARNING: OTP_MODE is not 'totp', so this secret will not be used until you set OTP_MODE=totp and restart the service.")
        print(f"New authenticator secret for '{u.username}' (shown once, not saved): {secret}")
        print("Add this link to the authenticator app:")
        print(totp_uri(secret, u.username))
        if unlock:
            print("Failed sign-in attempts cleared and any lock removed.")
        print("Done. Nothing was written to a file.")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
