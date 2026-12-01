"""Customer management for staff with the 'customers' permission, plus real dashboard statistics."""
from datetime import datetime, timedelta
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, case, func, or_, select
from sqlalchemy.orm import Session

from .. import schemas
from ..db import get_db
from ..deps import current_staff, require_perm
from ..helpers import admin_request_out
from ..models import Customer, RequestEvent, ServiceRequest as R, StaffUser

router = APIRouter(prefix="/api/admin", tags=["admin customers and stats"])

_valid = and_(R.deleted_at.is_(None), R.status.notin_(("cancelled", "declined")))
_done = and_(R.deleted_at.is_(None), R.status == "done")
_orders = func.coalesce(func.sum(case((_valid, 1), else_=0)), 0)
_done_n = func.coalesce(func.sum(case((_done, 1), else_=0)), 0)
_spent = func.coalesce(func.sum(case((_done, func.coalesce(R.price, 0) - case(
    (R.refund_state == "refunded", func.coalesce(R.refund_amount, 0)), else_=0)), else_=0)), 0)
_last = func.max(case((_valid, R.created_at), else_=None))


def _row(c: Customer, orders, done, spent, last) -> dict:
    return dict(id=c.id, name=c.name, phone=c.phone, active=c.active, address=c.address, landmark=c.landmark,
                created_at=c.created_at, last_order_at=last, orders=int(orders), done=int(done),
                total_spent=float(spent))


def _base():
    return (select(Customer, _orders.label("orders"), _done_n.label("done"), _spent.label("spent"),
                   _last.label("last")).outerjoin(R, R.customer_id == Customer.id).group_by(Customer.id))


@router.get("/customers", response_model=List[schemas.CustomerRow])
def list_customers(
    q: Optional[str] = Query(default=None, max_length=80),
    sort: str = Query(default="recent", pattern="^(recent|orders|spend)$"),
    limit: int = Query(default=500, ge=1, le=2000),
    offset: int = Query(default=0, ge=0),
    _: StaffUser = Depends(require_perm("customers")),
    db: Session = Depends(get_db),
):
    stmt = _base()
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(Customer.name.like(like), Customer.phone.like(like)))
    order = {"recent": Customer.id.desc(), "orders": _orders.desc(), "spend": _spent.desc()}[sort]
    rows = db.execute(stmt.order_by(order, Customer.id.desc()).limit(limit).offset(offset)).all()
    return [schemas.CustomerRow(**_row(*r)) for r in rows]


@router.get("/customers/{customer_id}", response_model=schemas.CustomerDetail)
def customer_detail(customer_id: int, _: StaffUser = Depends(require_perm("customers")),
                    db: Session = Depends(get_db)):
    r = db.execute(_base().where(Customer.id == customer_id)).first()
    if not r:
        raise HTTPException(404, "Customer not found")
    c = r[0]
    reqs = db.scalars(select(R).where(R.customer_id == c.id, R.deleted_at.is_(None)).order_by(R.id.desc())).unique()
    return schemas.CustomerDetail(**_row(*r), lat=None if c.lat is None else float(c.lat),
                                  lng=None if c.lng is None else float(c.lng),
                                  orders_list=[admin_request_out(x) for x in reqs])


# ------------------------------------------------------------ dashboard stats
def _now(db: Session) -> datetime:
    v = db.scalar(select(func.now()))
    return datetime.fromisoformat(v) if isinstance(v, str) else v  # sqlite returns text


@router.get("/stats/overview")
def overview(range_: str = Query(default="day", alias="range", pattern="^(day|week|month)$"),
             _: StaffUser = Depends(current_staff), db: Session = Depends(get_db)):
    """Real figures for the stats screen. Time uses the database clock (same as created_at)."""
    now = _now(db)
    if range_ == "day":
        step, n = timedelta(hours=3), 8
    elif range_ == "week":
        step, n = timedelta(days=1), 7
    else:
        step, n = timedelta(days=7), 4
    start = now - step * n
    reqs = list(db.scalars(select(R).where(R.deleted_at.is_(None), R.created_at >= start)).unique())
    bars = [{"start": (start + step * i).isoformat(), "count": 0} for i in range(n)]
    for r in reqs:
        i = min(n - 1, max(0, int((r.created_at - start) / step)))
        bars[i]["count"] += 1
    by_status = {}
    for r in reqs:
        by_status[r.status] = by_status.get(r.status, 0) + 1
    done = [r for r in reqs if r.status == "done"]
    revenue = sum(float(r.price or 0) - (float(r.refund_amount or 0) if r.refund_state == "refunded" else 0) for r in done)
    # response time: request created -> first staff action
    first = {rid: t for rid, t in db.execute(
        select(RequestEvent.request_id, func.min(RequestEvent.created_at))
        .where(RequestEvent.actor_type == "staff", RequestEvent.request_id.in_([r.id for r in reqs] or [0]))
        .group_by(RequestEvent.request_id))}
    mins = [max(0.0, (first[r.id] - r.created_at).total_seconds() / 60) for r in reqs if r.id in first]
    by_service = {}
    for r in reqs:
        if r.status not in ("cancelled", "declined"):
            k = (r.service.name_ar, r.service.name_en)
            by_service[k] = by_service.get(k, 0) + 1
    return {
        "range": range_, "bars": bars, "total": len(reqs),
        "new": by_status.get("new", 0) + by_status.get("quoted", 0),
        "in_progress": by_status.get("confirmed", 0) + by_status.get("on_way", 0),
        "done": len(done),
        "cancelled": by_status.get("cancelled", 0) + by_status.get("declined", 0),
        "refunds": sum(1 for r in reqs if r.refund_state != "none"),
        "revenue": revenue,
        "avg_response_minutes": round(sum(mins) / len(mins), 1) if mins else None,
        "cancel_rate_pct": round(100 * (by_status.get("cancelled", 0) + by_status.get("declined", 0)) / len(reqs)) if reqs else 0,
        "by_service": [{"name_ar": a, "name_en": e, "count": c}
                       for (a, e), c in sorted(by_service.items(), key=lambda kv: -kv[1])[:8]],
    }
