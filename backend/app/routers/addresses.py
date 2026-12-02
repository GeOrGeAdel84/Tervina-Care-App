"""Saved addresses of a customer: list, add, edit, delete, choose the default."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_customer
from ..models import Customer, CustomerAddress

router = APIRouter(prefix="/api/addresses", tags=["addresses"])


def _out(a: CustomerAddress) -> schemas.AddressOut:
    return schemas.AddressOut(id=a.id, label=a.label, address=a.address, landmark=a.landmark, floor=a.floor,
                              apartment=a.apartment, lat=None if a.lat is None else float(a.lat),
                              lng=None if a.lng is None else float(a.lng), is_default=a.is_default)


def _mine(db: Session, c: Customer) -> List[CustomerAddress]:
    return list(db.scalars(select(CustomerAddress).where(CustomerAddress.customer_id == c.id)
                           .order_by(CustomerAddress.is_default.desc(), CustomerAddress.id)))


def _same(a: CustomerAddress, d: dict) -> bool:
    return (a.address.strip() == d["address"] and (a.floor or "") == d["floor"] and (a.apartment or "") == d["apartment"]
            and (a.landmark or "") == d["landmark"])


def add_address(db: Session, c: Customer, d: dict, label: str = "", make_default: bool = False) -> CustomerAddress:
    """Adds an address (or returns the identical one that already exists). The first address is always the default."""
    rows = _mine(db, c)
    for a in rows:
        if _same(a, d):
            if make_default:
                for x in rows:
                    x.is_default = x.id == a.id
            return a
    make_default = make_default or not rows
    if make_default:
        for x in rows:
            x.is_default = False
    a = CustomerAddress(customer_id=c.id, label=label, is_default=make_default, **d)
    db.add(a)
    db.flush()
    return a


def find_address(db: Session, c: Customer, aid: int) -> CustomerAddress:
    a = db.get(CustomerAddress, aid)
    if not a or a.customer_id != c.id:
        raise HTTPException(404, "Address not found")
    return a


@router.get("", response_model=List[schemas.AddressOut])
def list_addresses(c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    return [_out(a) for a in _mine(db, c)]


@router.post("", response_model=schemas.AddressOut, status_code=201)
def create_address(body: schemas.AddressIn, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    d = dict(address=body.address.strip(), landmark=body.landmark.strip(), floor=body.floor.strip(),
             apartment=body.apartment.strip(), lat=body.lat, lng=body.lng)
    a = add_address(db, c, d, label=body.label.strip(), make_default=body.is_default)
    db.commit()
    db.refresh(a)
    return _out(a)


@router.patch("/{aid}", response_model=schemas.AddressOut)
def edit_address(aid: int, body: schemas.AddressIn, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    a = find_address(db, c, aid)
    a.label, a.address, a.landmark = body.label.strip(), body.address.strip(), body.landmark.strip()
    a.floor, a.apartment, a.lat, a.lng = body.floor.strip(), body.apartment.strip(), body.lat, body.lng
    if body.is_default:
        for x in _mine(db, c):
            x.is_default = x.id == a.id
    db.commit()
    db.refresh(a)
    return _out(a)


@router.post("/{aid}/default", response_model=List[schemas.AddressOut])
def make_default(aid: int, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    a = find_address(db, c, aid)
    for x in _mine(db, c):
        x.is_default = x.id == a.id
    db.commit()
    return [_out(x) for x in _mine(db, c)]


@router.delete("/{aid}", status_code=204)
def delete_address(aid: int, c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    a = find_address(db, c, aid)
    was_default = a.is_default
    db.delete(a)
    db.flush()
    rest = _mine(db, c)
    if was_default and rest:
        rest[-1].is_default = True  # the most recently added one takes over
    db.commit()
