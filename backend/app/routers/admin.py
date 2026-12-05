"""Staff side: username + password + OTP sign in, request handling by permission."""
import hmac
from datetime import timedelta
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from .. import schemas
from .. import geocode
from ..config import get_settings
from ..db import get_db
from ..deps import current_staff, require_perm
from ..helpers import (admin_request_out, check_locked, log_event, notify_customer, notify_staff, register_failure, register_success,
                       staff_out)
from ..models import OtpChallenge, ServiceRequest, StaffUser, Quote
from ..security import (create_token, hash_secret, new_challenge_id, now_utc, totp_match_step, verify_secret)

router = APIRouter(prefix="/api/admin", tags=["admin"])

_DUMMY = hash_secret("not-a-real-password")
_BAD_LOGIN = "اسم المستخدم أو كلمة المرور غير صحيحة / Wrong username or password"


# ---------------------------------------------------------------- sign in
@router.post("/login", response_model=schemas.StaffChallengeOut)
def login(body: schemas.StaffLoginIn, db: Session = Depends(get_db)):
    """Step 1: username + password. Returns a short lived challenge to complete with the OTP."""
    s = get_settings()
    u = db.scalar(select(StaffUser).where(func.lower(StaffUser.username) == body.username.strip().lower()))
    if u is None:
        verify_secret(body.password, _DUMMY)
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, _BAD_LOGIN)
    check_locked(u)
    if not verify_secret(body.password, u.password_hash):
        register_failure(db, u)
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, _BAD_LOGIN)
    if not u.active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "الحساب موقوف / Account disabled")
    # ADMIN_OTP_REQUIRED=true (the default) is the full sign-in: password, then a challenge and a code.
    # With it false the password alone signs the admin in. An account that already enrolled a secret is
    # NOT exempt: this branch runs before the secret is ever looked at. In production the flag can only
    # be false when ALLOW_PASSWORD_ONLY_ADMIN=true is set on purpose (see config.Settings.check).
    if not s.admin_otp_required:
        register_success(db, u)
        return schemas.StaffChallengeOut(
            challenge_id="", otp_mode=s.otp_mode, expires_in_seconds=0, otp_required=False,
            token=create_token(u.id, "staff", s.staff_token_hours, pwd_ver=u.pwd_ver,
                                tmp=u.must_change_password), staff=staff_out(u))
    if s.otp_mode == "totp" and not u.otp_secret:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            "OTP is not set up for this account. Ask the super admin to reset it.")
    # One challenge is 5 code tries, so the per-challenge cap alone is no cap at all: limit how many
    # challenges one account can mint per hour.
    hour_ago = now_utc() - timedelta(hours=1)
    recent = db.scalar(select(func.count()).select_from(OtpChallenge).where(
        OtpChallenge.staff_id == u.id, OtpChallenge.created_at >= hour_ago)) or 0
    if recent >= s.otp_challenges_per_hour:
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many sign-in attempts. Try again later.")
    ch = OtpChallenge(id=new_challenge_id(), staff_id=u.id, created_at=now_utc(),
                      expires_at=now_utc() + timedelta(minutes=s.otp_ttl_minutes))
    db.add(ch)
    db.commit()
    return schemas.StaffChallengeOut(
        challenge_id=ch.id, otp_mode=s.otp_mode, expires_in_seconds=s.otp_ttl_minutes * 60,
        otp_required=True,
        dev_hint="Dev mode: the code is DEV_OTP from your .env" if s.otp_mode == "dev" else None)


