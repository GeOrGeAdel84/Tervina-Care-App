"""Database models. Keep in step with sql/schema.sql (the MySQL source of truth)."""
from datetime import datetime
from typing import List, Optional

from sqlalchemy import (JSON, Boolean, DateTime, Enum, ForeignKey, Integer, Numeric,
                        String, Text, func)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base

PERMISSIONS = ("change_status", "cancel", "returns", "delete", "customers", "services", "orders", "users")
REQUEST_STATUSES = ("new", "quoted", "confirmed", "on_way", "done", "declined", "cancelled")
REFUND_STATES = ("none", "requested", "refunded")


class Customer(Base):
    __tablename__ = "customers"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    phone: Mapped[str] = mapped_column(String(20), unique=True, index=True)
    name: Mapped[str] = mapped_column(String(160), default="")
    password_hash: Mapped[str] = mapped_column(String(255))
    # Bumped on every password change or reset; a token carries the version it was issued for, so every
    # older token for this account stops working the moment the password changes (review H1).
    pwd_ver: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    # True after an admin issued a temporary password: the user must pick a new one first.
    must_change_password: Mapped[bool] = mapped_column(Boolean, default=False)
    failed_logins: Mapped[int] = mapped_column(Integer, default=0)
    locked_until: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    last_login_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    # Saved from the latest order, used to prefill the next one and shown to staff.
    address: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    landmark: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    lat: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)


class StaffUser(Base):
    __tablename__ = "staff_users"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    username: Mapped[str] = mapped_column(String(60), unique=True, index=True)
    name: Mapped[str] = mapped_column(String(160), default="")
    password_hash: Mapped[str] = mapped_column(String(255))
    # See Customer.pwd_ver: tokens issued before a password change or reset stop working.
    pwd_ver: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    is_super: Mapped[bool] = mapped_column(Boolean, default=False)
    female: Mapped[bool] = mapped_column(Boolean, default=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    # True after an admin issued a temporary password: the user must pick a new one first.
    must_change_password: Mapped[bool] = mapped_column(Boolean, default=False)
    otp_secret: Mapped[Optional[str]] = mapped_column(String(64), nullable=True)
    # The TOTP 30 second step of the last accepted code, so one code cannot sign in twice.
    otp_last_step: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    failed_logins: Mapped[int] = mapped_column(Integer, default=0)
    locked_until: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    last_login_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    permissions: Mapped[List["StaffPermission"]] = relationship(
        back_populates="staff", cascade="all, delete-orphan", lazy="selectin"
    )

    @property
    def perm_names(self) -> List[str]:
        return sorted(p.permission for p in self.permissions)

    def can(self, perm: str) -> bool:
        return self.is_super or perm in {p.permission for p in self.permissions}


class StaffPermission(Base):
    __tablename__ = "staff_permissions"
    staff_id: Mapped[int] = mapped_column(ForeignKey("staff_users.id", ondelete="CASCADE"), primary_key=True)
    permission: Mapped[str] = mapped_column(String(40), primary_key=True)
    staff: Mapped[StaffUser] = relationship(back_populates="permissions")


class OtpChallenge(Base):
    __tablename__ = "otp_challenges"
    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    staff_id: Mapped[int] = mapped_column(ForeignKey("staff_users.id", ondelete="CASCADE"), index=True)
    code_hash: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    used: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())


class Category(Base):
    __tablename__ = "categories"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    code: Mapped[str] = mapped_column(String(40), unique=True)
    name_ar: Mapped[str] = mapped_column(String(160))
    name_en: Mapped[str] = mapped_column(String(160))
    desc_ar: Mapped[str] = mapped_column(Text, default="")
    desc_en: Mapped[str] = mapped_column(Text, default="")
    icon: Mapped[str] = mapped_column(String(60), default="medical_services")
    image: Mapped[str] = mapped_column(String(255), default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    parent_code: Mapped[Optional[str]] = mapped_column(String(40), nullable=True)  # set on a sub-category (e.g. visit_specialist under visit)
    services: Mapped[List["Service"]] = relationship(back_populates="category", order_by="Service.sort_order")


class Service(Base):
    __tablename__ = "services"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    code: Mapped[str] = mapped_column(String(40), unique=True)
    category_id: Mapped[int] = mapped_column(ForeignKey("categories.id"), index=True)
    name_ar: Mapped[str] = mapped_column(String(200))
    name_en: Mapped[str] = mapped_column(String(200))
    desc_ar: Mapped[str] = mapped_column(Text, default="")
    desc_en: Mapped[str] = mapped_column(Text, default="")
    image: Mapped[str] = mapped_column(String(255), default="")
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    default_price: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)  # prefilled on orders, staff can override per order
    category: Mapped[Category] = relationship(back_populates="services")


