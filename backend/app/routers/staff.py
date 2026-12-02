"""Staff users and their permissions. Needs the `users` permission (super admin has it).
Only a super admin can hand out the `users` permission or edit someone who has it."""
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .. import schemas
from ..config import get_settings
from ..db import get_db
from ..deps import require_perm
from ..helpers import staff_out
from ..models import PERMISSIONS, StaffPermission, StaffUser
from ..security import hash_secret, new_totp_secret, totp_uri

router = APIRouter(prefix="/api/admin/staff", tags=["staff"], dependencies=[Depends(require_perm("users"))])


def _get(db: Session, staff_id: int) -> StaffUser:
    u = db.get(StaffUser, staff_id)
    if not u:
        raise HTTPException(404, "Staff user not found")
    return u


def _set_perms(u: StaffUser, perms: List[str]) -> None:
    wanted = {p for p in perms if p in PERMISSIONS}
    u.permissions[:] = [p for p in u.permissions if p.permission in wanted]
    have = {p.permission for p in u.permissions}
    for p in sorted(wanted - have):
        u.permissions.append(StaffPermission(permission=p))


def _check_grant(me: StaffUser, perms) -> None:
    if not me.is_super and "users" in set(perms or []):
        raise HTTPException(403, "Only a super admin can grant the users permission")


def _check_target(me: StaffUser, u: StaffUser) -> None:
    if not me.is_super and (u.is_super or u.can("users")):
        raise HTTPException(403, "Only a super admin can change this user")


@router.get("/permissions")
def list_permissions():
    return {"permissions": list(PERMISSIONS)}


@router.get("", response_model=List[schemas.StaffOut])
def list_staff(db: Session = Depends(get_db)):
    return [staff_out(u) for u in db.scalars(select(StaffUser).order_by(StaffUser.id))]


@router.post("", response_model=schemas.StaffCreatedOut, status_code=201)
def create_staff(body: schemas.StaffCreateIn, me: StaffUser = Depends(require_perm("users")),
                 db: Session = Depends(get_db)):
    _check_grant(me, body.permissions)
    if db.scalar(select(StaffUser).where(func.lower(StaffUser.username) == body.username.lower())):
        raise HTTPException(status.HTTP_409_CONFLICT, "Username already taken")
    u = StaffUser(username=body.username, name=body.name.strip(), female=body.female,
                  password_hash=hash_secret(body.password))
    uri = None
    if get_settings().otp_mode == "totp":
        u.otp_secret = new_totp_secret()
        uri = totp_uri(u.otp_secret, u.username)
    _set_perms(u, list(body.permissions))
    db.add(u)
    db.commit()
    return schemas.StaffCreatedOut(**staff_out(u).model_dump(), otp_provisioning_uri=uri)


@router.patch("/{staff_id}", response_model=schemas.StaffOut)
def update_staff(staff_id: int, body: schemas.StaffUpdateIn, me: StaffUser = Depends(require_perm("users")),
                 db: Session = Depends(get_db)):
    u = _get(db, staff_id)
    if u.id != me.id:
        _check_target(me, u)
    _check_grant(me, body.permissions)
    if u.is_super and u.id != me.id:
        raise HTTPException(403, "Another super admin cannot be edited")
    if body.active is False and u.id == me.id:
        raise HTTPException(409, "You cannot disable your own account")
    if body.name is not None:
        u.name = body.name.strip()
    if body.female is not None:
        u.female = body.female
    if body.active is not None:
        u.active = body.active
    if body.password is not None:
        u.password_hash = hash_secret(body.password)
        u.failed_logins = 0
        u.locked_until = None
    if body.permissions is not None and not u.is_super:  # super admins always have everything
        _set_perms(u, list(body.permissions))
    db.commit()
    return staff_out(u)


@router.post("/{staff_id}/otp/reset", response_model=schemas.StaffCreatedOut)
def reset_otp(staff_id: int, me: StaffUser = Depends(require_perm("users")), db: Session = Depends(get_db)):
    """totp mode: issue a new authenticator secret. The URI is shown once, to the super admin."""
    if get_settings().otp_mode != "totp":
        raise HTTPException(409, "OTP_MODE is not totp")
    u = _get(db, staff_id)
    _check_target(me, u)
    u.otp_secret = new_totp_secret()
    db.commit()
    return schemas.StaffCreatedOut(**staff_out(u).model_dump(), otp_provisioning_uri=totp_uri(u.otp_secret, u.username))


@router.delete("/{staff_id}", status_code=204)
def delete_staff(staff_id: int, me: StaffUser = Depends(require_perm("users")), db: Session = Depends(get_db)):
    u = _get(db, staff_id)
    _check_target(me, u)
    if u.is_super:
        raise HTTPException(403, "A super admin cannot be deleted")
    if u.id == me.id:
        raise HTTPException(409, "You cannot delete yourself")
    db.delete(u)
    db.commit()