@router.post("/verify-otp", response_model=schemas.StaffTokenOut)
def verify_otp(body: schemas.OtpVerifyIn, db: Session = Depends(get_db)):
    """Step 2: the OTP. Returns the staff session token."""
    s = get_settings()
    ch = db.get(OtpChallenge, body.challenge_id)
    bad = HTTPException(status.HTTP_401_UNAUTHORIZED, "الكود غير صحيح أو انتهت صلاحيته / Wrong or expired code")
    if ch is None or ch.used or ch.expires_at < now_utc() or ch.attempts >= s.max_failed_logins:
        raise bad
    u = db.get(StaffUser, ch.staff_id)
    if u is None or not u.active:
        raise bad
    check_locked(u)
    code = body.code.strip()
    step = None
    if s.otp_mode == "dev":
        ok = hmac.compare_digest(code, s.dev_otp)
    else:
        step = totp_match_step(u.otp_secret, code) if u.otp_secret else None
        # A code that already signed someone in cannot be used again inside its window.
        ok = step is not None and (u.otp_last_step is None or step > u.otp_last_step)
    if not ok:
        ch.attempts += 1
        db.commit()
        register_failure(db, u)
        raise bad
    ch.used = True
    if step is not None:
        u.otp_last_step = step
    register_success(db, u)
    token = create_token(u.id, "staff", s.staff_token_hours, pwd_ver=u.pwd_ver, tmp=u.must_change_password)
    return schemas.StaffTokenOut(token=token, staff=staff_out(u))


@router.get("/me", response_model=schemas.StaffOut)
def me(u: StaffUser = Depends(current_staff)):
    return staff_out(u)


@router.post("/me/password", response_model=schemas.StaffTokenOut)
def change_password(body: schemas.PasswordChangeIn, request: Request,
                    u: StaffUser = Depends(current_staff), db: Session = Depends(get_db)):
    """Set a new password. A temporary password needs no current one, but only the session that signed in
    with it may set the real one. Every older token for this account stops working, and this session gets
    a fresh one back."""
    claims = getattr(request.state, "token_claims", {}) or {}
    if u.must_change_password:
        if not int(claims.get("tmp", 0)):
            raise HTTPException(status.HTTP_403_FORBIDDEN, "Sign in with the temporary password first")
    elif not verify_secret(body.current_password, u.password_hash):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Current password is wrong")
    u.password_hash = hash_secret(body.new_password)
    u.must_change_password = False
    u.pwd_ver = int(u.pwd_ver or 0) + 1
    u.failed_logins = 0
    u.locked_until = None
    db.commit()
    s = get_settings()
    return schemas.StaffTokenOut(token=create_token(u.id, "staff", s.staff_token_hours, pwd_ver=u.pwd_ver),
                                 staff=staff_out(u))


# --------------------------------------------------------------- requests
def _get(db: Session, ref: str, include_deleted: bool = False) -> ServiceRequest:
    q = select(ServiceRequest).where(ServiceRequest.ref == ref)
    if not include_deleted:
        q = q.where(ServiceRequest.deleted_at.is_(None))
    r = db.scalar(q)
    if not r:
        raise HTTPException(404, "Request not found")
    return r


@router.get("/requests", response_model=List[schemas.AdminRequestOut])
def list_requests(
    status_: Optional[str] = Query(default=None, alias="status"),
    q: Optional[str] = Query(default=None, max_length=80),
    include_deleted: bool = False,
    limit: int = Query(default=20, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    u: StaffUser = Depends(require_perm("orders")),
    db: Session = Depends(get_db),
):
    stmt = select(ServiceRequest)
    if not (include_deleted and u.can("delete")):
        stmt = stmt.where(ServiceRequest.deleted_at.is_(None))
    if status_:
        stmt = stmt.where(ServiceRequest.status == status_)
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(ServiceRequest.ref.like(like), ServiceRequest.patient_name.like(like),
                              ServiceRequest.phone.like(like)))
    rows = db.scalars(stmt.order_by(ServiceRequest.id.desc()).limit(limit).offset(offset))
    return [admin_request_out(r) for r in rows.unique()]


