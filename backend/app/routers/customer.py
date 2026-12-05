"""Customer side: sign up / sign in with phone + password (no OTP), place and follow requests."""
from datetime import timedelta
from typing import List

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_customer
from ..helpers import (check_locked, log_event, notify_staff, register_failure, register_success, request_out)
from ..models import Customer, CustomerAddress, PasswordReset, Service, ServiceRequest
from .addresses import add_address, find_address
from ..security import create_token, hash_secret, now_utc, verify_secret
from ..config import get_settings

router = APIRouter(prefix="/api", tags=["customer"])

# Verified against a throwaway hash so unknown phones cost the same time as wrong passwords.
_DUMMY = hash_secret("not-a-real-password")


@router.post("/auth/register", response_model=schemas.TokenOut, status_code=201)
def register(body: schemas.RegisterIn, db: Session = Depends(get_db)):
    if db.scalar(select(Customer).where(Customer.phone == body.phone)):
        raise HTTPException(status.HTTP_409_CONFLICT, "هذا الرقم مسجل بالفعل / Phone already registered")
    c = Customer(phone=body.phone, name=body.name.strip(), password_hash=hash_secret(body.password))
    db.add(c)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status.HTTP_409_CONFLICT, "هذا الرقم مسجل بالفعل / Phone already registered")
    token = create_token(c.id, "customer", get_settings().customer_token_hours)
    return schemas.TokenOut(token=token, customer=schemas.CustomerOut.model_validate(c))


@router.post("/auth/login", response_model=schemas.TokenOut)
def login(body: schemas.LoginIn, db: Session = Depends(get_db)):
    c = db.scalar(select(Customer).where(Customer.phone == body.phone))
    if c is None:
        verify_secret(body.password, _DUMMY)
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "رقم الموبايل أو كلمة المرور غير صحيحة / Wrong phone or password")
    check_locked(c)
    if not verify_secret(body.password, c.password_hash):
        register_failure(db, c)
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "رقم الموبايل أو كلمة المرور غير صحيحة / Wrong phone or password")
    if not c.active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "الحساب موقوف / Account disabled")
    register_success(db, c)
    token = create_token(c.id, "customer", get_settings().customer_token_hours, pwd_ver=c.pwd_ver,
                         tmp=c.must_change_password)
    return schemas.TokenOut(token=token, customer=schemas.CustomerOut.model_validate(c))


@router.post("/auth/forgot-password", status_code=202)
def forgot_password(body: schemas.ForgotPasswordIn, db: Session = Depends(get_db)):
    """A customer asks for help with a forgotten password.

    Nothing is sent by SMS, WhatsApp or email: the request shows on the admin dashboard, an admin
    issues a temporary password, and the customer is told by phone. The answer is the same whether
    the number exists or not, so this cannot be used to find out who is registered.
    """
    c = db.scalar(select(Customer).where(Customer.phone == body.phone))
    if c is not None and c.active:
        since = now_utc() - timedelta(hours=1)
        already = db.scalar(select(PasswordReset).where(PasswordReset.user_type == "customer",
                           PasswordReset.user_id == c.id, PasswordReset.status == "open",
                           PasswordReset.created_at >= since))
        if already is None:
            db.add(PasswordReset(user_type="customer", user_id=c.id, phone=c.phone))
            db.commit()
    return {"ok": True}


