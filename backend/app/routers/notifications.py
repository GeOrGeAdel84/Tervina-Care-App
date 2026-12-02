"""In-app notifications: the bell. The same endpoints for customers (/api/notifications) and staff (/api/admin/notifications)."""
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_customer, current_staff
from ..models import Notification
from ..security import now_utc

router = APIRouter(prefix="/api", tags=["notifications"])


def _list(db: Session, utype: str, uid: int, limit: int) -> schemas.NotificationsOut:
    mine = (Notification.user_type == utype, Notification.user_id == uid)
    unread = db.scalar(select(func.count()).select_from(Notification).where(*mine, Notification.read_at.is_(None))) or 0
    rows = db.scalars(select(Notification).where(*mine).order_by(Notification.id.desc()).limit(limit))
    return schemas.NotificationsOut(unread=unread, items=[
        schemas.NotificationOut(id=n.id, kind=n.kind, request_ref=n.request_ref, title=n.title, body=n.body,
                                created_at=n.created_at, read=n.read_at is not None) for n in rows])


def _read(db: Session, utype: str, uid: int, nid: int | None) -> dict:
    q = update(Notification).where(Notification.user_type == utype, Notification.user_id == uid,
                                   Notification.read_at.is_(None))
    if nid is not None:
        q = q.where(Notification.id == nid)
    db.execute(q.values(read_at=now_utc()))
    db.commit()
    return {"ok": True}


@router.get("/notifications", response_model=schemas.NotificationsOut)
def my_notifications(limit: int = 50, c=Depends(current_customer), db: Session = Depends(get_db)):
    return _list(db, "customer", c.id, min(max(limit, 1), 100))


@router.post("/notifications/read-all")
def my_read_all(c=Depends(current_customer), db: Session = Depends(get_db)):
    return _read(db, "customer", c.id, None)


@router.post("/notifications/{nid}/read")
def my_read(nid: int, c=Depends(current_customer), db: Session = Depends(get_db)):
    return _read(db, "customer", c.id, nid)


@router.get("/admin/notifications", response_model=schemas.NotificationsOut)
def staff_notifications(limit: int = 50, u=Depends(current_staff), db: Session = Depends(get_db)):
    return _list(db, "staff", u.id, min(max(limit, 1), 100))


@router.post("/admin/notifications/read-all")
def staff_read_all(u=Depends(current_staff), db: Session = Depends(get_db)):
    return _read(db, "staff", u.id, None)


@router.post("/admin/notifications/{nid}/read")
def staff_read(nid: int, u=Depends(current_staff), db: Session = Depends(get_db)):
    return _read(db, "staff", u.id, nid)