class ServiceRequest(Base):
    __tablename__ = "requests"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    ref: Mapped[Optional[str]] = mapped_column(String(20), unique=True, nullable=True)
    customer_id: Mapped[int] = mapped_column(ForeignKey("customers.id"), index=True)
    service_id: Mapped[int] = mapped_column(ForeignKey("services.id"), index=True)
    patient_name: Mapped[str] = mapped_column(String(160))
    phone: Mapped[str] = mapped_column(String(20))
    address: Mapped[str] = mapped_column(Text)
    landmark: Mapped[str] = mapped_column(String(255), default="")
    floor: Mapped[str] = mapped_column(String(20), default="")
    apartment: Mapped[str] = mapped_column(String(20), default="")
    lat: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)
    symptoms: Mapped[str] = mapped_column(Text, default="")
    notes: Mapped[str] = mapped_column(Text, default="")
    preferred_time: Mapped[str] = mapped_column(String(120), default="")
    patient_gender: Mapped[Optional[str]] = mapped_column(String(10), nullable=True)  # male | female, for shared care-home rooms
    caregiver_gender: Mapped[Optional[str]] = mapped_column(String(10), nullable=True)  # male | female, only for care-team services
    map_address: Mapped[Optional[str]] = mapped_column(Text, nullable=True)  # reverse-geocoded from lat/lng, stored once
    map_address_source: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)  # osm | google
    status: Mapped[str] = mapped_column(
        Enum(*REQUEST_STATUSES, name="request_status", native_enum=False, length=20), default="new", index=True
    )
    price: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    visit_time: Mapped[Optional[str]] = mapped_column(String(120), nullable=True)
    paid_online: Mapped[bool] = mapped_column(Boolean, default=False)
    cancel_reason: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    # Who cancelled: "staff" or "customer". NULL on requests nobody cancelled.
    cancelled_by: Mapped[Optional[str]] = mapped_column(String(16), nullable=True)
    refund_state: Mapped[str] = mapped_column(
        Enum(*REFUND_STATES, name="refund_state", native_enum=False, length=20), default="none"
    )
    refund_amount: Mapped[Optional[float]] = mapped_column(Numeric(10, 2), nullable=True)
    refund_reason: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    deleted_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), onupdate=func.now())

    service: Mapped[Service] = relationship(lazy="joined")
    customer: Mapped[Customer] = relationship(lazy="joined")
    quotes: Mapped[List["Quote"]] = relationship(back_populates="request", order_by="Quote.id", lazy="selectin")
    files: Mapped[List["RequestFile"]] = relationship(order_by="RequestFile.id", lazy="selectin", cascade="all, delete-orphan")


class RequestFile(Base):
    """A prescription / photo / PDF the customer attached. The bytes live on disk (UPLOAD_DIR), not in MySQL."""
    __tablename__ = "request_files"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"), index=True)
    original_name: Mapped[str] = mapped_column(String(160))
    stored_name: Mapped[str] = mapped_column(String(80), unique=True)
    mime: Mapped[str] = mapped_column(String(60))
    size: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())


class Quote(Base):
    """Every price offer made for a request. The latest one is the live offer."""
    __tablename__ = "quotes"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"), index=True)
    price: Mapped[float] = mapped_column(Numeric(10, 2))
    visit_time: Mapped[str] = mapped_column(String(120), default="")
    note: Mapped[str] = mapped_column(String(255), default="")
    state: Mapped[str] = mapped_column(
        Enum("offered", "accepted", "declined", "superseded", name="quote_state", native_enum=False, length=20),
        default="offered",
    )
    created_by: Mapped[Optional[int]] = mapped_column(ForeignKey("staff_users.id", ondelete="SET NULL"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    request: Mapped[ServiceRequest] = relationship(back_populates="quotes")


class RequestEvent(Base):
    """Audit trail: who did what to a request."""
    __tablename__ = "request_events"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    request_id: Mapped[int] = mapped_column(ForeignKey("requests.id", ondelete="CASCADE"), index=True)
    actor_type: Mapped[str] = mapped_column(String(20))  # customer | staff | system
    actor_id: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    action: Mapped[str] = mapped_column(String(40))
    details: Mapped[Optional[dict]] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())


class Notification(Base):
    """In-app notification for one customer or one staff user. Opening the related order uses request_ref."""
    __tablename__ = "notifications"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_type: Mapped[str] = mapped_column(String(10))  # customer | staff
    user_id: Mapped[int] = mapped_column(Integer)
    kind: Mapped[str] = mapped_column(String(40))
    request_ref: Mapped[Optional[str]] = mapped_column(String(20), nullable=True)
    title: Mapped[str] = mapped_column(String(160))
    body: Mapped[str] = mapped_column(String(255), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    read_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)


class CustomerAddress(Base):
    """A saved address of a customer. Orders copy the data, so editing an address never changes old orders."""
    __tablename__ = "customer_addresses"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    customer_id: Mapped[int] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    label: Mapped[str] = mapped_column(String(40), default="")
    address: Mapped[str] = mapped_column(Text)
    landmark: Mapped[str] = mapped_column(String(255), default="")
    floor: Mapped[str] = mapped_column(String(20), default="")
    apartment: Mapped[str] = mapped_column(String(20), default="")
    lat: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Numeric(10, 7), nullable=True)
    is_default: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())


class PasswordReset(Base):
    """A forgotten-password request. No message is sent anywhere: it shows on the dashboard,
    an admin issues a temporary password, and the user must change it on the next sign-in."""
    __tablename__ = "password_resets"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_type: Mapped[str] = mapped_column(String(10))  # customer | staff
    user_id: Mapped[int] = mapped_column(Integer, index=True)
    phone: Mapped[str] = mapped_column(String(20), default="")
    status: Mapped[str] = mapped_column(String(10), default="open")  # open | done
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    handled_by: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    handled_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)


class DeviceToken(Base):
    """One row per phone that agreed to receive push notifications."""
    __tablename__ = "device_tokens"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_type: Mapped[str] = mapped_column(String(10))  # customer | staff
    user_id: Mapped[int] = mapped_column(Integer, index=True)
    token: Mapped[str] = mapped_column(String(255), unique=True)
    platform: Mapped[str] = mapped_column(String(20), default="android")
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    last_seen: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