@router.get("/stats")
def stats(u: StaffUser = Depends(require_perm("orders")), db: Session = Depends(get_db)):
    rows = db.execute(select(ServiceRequest.status, func.count()).where(ServiceRequest.deleted_at.is_(None))
                      .group_by(ServiceRequest.status)).all()
    counts = {s: n for s, n in rows}
    refunds = db.scalar(select(func.count()).where(ServiceRequest.deleted_at.is_(None),
                                                   ServiceRequest.refund_state == "requested")) or 0
    return {"by_status": counts, "total": sum(counts.values()), "refunds_requested": refunds}


@router.get("/requests/{ref}", response_model=schemas.AdminRequestOut)
def get_request(ref: str, u: StaffUser = Depends(require_perm("orders")), db: Session = Depends(get_db)):
    return admin_request_out(_get(db, ref, include_deleted=u.can("delete")))


@router.post("/requests/{ref}/map-address", response_model=schemas.AdminRequestOut)
def refresh_map_address(ref: str, u: StaffUser = Depends(require_perm("orders")), db: Session = Depends(get_db)):
    """Turn the customer's saved coordinates into a readable address and store it on the request."""
    r = _get(db, ref, include_deleted=u.can("delete"))
    if r.lat is None or r.lng is None:
        raise HTTPException(409, "العميل لم يسجل موقعه / The customer did not save a location")
    addr, source = geocode.reverse(float(r.lat), float(r.lng))
    if not addr:
        raise HTTPException(502, "تعذر تحويل الموقع لعنوان الآن، حاول بعد قليل / Could not look up the address now, try again shortly")
    r.map_address, r.map_address_source = addr, source
    log_event(db, r, "staff", u.id, "map_address", {"source": source})
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


@router.post("/requests/{ref}/quote", response_model=schemas.AdminRequestOut)
def send_quote(ref: str, body: schemas.QuoteIn, u: StaffUser = Depends(require_perm("change_status")),
               db: Session = Depends(get_db)):
    r = _get(db, ref)
    if r.status not in ("new", "quoted"):
        raise HTTPException(409, f"Cannot quote a request that is {r.status}")
    for old in r.quotes:
        if old.state == "offered":
            old.state = "superseded"
    db.add(Quote(request_id=r.id, price=body.price, visit_time=body.visit_time.strip(), note=body.note.strip(),
                 created_by=u.id))
    r.status = "quoted"
    r.price = body.price
    r.visit_time = body.visit_time.strip()
    log_event(db, r, "staff", u.id, "quoted", {"price": body.price, "visit_time": body.visit_time})
    notify_customer(db, r, "quoted", f"وصلك عرض سعر للطلب {r.ref}", f"السعر {body.price:g} جنيه")
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


_NEXT = {"confirmed": ("new", "quoted"), "on_way": ("confirmed",), "done": ("on_way",)}


@router.post("/requests/{ref}/status", response_model=schemas.AdminRequestOut)
def change_status(ref: str, body: schemas.StatusIn, u: StaffUser = Depends(require_perm("change_status")),
                  db: Session = Depends(get_db)):
    r = _get(db, ref)
    if r.status not in _NEXT[body.status]:
        raise HTTPException(409, f"Cannot move a {r.status} request to {body.status}")
    if body.status == "confirmed":
        for q in r.quotes:
            if q.state == "offered":
                q.state = "superseded"
    if body.status == "confirmed":
        # A price is required to confirm: the one typed now, the one already quoted, or the service default.
        price = body.price if body.price is not None else (r.price if r.price is not None else r.service.default_price)
        if price is None or float(price) <= 0:
            raise HTTPException(422, "حدد سعر الخدمة قبل التأكيد / Set the price before confirming")
        body.price = float(price)
    old = r.status
    r.status = body.status
    if body.price is not None:
        r.price = body.price
    if body.visit_time:
        r.visit_time = body.visit_time.strip()
    elif body.status == "confirmed" and not r.visit_time and r.preferred_time:
        r.visit_time = r.preferred_time  # confirm = take the requested time as is
    if body.paid_online is not None:
        r.paid_online = body.paid_online
    log_event(db, r, "staff", u.id, "status", {"from": old, "to": body.status, "price": body.price})
    if body.status == "confirmed":
        notify_customer(db, r, "confirmed", f"تم تأكيد ميعاد الزيارة {r.ref}", r.visit_time or "")
    elif body.status == "on_way":
        notify_customer(db, r, "on_way", f"الممرض في الطريق {r.ref}", r.visit_time or "")
    elif body.status == "done":
        notify_customer(db, r, "done", f"تم إنهاء الطلب {r.ref}", "")
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


