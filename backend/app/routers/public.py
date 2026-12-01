from typing import List

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..helpers import category_out, service_out
from ..models import Category, Service

router = APIRouter(prefix="/api", tags=["catalog"])


@router.get("/categories", response_model=List[schemas.CategoryOut])
def categories(db: Session = Depends(get_db)):
    rows = db.scalars(select(Category).where(Category.active.is_(True)).order_by(Category.sort_order, Category.id))
    return [category_out(c) for c in rows]


@router.get("/categories/{code}/services", response_model=List[schemas.ServiceOut])
def services_for(code: str, db: Session = Depends(get_db)):
    cat = db.scalar(select(Category).where(Category.code == code, Category.active.is_(True)))
    if not cat:
        raise HTTPException(404, "Category not found")
    return [service_out(s) for s in cat.services if s.active]


@router.get("/services/{code}", response_model=schemas.ServiceOut)
def service(code: str, db: Session = Depends(get_db)):
    s = db.scalar(select(Service).where(Service.code == code, Service.active.is_(True)))
    if not s:
        raise HTTPException(404, "Service not found")
    return service_out(s)
