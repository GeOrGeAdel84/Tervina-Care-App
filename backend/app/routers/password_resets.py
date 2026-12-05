"""Forgotten passwords: the request list and the temporary passwords.

No SMS, WhatsApp or email is sent. The customer asks from the app, the request shows on the
dashboard, an admin issues a temporary password that appears once on the admin's screen and is
told to the customer by phone. The user must set a new password before the app lets them work,
and a temporary password is never stored anywhere in plain text.
"""
import secrets
from datetime import datetime
from typing import List

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_staff, require_perm
from ..models import Customer, PasswordReset, StaffUser
from ..security import hash_secret, now_utc

router = APIRouter(prefix="/api/admin", tags=["password resets"])

# No 0/O/1/l/I: a password that is read out over the phone must not be ambiguous.
_ALPHABET = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def _temp_password(length: int = 10) -> str:
    return "".join(secrets.choice(_ALPHABET) for _ in range(length))


def _close_requests(db: Session, user_type: str, user_id: int, by_id: int) -> None:
    rows = db.scalars(select(PasswordReset).where(PasswordReset.user_type == user_type,
                       PasswordReset.user_id == user_id, PasswordReset.status == "open"))
    for r in rows:
        r.status = "done"
        r.handled_by = by_id
        r.handled_at = now_utc()


@router.get("/password-requests", response_model=List[schemas.PasswordRequestOut])
def list_requests(u: StaffUser = Depends(current_staff), db: Session = Depends(get_db),
                  limit: int = Query(default=100, ge=1, le=500)):
    """Open forgotten-password requests the signed-in user is allowed to handle."""
    out: List[schemas.PasswordRequestOut] = []
    rows = db.scalars(select(PasswordReset).where(PasswordReset.status == "open")
                      .order_by(PasswordReset.id.desc()).limit(limit))
    for r in rows:
        if r.user_type == "customer":
            if not u.can("customers"):
                continue
            c = db.get(Customer, r.user_id)
            if c is None:
                continue
            out.append(schemas.PasswordRequestOut(id=r.id, user_type="customer", user_id=c.id, name=c.name,
                                                  phone=c.phone, created_at=r.created_at))
        elif u.can("users"):
            s = db.get(StaffUser, r.user_id)
            if s is None:
                continue
            out.append(schemas.PasswordRequestOut(id=r.id, user_type="staff", user_id=s.id, name=s.name,
                                                  username=s.username, created_at=r.created_at))
    return out


@router.post("/customers/{customer_id}/temp-password", response_model=schemas.TempPasswordOut)
def customer_temp_password(customer_id: int, u: StaffUser = Depends(require_perm("customers")),
                           db: Session = Depends(get_db)):
    """Give a customer a temporary password. Shown once, here, to the admin who asked."""
    c = db.get(Customer, customer_id)
    if c is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Customer not found")
    pw = _temp_password()
    c.password_hash = hash_secret(pw)
    c.must_change_password = True
    # Any session opened before this reset dies now, so a stolen token cannot keep the account (H1).
    c.pwd_ver = int(c.pwd_ver or 0) + 1
    c.failed_logins = 0
    c.locked_until = None
    _close_requests(db, "customer", c.id, u.id)
    db.commit()
    return schemas.TempPasswordOut(user_type="customer", user_id=c.id, name=c.name, phone=c.phone,
                                   temp_password=pw)


@router.post("/staff/{staff_id}/temp-password", response_model=schemas.TempPasswordOut)
def staff_temp_password(staff_id: int, u: StaffUser = Depends(require_perm("users")),
                        db: Session = Depends(get_db)):
    """Give a staff user a temporary password. The OTP secret is left alone."""
    s = db.get(StaffUser, staff_id)
    if s is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Staff user not found")
    if s.is_super and not u.is_super:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Another super admin cannot be edited")
    pw = _temp_password()
    s.password_hash = hash_secret(pw)
    s.must_change_password = True
    s.pwd_ver = int(s.pwd_ver or 0) + 1
    s.failed_logins = 0
    s.locked_until = None
    _close_requests(db, "staff", s.id, u.id)
    db.commit()
    return schemas.TempPasswordOut(user_type="staff", user_id=s.id, name=s.name, username=s.username,
                                   temp_password=pw)


@router.post("/password-requests/{request_id}/dismiss", status_code=204)
def dismiss(request_id: int, u: StaffUser = Depends(current_staff), db: Session = Depends(get_db)):
    """Close a request without issuing a password (for example the customer found it themselves)."""
    r = db.get(PasswordReset, request_id)
    if r is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Request not found")
    if r.user_type == "customer" and not u.can("customers"):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Missing permission: customers")
    if r.user_type == "staff" and not u.can("users"):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Missing permission: users")
    r.status = "done"
    r.handled_by = u.id
    r.handled_at = now_utc()
    db.commit()