@router.post("/requests/{ref}/visit-time", response_model=schemas.AdminRequestOut)
def set_visit_time(ref: str, body: schemas.VisitTimeIn, u: StaffUser = Depends(require_perm("change_status")),
                   db: Session = Depends(get_db)):
    r = _get(db, ref)
    if r.status in ("done", "cancelled", "declined"):
        raise HTTPException(409, "Cannot change the visit time of a closed request")
    old = r.visit_time
    r.visit_time = body.visit_time.strip()
    log_event(db, r, "staff", u.id, "visit_time", {"from": old, "to": r.visit_time})
    notify_customer(db, r, "visit_time", f"تم تعديل ميعاد الزيارة {r.ref}", r.visit_time or "")
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


@router.post("/requests/{ref}/cancel", response_model=schemas.AdminRequestOut)
def cancel(ref: str, body: schemas.CancelIn, u: StaffUser = Depends(require_perm("cancel")),
           db: Session = Depends(get_db)):
    r = _get(db, ref)
    if r.status in ("done", "cancelled", "declined"):
        raise HTTPException(409, f"A {r.status} request cannot be cancelled")
    old = r.status
    r.status = "cancelled"
    r.cancelled_by = "staff"
    r.cancel_reason = body.reason.strip()
    for q in r.quotes:
        if q.state == "offered":
            q.state = "superseded"
    log_event(db, r, "staff", u.id, "cancelled", {"from": old, "reason": body.reason})
    notify_customer(db, r, "cancelled", f"تم إلغاء الطلب {r.ref}", body.reason.strip())
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


@router.post("/requests/{ref}/refund", response_model=schemas.AdminRequestOut)
def refund(ref: str, body: schemas.RefundIn, u: StaffUser = Depends(require_perm("returns")),
           db: Session = Depends(get_db)):
    """Returns: record a refund request, or mark the money as returned. Only for completed requests."""
    r = _get(db, ref)
    if r.status != "done":
        raise HTTPException(409, "Only completed requests can be returned")
    if r.refund_state == "refunded":
        raise HTTPException(409, "Already refunded")
    if r.price is not None and body.amount > float(r.price):
        raise HTTPException(422, "Refund amount is larger than the request price")
    r.refund_state = "refunded" if body.action == "refund" else "requested"
    r.refund_amount = body.amount
    r.refund_reason = body.reason.strip()
    log_event(db, r, "staff", u.id, "refund_" + body.action, {"amount": body.amount, "reason": body.reason})
    if body.action == "refund":
        notify_customer(db, r, "refunded", f"تم رد المبلغ للطلب {r.ref}", f"{body.amount:g} جنيه")
    else:
        notify_staff(db, r, "returns", "refund_requested", f"طلب مرتجع {r.ref}", f"{body.amount:g} جنيه", skip_id=u.id)
    db.commit()
    db.refresh(r)
    return admin_request_out(r)


@router.delete("/requests/{ref}", status_code=204)
def delete_request(ref: str, u: StaffUser = Depends(require_perm("delete")), db: Session = Depends(get_db)):
    """Soft delete: hidden from everyone, kept in the database and the audit trail."""
    r = _get(db, ref)
    r.deleted_at = now_utc()
    log_event(db, r, "staff", u.id, "deleted")
    db.commit()
