"""Seed data. Run after the schema exists:

    python -m app.seed            # catalog + first super admin (from .env)
    python -m app.seed --demo     # also two demo staff users (random passwords, printed once)

Safe to re-run: it only adds what is missing and never overwrites existing users.
"""
import secrets
import sys

from sqlalchemy import select

from .catalog import CATEGORIES, SERVICES
from .config import get_settings
from .db import Base, SessionLocal, engine
from .models import Category, Service, StaffPermission, StaffUser
from .security import hash_secret, new_totp_secret, totp_uri


def seed_catalog(db) -> None:
    cats = {c.code: c for c in db.scalars(select(Category))}
    for i, (code, ar, en, dar, den, icon, img, *rest) in enumerate(CATEGORIES):
        if code not in cats:
            c = Category(code=code, name_ar=ar, name_en=en, desc_ar=dar, desc_en=den, icon=icon, image=img, sort_order=i,
                         parent_code=rest[0] if rest else None)
            db.add(c)
            db.flush()
            cats[code] = c
    have = {s.code for s in db.scalars(select(Service))}
    order = {}
    for code, cat, ar, en, dar, den, img in SERVICES:
        order[cat] = order.get(cat, 0) + 1
        if code not in have:
            db.add(Service(code=code, category_id=cats[cat].id, name_ar=ar, name_en=en, desc_ar=dar,
                           desc_en=den, image=img, sort_order=order[cat]))
    db.commit()


def _new_staff(db, username, name, password, is_super=False, female=False, perms=()):
    s = get_settings()
    u = StaffUser(username=username, name=name, password_hash=hash_secret(password), is_super=is_super, female=female)
    for p in perms:
        u.permissions.append(StaffPermission(permission=p))
    uri = None
    if s.otp_mode == "totp":
        u.otp_secret = new_totp_secret()
        uri = totp_uri(u.otp_secret, username)
    db.add(u)
    db.commit()
    return uri


def main() -> None:
    s = get_settings()
    if s.auto_create_tables:
        Base.metadata.create_all(engine)
    db = SessionLocal()
    try:
        seed_catalog(db)
        print("Catalog ready.")
        exists = db.scalar(select(StaffUser).where(StaffUser.username == s.superadmin_username))
        if exists:
            print(f"Super admin '{s.superadmin_username}' already exists, left unchanged.")
        elif len(s.superadmin_password) < 8:
            print("SUPERADMIN_PASSWORD is missing or shorter than 8 characters in .env, super admin NOT created.")
            sys.exit(1)
        else:
            uri = _new_staff(db, s.superadmin_username, s.superadmin_name, s.superadmin_password, is_super=True)
            print(f"Super admin '{s.superadmin_username}' created.")
            if uri:
                print("Add this to your authenticator app (shown once):", uri)
        if "--demo" in sys.argv:
            for username, name, female, perms in [
                ("mona", "منى", True, ("orders", "change_status", "cancel", "returns")),
                ("ahmed", "أحمد", False, ("orders", "change_status")),
            ]:
                if db.scalar(select(StaffUser).where(StaffUser.username == username)):
                    continue
                pw = secrets.token_urlsafe(9)
                uri = _new_staff(db, username, name, pw, female=female, perms=perms)
                print(f"Demo staff {username} password: {pw}" + (f"  authenticator: {uri}" if uri else ""))
    finally:
        db.close()


if __name__ == "__main__":
    main()
