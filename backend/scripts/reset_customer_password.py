"""Set a new password for a customer, or unlock a locked customer account.

Run it on the server, from the backend folder, with the app's own virtualenv:

    /opt/tervina/venv/bin/python -m scripts.reset_customer_password 01234567890

It asks for the new password twice without showing it, so the password never
appears on screen, in the shell history or in the process list, and it is never
written to a file or a log. Only the hash is stored, the same way sign-up does it.

The phone can be written in any form (01..., +201..., 00201...). A short number
is read as the customer id.

Options:
    --unlock   only clear the lock and the failed sign-in counter, keep the password
    (no phone or id)   list the customers and exit

Note: signing in with the new password works right away. A session token that is
already on some phone stays valid until it expires, because tokens are not tied
to the password.
"""
import getpass
import re
import sys

from sqlalchemy import select

from app.db import SessionLocal
from app.models import Customer
from app.security import hash_secret, normalize_phone, now_utc

MIN_LEN, MAX_LEN = 6, 128


def list_customers(db) -> None:
    rows = db.scalars(select(Customer).order_by(Customer.id)).all()
    if not rows:
        print("No customers in the database.")
        return
    now = now_utc()
    print("Customers:")
    for c in rows:
        flags = []
        if not c.active:
            flags.append("disabled")
        if c.locked_until and c.locked_until > now:
            flags.append(f"locked until {c.locked_until} UTC")
        if c.failed_logins:
            flags.append(f"{c.failed_logins} failed")
        last = c.last_login_at.strftime("%Y-%m-%d %H:%M") if c.last_login_at else "never"
        print(f"  id {c.id:<6} {c.phone:<14} {c.name:<24} last login {last:<16} {', '.join(flags)}")


def find(db, arg: str):
    arg = arg.strip()
    if re.fullmatch(r"\d{1,6}", arg):
        c = db.get(Customer, int(arg))
        if c is not None:
            return c
    try:
        phone = normalize_phone(arg)
    except ValueError:
        phone = None
    if phone:
        c = db.scalar(select(Customer).where(Customer.phone == phone))
        if c is not None:
            return c
    return None


def ask_password() -> str:
    while True:
        p1 = getpass.getpass("New password: ")
        if len(p1) < MIN_LEN:
            print(f"Too short, at least {MIN_LEN} characters.")
            continue
        if len(p1) > MAX_LEN:
            print(f"Too long, at most {MAX_LEN} characters.")
            continue
        p2 = getpass.getpass("Repeat the new password: ")
        if p1 != p2:
            print("The two do not match, try again.")
            continue
        return p1


def main(argv) -> int:
    args = [a for a in argv if not a.startswith("-")]
    unlock_only = "--unlock" in argv
    db = SessionLocal()
    try:
        if not args:
            list_customers(db)
            print("Usage: python -m scripts.reset_customer_password <phone or id> [--unlock]")
            return 2

        c = find(db, args[0])
        if c is None:
            print(f"No customer with phone or id '{args[0]}'.")
            list_customers(db)
            return 1

        now = now_utc()
        state = []
        if not c.active:
            state.append("DISABLED (sign-in will still be refused until the account is enabled)")
        if c.locked_until and c.locked_until > now:
            state.append(f"locked until {c.locked_until} UTC")
        if c.failed_logins:
            state.append(f"{c.failed_logins} failed attempts")
        print(f"Customer id {c.id}, phone {c.phone}, name {c.name}" + (f" [{'; '.join(state)}]" if state else ""),
              flush=True)

        if unlock_only:
            c.failed_logins = 0
            c.locked_until = None
            db.commit()
            print("Lock and failed attempts cleared. The password was not changed.")
            return 0

        password = ask_password()
        c.password_hash = hash_secret(password)
        c.failed_logins = 0
        c.locked_until = None
        db.commit()
        print(f"New password saved for customer id {c.id} ({c.phone}). Lock and failed attempts cleared.")
        print("Nothing was written to a file and the password was not printed.")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