@router.post("/auth/password", response_model=schemas.TokenOut)
def change_password(body: schemas.CustomerPasswordIn, request: Request,
                    c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    """Set a new password. A temporary password from an admin needs no current password, but only the
    session created by signing in with that temporary password may replace it: a token that was stolen
    before the reset cannot take the account over. Every older token dies here, and the caller gets a new
    one back."""
    claims = getattr(request.state, "token_claims", {}) or {}
    if c.must_change_password:
        if not int(claims.get("tmp", 0)):
            raise HTTPException(status.HTTP_403_FORBIDDEN,
                                "سجّل الدخول بكلمة المرور المؤقتة الأول / Sign in with the temporary password first")
    elif not verify_secret(body.current_password or "", c.password_hash):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Current password is wrong")
    c.password_hash = hash_secret(body.new_password)
    c.must_change_password = False
    c.pwd_ver = int(c.pwd_ver or 0) + 1
    c.failed_logins = 0
    c.locked_until = None
    db.commit()
    token = create_token(c.id, "customer", get_settings().customer_token_hours, pwd_ver=c.pwd_ver)
    return schemas.TokenOut(token=token, customer=schemas.CustomerOut.model_validate(c))


@router.get("/me", response_model=schemas.CustomerOut)
def me(c: Customer = Depends(current_customer)):
    return schemas.CustomerOut(id=c.id, name=c.name, phone=c.phone, address=c.address, landmark=c.landmark,
                               lat=None if c.lat is None else float(c.lat),
                               lng=None if c.lng is None else float(c.lng))


def _own_request(db: Session, c: Customer, ref: str) -> ServiceRequest:
    r = db.scalar(select(ServiceRequest).where(ServiceRequest.ref == ref, ServiceRequest.customer_id == c.id,
                                               ServiceRequest.deleted_at.is_(None)))
    if not r:
        raise HTTPException(404, "Request not found")
    return r


@router.post("/requests", response_model=schemas.RequestOut, status_code=201)
def create_request(body: schemas.RequestIn, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    svc = db.scalar(select(Service).where(Service.code == body.service_id, Service.active.is_(True)))
    if not svc:
        raise HTTPException(404, "Service not found")
    # Care-team services (a sub-category of "careteam") need a male or female caregiver.
    needs_gender = svc.category.parent_code == "careteam"
    if needs_gender and body.caregiver_gender is None:
        raise HTTPException(422, "اختار نوع مقدم الرعاية: ذكر أو أنثى")
    # Shared care-home rooms (double, triple, quad) need the patient's gender: same-gender rooms only.
    shared_room = svc.code in ("ch2", "ch3", "ch4")
    if shared_room and body.patient_gender is None:
        raise HTTPException(422, "اختار نوع المريض: ذكر أو أنثى")
    # The order always carries its own copy of the address (later edits of the saved address do not change it).
    addr = dict(address=body.address.strip(), landmark=body.landmark.strip(), floor=body.floor.strip(),
                apartment=body.apartment.strip(), lat=body.lat, lng=body.lng)
    saved = None
    if body.address_id is not None:
        saved = db.get(CustomerAddress, body.address_id)
        if not saved or saved.customer_id != c.id:
            raise HTTPException(404, "Address not found")
        addr = dict(address=saved.address, landmark=saved.landmark, floor=saved.floor, apartment=saved.apartment,
                    lat=None if saved.lat is None else float(saved.lat), lng=None if saved.lng is None else float(saved.lng))
        if body.make_default:
            for a in db.scalars(select(CustomerAddress).where(CustomerAddress.customer_id == c.id)):
                a.is_default = a.id == saved.id
    r = ServiceRequest(
        customer_id=c.id, service_id=svc.id, patient_name=body.patient_name.strip(), phone=body.phone,
        address=addr["address"], landmark=addr["landmark"], floor=addr["floor"],
        apartment=addr["apartment"], symptoms=body.symptoms.strip(),
        notes=body.notes.strip(), preferred_time=body.preferred_time.strip(), lat=addr["lat"], lng=addr["lng"],
        caregiver_gender=body.caregiver_gender if needs_gender else None,
        patient_gender=body.patient_gender if svc.category.code == "carehome" else None,
        status="new",
    )
    db.add(r)
    db.flush()
    r.ref = f"A-{1000 + r.id}"
    # Remember the details from this order on the customer profile (prefill + admin view).
    c.address = addr["address"]
    c.landmark = addr["landmark"] or None
    if addr["lat"] is not None and addr["lng"] is not None:
        c.lat, c.lng = addr["lat"], addr["lng"]
    if saved is None:
        # First address ever: saved automatically as the default. Later ones only when the customer asked.
        has_any = db.scalar(select(CustomerAddress.id).where(CustomerAddress.customer_id == c.id).limit(1)) is not None
        if body.save_address or not has_any:
            add_address(db, c, addr, label=body.address_label.strip(), make_default=body.make_default or not has_any)
    if not c.name.strip():
        c.name = body.patient_name.strip()
    log_event(db, r, "customer", c.id, "created")
    notify_staff(db, r, "orders", "new_order", f"طلب جديد {r.ref}", f"{svc.name_ar} - {body.patient_name.strip()}")
    db.commit()
    db.refresh(r)
    return request_out(r)


@router.get("/requests", response_model=List[schemas.RequestOut])
def my_requests(limit: int = Query(default=20, ge=1, le=100), offset: int = Query(default=0, ge=0),
                c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    """Newest first, one page at a time (default 20). Ask for the next page with offset."""
    rows = db.scalars(select(ServiceRequest).where(ServiceRequest.customer_id == c.id,
                                                   ServiceRequest.deleted_at.is_(None))
                      .order_by(ServiceRequest.id.desc()).limit(limit).offset(offset))
    return [request_out(r) for r in rows.unique()]


@router.get("/requests/{ref}", response_model=schemas.RequestOut)
def my_request(ref: str, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    return request_out(_own_request(db, c, ref))


@router.post("/requests/{ref}/cancel", response_model=schemas.RequestOut)
def cancel_request(ref: str, body: schemas.CustomerCancelIn, c: Customer = Depends(current_customer),
                   db: Session = Depends(get_db)):
    """The customer cancels their own request while it is still waiting for approval.

    Once the team has quoted a price the customer answers the quote instead (accept or decline),
    so a quoted or confirmed visit is not cancelled from here.
    """
    r = _own_request(db, c, ref)
    if r.status != "new":
        raise HTTPException(409, "Only a request that is still waiting for approval can be cancelled here")
    r.status = "cancelled"
    r.cancelled_by = "customer"
    r.cancel_reason = body.reason.strip() or "ألغى العميل الطلب"
    for q in r.quotes:
        if q.state == "offered":
            q.state = "superseded"
    log_event(db, r, "customer", c.id, "cancelled_by_customer", {"reason": r.cancel_reason})
    notify_staff(db, r, "orders", "cancelled_by_customer", f"العميل ألغى الطلب {r.ref}", r.cancel_reason)
    db.commit()
    db.refresh(r)
    return request_out(r)


@router.post("/requests/{ref}/quote/respond", response_model=schemas.RequestOut)
def respond_to_quote(ref: str, body: schemas.QuoteRespondIn, c: Customer = Depends(current_customer),
                     db: Session = Depends(get_db)):
    r = _own_request(db, c, ref)
    if r.status != "quoted":
        raise HTTPException(409, "There is no open quote on this request")
    live = [q for q in r.quotes if q.state == "offered"]
    if not live:
        raise HTTPException(409, "There is no open quote on this request")
    q = live[-1]
    q.state = "accepted" if body.accept else "declined"
    r.status = "confirmed" if body.accept else "declined"
    log_event(db, r, "customer", c.id, "quote_accepted" if body.accept else "quote_declined", {"quote_id": q.id})
    notify_staff(db, r, "orders", "quote_accepted" if body.accept else "quote_declined",
                 f"العميل وافق على العرض {r.ref}" if body.accept else f"العميل رفض العرض {r.ref}", r.patient_name)
    db.commit()
    db.refresh(r)
    return request_out(r)
