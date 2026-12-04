from typing import List

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import cache, schemas
from ..db import get_db
from ..helpers import category_out, service_out
from ..models import Category, Service

router = APIRouter(prefix="/api", tags=["catalog"])


@router.get("/categories", response_model=List[schemas.CategoryOut])
def categories(request: Request, db: Session = Depends(get_db)):
    def build():
        parents = set(db.scalars(select(Category.parent_code).where(Category.parent_code.is_not(None), Category.active.is_(True))))
        rows = db.scalars(select(Category).where(Category.active.is_(True), Category.parent_code.is_(None))
                          .order_by(Category.sort_order, Category.id))
        return [category_out(c, c.code in parents) for c in rows]
    return cache.cached_json(request, "categories", build)


@router.get("/categories/{code}/children", response_model=List[schemas.CategoryOut])
def children_of(code: str, request: Request, db: Session = Depends(get_db)):
    def build():
        rows = db.scalars(select(Category).where(Category.parent_code == code, Category.active.is_(True))
                          .order_by(Category.sort_order, Category.id))
        return [category_out(c) for c in rows]
    return cache.cached_json(request, f"children:{code}", build)


@router.get("/categories/{code}/services", response_model=List[schemas.ServiceOut])
def services_for(code: str, request: Request, db: Session = Depends(get_db)):
    def build():
        cat = db.scalar(select(Category).where(Category.code == code, Category.active.is_(True)))
        if not cat:
            raise HTTPException(404, "Category not found")
        if cat.parent_code is None:  # a parent lists everything under its sub-categories too (older app versions)
            subs = db.scalars(select(Category).where(Category.parent_code == cat.code, Category.active.is_(True))
                              .order_by(Category.sort_order, Category.id)).all()
            return [service_out(s) for c in [cat, *subs] for s in c.services if s.active]
        return [service_out(s) for s in cat.services if s.active]
    return cache.cached_json(request, f"cat:{code}", build)


@router.get("/services/{code}", response_model=schemas.ServiceOut)
def service(code: str, request: Request, db: Session = Depends(get_db)):
    def build():
        s = db.scalar(select(Service).where(Service.code == code, Service.active.is_(True)))
        if not s:
            raise HTTPException(404, "Service not found")
        return service_out(s)
    return cache.cached_json(request, f"svc:{code}", build)
