"""Customer side: sign up / sign in with phone + password (no OTP), place and follow requests."""
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_customer
from ..helpers import (check_locked, log_event, notify_staff, register_failure, register_success, request_out)
from ..models import Customer, Service, ServiceRequest
from ..security import create_token, hash_secret, verify_secret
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
    token = create_token(c.id, "customer", get_settings().customer_token_hours)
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
    r = ServiceRequest(
        customer_id=c.id, service_id=svc.id, patient_name=body.patient_name.strip(), phone=body.phone,
        address=body.address.strip(), landmark=body.landmark.strip(), floor=body.floor.strip(),
        apartment=body.apartment.strip(), symptoms=body.symptoms.strip(),
        notes=body.notes.strip(), preferred_time=body.preferred_time.strip(), lat=body.lat, lng=body.lng,
        status="new",
    )
    db.add(r)
    db.flush()
    r.ref = f"A-{1000 + r.id}"
    # Remember the details from this order on the customer profile (prefill + admin view).
    c.address = body.address.strip()
    c.landmark = body.landmark.strip() or None
    if body.lat is not None and body.lng is not None:
        c.lat, c.lng = body.lat, body.lng
    if not c.name.strip():
        c.name = body.patient_name.strip()
    log_event(db, r, "customer", c.id, "created")
    notify_staff(db, r, "orders", "new_order", f"طلب جديد {r.ref}", f"{svc.name_ar} - {body.patient_name.strip()}")
    db.commit()
    db.refresh(r)
    return request_out(r)


@router.get("/requests", response_model=List[schemas.RequestOut])
def my_requests(c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    rows = db.scalars(select(ServiceRequest).where(ServiceRequest.customer_id == c.id,
                                                   ServiceRequest.deleted_at.is_(None))
                      .order_by(ServiceRequest.id.desc()))
    return [request_out(r) for r in rows.unique()]


@router.get("/requests/{ref}", response_model=schemas.RequestOut)
def my_request(ref: str, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    return request_out(_own_request(db, c, ref))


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
