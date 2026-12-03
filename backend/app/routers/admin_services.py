"""Staff: manage each service's default price (prefilled on orders, overridable per order)."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import cache
from ..db import get_db
from ..deps import require_perm
from ..helpers import log_event  # noqa: F401  (kept for symmetry with other admin routers)
from ..models import Category, Service, StaffUser

router = APIRouter(prefix="/api/admin/services", tags=["admin-services"])


class ServicePriceOut(BaseModel):
    id: str
    category_id: str
    category_name_ar: str
    category_name_en: str
    name_ar: str
    name_en: str
    default_price: Optional[float]
    active: bool


class ServicePriceIn(BaseModel):
    default_price: Optional[float] = Field(default=None, gt=0, le=1_000_000)  # null clears it


def _out(s: Service) -> ServicePriceOut:
    return ServicePriceOut(id=s.code, category_id=s.category.code, category_name_ar=s.category.name_ar,
                           category_name_en=s.category.name_en, name_ar=s.name_ar, name_en=s.name_en,
                           default_price=None if s.default_price is None else float(s.default_price), active=s.active)


@router.get("", response_model=List[ServicePriceOut])
def list_services(u: StaffUser = Depends(require_perm("services")), db: Session = Depends(get_db)):
    rows = db.scalars(select(Service).join(Category, Category.id == Service.category_id)
                      .order_by(Category.sort_order, Service.sort_order, Service.id))
    return [_out(s) for s in rows.unique()]


@router.patch("/{code}", response_model=ServicePriceOut)
def set_price(code: str, body: ServicePriceIn, u: StaffUser = Depends(require_perm("services")),
              db: Session = Depends(get_db)):
    s = db.scalar(select(Service).where(Service.code == code))
    if not s:
        raise HTTPException(404, "Service not found")
    s.default_price = body.default_price
    db.commit()
    db.refresh(s)
    cache.clear()
    return _out(s)
