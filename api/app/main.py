"""Tervena Home Care API - phase-0 skeleton.

Core tables and the endpoints the patient app screens need.
Database: MySQL in production (set DATABASE_URL), SQLite by default so it
runs locally with zero setup:

    pip install -r requirements.txt
    uvicorn app.main:app --reload

MySQL:  DATABASE_URL=mysql+pymysql://user:pass@localhost:3306/tervena
"""
import os
from datetime import datetime

from fastapi import FastAPI, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy import (Boolean, Column, DateTime, Float, ForeignKey,
                        Integer, String, Text, create_engine)
from sqlalchemy.orm import DeclarativeBase, Session, relationship, sessionmaker

DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./tervena.db")
engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False} if DATABASE_URL.startswith("sqlite") else {})
SessionLocal = sessionmaker(bind=engine, autoflush=False)


class Base(DeclarativeBase):
    pass


class Category(Base):
    __tablename__ = "categories"
    id = Column(Integer, primary_key=True)
    slug = Column(String(50), unique=True)
    name_ar = Column(String(120))
    name_en = Column(String(120))
    desc_ar = Column(Text, default="")
    desc_en = Column(Text, default="")
    icon = Column(String(50), default="medical_services")
    sort = Column(Integer, default=0)
    services = relationship("Service", back_populates="category")


class Service(Base):
    __tablename__ = "services"
    id = Column(Integer, primary_key=True)
    category_id = Column(Integer, ForeignKey("categories.id"))
    name_ar = Column(String(160))
    name_en = Column(String(160))
    desc_ar = Column(Text, default="")
    desc_en = Column(Text, default="")
    active = Column(Boolean, default=True)
    category = relationship("Category", back_populates="services")


class Patient(Base):
    __tablename__ = "patients"
    id = Column(Integer, primary_key=True)
    phone = Column(String(20), unique=True, index=True)
    name = Column(String(160), default="")


class Request(Base):
    __tablename__ = "requests"
    id = Column(Integer, primary_key=True)
    patient_id = Column(Integer, ForeignKey("patients.id"))
    service_id = Column(Integer, ForeignKey("services.id"))
    channel = Column(String(20), default="app")  # app | whatsapp | call
    address = Column(Text, default="")
    landmark = Column(String(255), default="")
    lat = Column(Float, nullable=True)
    lng = Column(Float, nullable=True)
    symptoms = Column(Text, default="")
    notes = Column(Text, default="")
    status = Column(String(20), default="review")  # review | quoted | accepted | declined | done
    created_at = Column(DateTime, default=datetime.utcnow)
    quote = relationship("Quote", back_populates="request", uselist=False)


class Quote(Base):
    __tablename__ = "quotes"
    id = Column(Integer, primary_key=True)
    request_id = Column(Integer, ForeignKey("requests.id"))
    price = Column(Float)
    visit_time = Column(String(120))
    created_at = Column(DateTime, default=datetime.utcnow)
    request = relationship("Request", back_populates="quote")


SEED = [
    ("nursing", "تمريض منزلي خاص", "Private home nursing",
     [("زيارة تمريض", "Nursing visit"), ("تمريض إقامة ١٢ ساعة", "12-hour nursing stay"), ("تمريض إقامة ٢٤ ساعة", "24-hour nursing stay")]),
    ("elderly", "رعاية كبار السن", "Elderly care",
     [("رعاية يومية لمسن", "Daily elderly care"), ("مرافقة مسن خارج البيت", "Elderly escort")]),
    ("followup", "متابعة الحالات المرضية", "Case follow-up",
     [("متابعة أسبوعية", "Weekly follow-up")]),
    ("wounds", "العناية بالجروح والقرح", "Wound & ulcer care",
     [("تغيير على جرح", "Wound dressing"), ("عناية بقرح الفراش", "Bedsore care")]),
    ("vitals", "قياس العلامات الحيوية وتقديم الرعاية اللازمة", "Vital signs & care",
     [("قياس علامات حيوية", "Vital signs check")]),
]


def seed(db: Session):
    if db.query(Category).count():
        return
    for i, (slug, ar, en, services) in enumerate(SEED):
        cat = Category(slug=slug, name_ar=ar, name_en=en, sort=i)
        db.add(cat)
        db.flush()
        for sar, sen in services:
            db.add(Service(category_id=cat.id, name_ar=sar, name_en=sen))
    db.commit()


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


