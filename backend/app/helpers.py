from datetime import timedelta
from typing import Optional

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from .config import get_settings
from sqlalchemy import select
from . import push
from .models import Category, Notification, RequestEvent, Service, ServiceRequest, StaffUser
from . import schemas
from .security import now_utc


def check_locked(user) -> None:
    if isinstance(user, StaffUser):
        return  # staff and admins are never locked out: they would be stuck with no way back in
    if user.locked_until and user.locked_until > now_utc():
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many failed attempts. Try again later.")


def register_failure(db: Session, user) -> None:
    if isinstance(user, StaffUser):
        return  # no lockout for staff; the per-IP rate limit and the OTP still apply
    s = get_settings()
    user.failed_logins = (user.failed_logins or 0) + 1
    if user.failed_logins >= s.max_failed_logins:
        user.locked_until = now_utc() + timedelta(minutes=s.lockout_minutes)
        user.failed_logins = 0
    db.commit()


def register_success(db: Session, user) -> None:
    user.failed_logins = 0
    user.locked_until = None
    user.last_login_at = now_utc()
    db.commit()


def category_out(c: Category, has_children: bool = False) -> schemas.CategoryOut:
    return schemas.CategoryOut(has_children=has_children, id=c.code, name_ar=c.name_ar, name_en=c.name_en, desc_ar=c.desc_ar,
                               desc_en=c.desc_en, icon=c.icon, image=c.image)


def service_out(s: Service) -> schemas.ServiceOut:
    return schemas.ServiceOut(id=s.code, category_id=s.category.code, name_ar=s.name_ar, name_en=s.name_en,
                              desc_ar=s.desc_ar, desc_en=s.desc_en, image=s.image)


def staff_out(u: StaffUser) -> schemas.StaffOut:
    return schemas.StaffOut(id=u.id, username=u.username, name=u.name, is_super=u.is_super, female=u.female,
                            active=u.active, permissions=u.perm_names,
                            must_change_password=bool(u.must_change_password))


def _f(v) -> Optional[float]:
    return None if v is None else float(v)


def _base(r: ServiceRequest) -> dict:
    return dict(
        id=r.ref or str(r.id), service_id=r.service.code, service_name_ar=r.service.name_ar,
        service_name_en=r.service.name_en, category_id=r.service.category.code,
        patient_name=r.patient_name, phone=r.phone, address=r.address, landmark=r.landmark, floor=r.floor or "", apartment=r.apartment or "",
        symptoms=r.symptoms, notes=r.notes, preferred_time=r.preferred_time, caregiver_gender=r.caregiver_gender, patient_gender=r.patient_gender, status=r.status,
        price=_f(r.price), visit_time=r.visit_time, paid_online=r.paid_online,
        cancel_reason=r.cancel_reason, cancelled_by=r.cancelled_by,
        refund_state=r.refund_state, refund_amount=_f(r.refund_amount),
        refund_reason=r.refund_reason, created_at=r.created_at, updated_at=r.updated_at,
        files=[schemas.FileOut(id=f.id, name=f.original_name, mime=f.mime, size=f.size) for f in r.files],
        lat=_f(r.lat), lng=_f(r.lng),
        quotes=[schemas.QuoteOut(id=q.id, price=float(q.price), visit_time=q.visit_time, note=q.note,
                                 state=q.state, created_at=q.created_at) for q in r.quotes],
    )


def request_out(r: ServiceRequest) -> schemas.RequestOut:
    return schemas.RequestOut(**_base(r))


def admin_request_out(r: ServiceRequest) -> schemas.AdminRequestOut:
    return schemas.AdminRequestOut(**_base(r), customer_id=r.customer_id, service_default_price=_f(r.service.default_price), map_address=r.map_address,
                                   map_address_source=r.map_address_source, customer_name=r.customer.name,
                                   deleted=r.deleted_at is not None)


def log_event(db: Session, req: ServiceRequest, actor_type: str, actor_id: Optional[int], action: str,
              details: Optional[dict] = None) -> None:
    db.add(RequestEvent(request_id=req.id, actor_type=actor_type, actor_id=actor_id, action=action,
                        details=details))


def notify_customer(db: Session, req: ServiceRequest, kind: str, title: str, body: str = "") -> None:
    db.add(Notification(user_type="customer", user_id=req.customer_id, kind=kind, request_ref=req.ref,
                        title=title, body=body[:255]))
    # Same message to the phone (no-op unless Firebase is set up on the server).
    push.notify_users(db, "customer", [req.customer_id], title, body, {"kind": kind, "ref": req.ref or ""})


def notify_staff(db: Session, req: ServiceRequest, perm: str, kind: str, title: str, body: str = "",
                 skip_id: Optional[int] = None) -> None:
    """One row for every active staff user who holds `perm` (super admins hold everything)."""
    ids = []
    for u in db.scalars(select(StaffUser).where(StaffUser.active.is_(True))):
        if u.id != skip_id and u.can(perm):
            db.add(Notification(user_type="staff", user_id=u.id, kind=kind, request_ref=req.ref,
                                title=title, body=body[:255]))
            ids.append(u.id)
    if ids:
        push.notify_users(db, "staff", ids, title, body, {"kind": kind, "ref": req.ref or ""})
