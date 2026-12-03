"""Set a new password for a staff or admin user straight from the server.

This is the way back in for the super admin himself when he cannot sign in, and for any staff
user when nobody can reach the dashboard. It asks for the new password twice without showing it,
so it never appears on screen, in the shell history or in the process list, and it is never
written to a file or a log. Only the hash is stored.

    /opt/tervina/venv/bin/python -m scripts.reset_staff_password admin

The authenticator (OTP) secret is left alone; use scripts/reset_otp.py for that.
"""
import getpass
import sys

from sqlalchemy import select

from app.db import SessionLocal
from app.models import StaffUser
from app.security import hash_secret

MIN_LEN, MAX_LEN = 8, 128


def list_staff(db) -> None:
    rows = db.scalars(select(StaffUser).order_by(StaffUser.id)).all()
    if not rows:
        print("No staff users in the database.")
        return
    print("Staff users:")
    for u in rows:
        flags = ["super" if u.is_super else "staff"]
        if not u.active:
            flags.append("disabled")
        if u.must_change_password:
            flags.append("must change password")
        print(f"  {u.username:<24} {u.name:<24} {', '.join(flags)}")


def ask_password() -> str:
    while True:
        p1 = getpass.getpass("New password: ")
        if len(p1) < MIN_LEN:
            print(f"Too short, at least {MIN_LEN} characters.")
            continue
        if len(p1) > MAX_LEN:
            print(f"Too long, at most {MAX_LEN} characters.")
            continue
        if p1 != getpass.getpass("Repeat the new password: "):
            print("The two do not match, try again.")
            continue
        return p1


def main(argv) -> int:
    names = [a for a in argv if not a.startswith("-")]
    db = SessionLocal()
    try:
        if not names:
            list_staff(db)
            print("Usage: python -m scripts.reset_staff_password <username>")
            return 2
        u = db.scalar(select(StaffUser).where(StaffUser.username == names[0]))
        if u is None:
            print(f"No staff user with username '{names[0]}'.")
            list_staff(db)
            return 1
        print(f"Staff user {u.username} ({u.name})", flush=True)
        password = ask_password()
        u.password_hash = hash_secret(password)
        u.must_change_password = False
        u.failed_logins = 0
        u.locked_until = None
        db.commit()
        print("New password saved. The OTP secret was not touched, so the authenticator code is the same.")
        print("Nothing was written to a file and the password was not printed.")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