app = FastAPI(title="Tervena Home Care API", version="0.1.0")


@app.on_event("startup")
def startup():
    Base.metadata.create_all(engine)
    db = SessionLocal()
    try:
        seed(db)
    finally:
        db.close()


def cat_json(c: Category):
    return {"id": c.id, "slug": c.slug, "name_ar": c.name_ar, "name_en": c.name_en,
            "desc_ar": c.desc_ar, "desc_en": c.desc_en, "icon": c.icon}


def svc_json(s: Service):
    return {"id": s.id, "category_id": s.category_id, "name_ar": s.name_ar,
            "name_en": s.name_en, "desc_ar": s.desc_ar, "desc_en": s.desc_en}


def req_json(r: Request):
    return {"id": r.id, "status": r.status, "channel": r.channel, "address": r.address,
            "landmark": r.landmark, "symptoms": r.symptoms, "notes": r.notes,
            "created_at": r.created_at.isoformat(),
            "quote": None if not r.quote else {"price": r.quote.price, "visit_time": r.quote.visit_time}}


@app.get("/api/categories")
def categories(db: Session = Depends(get_db)):
    return [cat_json(c) for c in db.query(Category).order_by(Category.sort)]


@app.get("/api/categories/{slug}/services")
def category_services(slug: str, db: Session = Depends(get_db)):
    cat = db.query(Category).filter_by(slug=slug).first()
    if not cat:
        raise HTTPException(404, "category not found")
    return [svc_json(s) for s in cat.services if s.active]


@app.get("/api/services/{service_id}")
def service(service_id: int, db: Session = Depends(get_db)):
    s = db.get(Service, service_id)
    if not s:
        raise HTTPException(404, "service not found")
    return svc_json(s)


class LoginStart(BaseModel):
    phone: str


@app.post("/api/auth/request-code")
def request_code(body: LoginStart, db: Session = Depends(get_db)):
    # Skeleton: always "sends" 1234. Real SMS/WhatsApp sender lands with the provider.
    if not db.query(Patient).filter_by(phone=body.phone).first():
        db.add(Patient(phone=body.phone))
        db.commit()
    return {"sent": True, "dev_code": "1234"}


class LoginVerify(BaseModel):
    phone: str
    code: str


@app.post("/api/auth/verify")
def verify_code(body: LoginVerify):
    return {"ok": body.code == "1234"}


class NewRequest(BaseModel):
    phone: str
    patient_name: str
    service_id: int
    address: str = ""
    landmark: str = ""
    lat: float | None = None
    lng: float | None = None
    symptoms: str = ""
    notes: str = ""
    channel: str = "app"


@app.post("/api/requests", status_code=201)
def create_request(body: NewRequest, db: Session = Depends(get_db)):
    patient = db.query(Patient).filter_by(phone=body.phone).first()
    if not patient:
        patient = Patient(phone=body.phone, name=body.patient_name)
        db.add(patient)
        db.flush()
    if not db.get(Service, body.service_id):
        raise HTTPException(404, "service not found")
    r = Request(patient_id=patient.id, service_id=body.service_id, channel=body.channel,
                address=body.address, landmark=body.landmark, lat=body.lat, lng=body.lng,
                symptoms=body.symptoms, notes=body.notes)
    db.add(r)
    db.commit()
    return {"id": r.id, "status": r.status}


@app.get("/api/requests")
def my_requests(phone: str, db: Session = Depends(get_db)):
    patient = db.query(Patient).filter_by(phone=phone).first()
    if not patient:
        return []
    return [req_json(r) for r in db.query(Request).filter_by(patient_id=patient.id)
            .order_by(Request.created_at.desc())]


@app.get("/api/requests/{request_id}")
def request_detail(request_id: int, db: Session = Depends(get_db)):
    r = db.get(Request, request_id)
    if not r:
        raise HTTPException(404, "request not found")
    return req_json(r)


class QuoteResponse(BaseModel):
    accept: bool


@app.post("/api/requests/{request_id}/respond")
def respond(request_id: int, body: QuoteResponse, db: Session = Depends(get_db)):
    r = db.get(Request, request_id)
    if not r:
        raise HTTPException(404, "request not found")
    if r.status != "quoted":
        raise HTTPException(409, "request is not awaiting a decision")
    r.status = "accepted" if body.accept else "declined"
    db.commit()
    return {"id": r.id, "status": r.status}
