"""Device registration for push notifications.

The app sends its Firebase token after sign-in; the server stores it and sends the same
notifications it already writes to the in-app bell. With Firebase not configured on the
server these endpoints still work and sending is a silent no-op.
"""
from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_customer, current_staff
from ..models import Customer, DeviceToken, StaffUser
from ..security import now_utc

router = APIRouter(prefix="/api", tags=["push"])


def _register(db: Session, user_type: str, user_id: int, token: str, platform: str) -> None:
    row = db.scalar(select(DeviceToken).where(DeviceToken.token == token))
    if row is None:
        db.add(DeviceToken(user_type=user_type, user_id=user_id, token=token,
                           platform=(platform or "android")[:20], last_seen=now_utc()))
    else:  # same phone, maybe a different account: the newest sign-in owns it
        row.user_type = user_type
        row.user_id = user_id
        row.platform = (platform or "android")[:20]
        row.last_seen = now_utc()
    db.commit()


@router.post("/push/register", status_code=status.HTTP_204_NO_CONTENT)
def register_customer(body: schemas.PushTokenIn, c: Customer = Depends(current_customer),
                      db: Session = Depends(get_db)):
    _register(db, "customer", c.id, body.token, body.platform)


@router.post("/push/unregister", status_code=status.HTTP_204_NO_CONTENT)
def unregister_customer(body: schemas.PushTokenIn, c: Customer = Depends(current_customer),
                        db: Session = Depends(get_db)):
    row = db.scalar(select(DeviceToken).where(DeviceToken.token == body.token,
                                             DeviceToken.user_type == "customer",
                                             DeviceToken.user_id == c.id))
    if row is not None:
        db.delete(row)
        db.commit()


@router.post("/admin/push/register", status_code=status.HTTP_204_NO_CONTENT)
def register_staff(body: schemas.PushTokenIn, u: StaffUser = Depends(current_staff),
                   db: Session = Depends(get_db)):
    _register(db, "staff", u.id, body.token, body.platform)


@router.post("/admin/push/unregister", status_code=status.HTTP_204_NO_CONTENT)
def unregister_staff(body: schemas.PushTokenIn, u: StaffUser = Depends(current_staff),
                     db: Session = Depends(get_db)):
    row = db.scalar(select(DeviceToken).where(DeviceToken.token == body.token,
                                             DeviceToken.user_type == "staff",
                                             DeviceToken.user_id == u.id))
    if row is not None:
        db.delete(row)
        db.commit()
