from datetime import datetime
from typing import List, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator

from .models import PERMISSIONS
from .security import normalize_phone

Perm = Literal["change_status", "cancel", "returns", "delete", "customers", "services", "orders", "users"]


class _Phone(BaseModel):
    @staticmethod
    def _norm(v: str) -> str:
        try:
            return normalize_phone(v)
        except ValueError:
            raise ValueError("رقم الموبايل غير صحيح / invalid mobile number")


# ---- auth ----
class RegisterIn(BaseModel):
    name: str = Field(min_length=2, max_length=160)
    phone: str
    # Customer passwords: anything goes, 4 characters is enough (digits only is fine).
    password: str = Field(min_length=4, max_length=128)

    @field_validator("phone")
    @classmethod
    def _p(cls, v):
        return _Phone._norm(v)


class LoginIn(BaseModel):
    phone: str
    password: str = Field(min_length=1, max_length=128)

    @field_validator("phone")
    @classmethod
    def _p(cls, v):
        return _Phone._norm(v)


class CustomerOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    phone: str
    must_change_password: bool = False
    address: Optional[str] = None
    landmark: Optional[str] = None
    lat: Optional[float] = None
    lng: Optional[float] = None


class CustomerRow(BaseModel):
    id: int
    name: str
    phone: str
    active: bool
    address: Optional[str]
    landmark: Optional[str]
    created_at: datetime
    last_order_at: Optional[datetime]
    orders: int  # real orders: not cancelled, not declined, not deleted
    done: int
    total_spent: float  # completed orders, minus money returned


class CustomerDetail(CustomerRow):
    lat: Optional[float]
    lng: Optional[float]
    orders_list: List["AdminRequestOut"] = []


class TokenOut(BaseModel):
    token: str
    customer: CustomerOut


class StaffLoginIn(BaseModel):
    username: str = Field(min_length=1, max_length=60)
    password: str = Field(min_length=1, max_length=128)


class StaffChallengeOut(BaseModel):
    challenge_id: str
    otp_mode: str
    expires_in_seconds: int
    dev_hint: Optional[str] = None
    # False while ADMIN_OTP_REQUIRED is off: the password alone signed the admin in and
    # [token] carries the session, so the app has no code to ask for.
    otp_required: bool = True
    token: Optional[str] = None
    staff: Optional["StaffOut"] = None


class OtpVerifyIn(BaseModel):
    challenge_id: str
    code: str = Field(min_length=4, max_length=12)


class StaffOut(BaseModel):
    id: int
    username: str
    name: str
    is_super: bool
    female: bool
    active: bool
    permissions: List[str]
    must_change_password: bool = False


class StaffTokenOut(BaseModel):
    token: str
    staff: StaffOut


# ---- catalog ----
class CategoryOut(BaseModel):
    id: str
    name_ar: str
    name_en: str
    desc_ar: str
    desc_en: str
    icon: str
    image: str
    has_children: bool = False  # true when it opens a list of sub-categories first


class ServiceOut(BaseModel):
    id: str
    category_id: str
    name_ar: str
    name_en: str
    desc_ar: str
    desc_en: str
    image: str


# ---- requests ----
class RequestIn(BaseModel):
    service_id: str = Field(min_length=1, max_length=40)
    patient_name: str = Field(min_length=2, max_length=160)
    phone: str
    address: str = Field(min_length=3, max_length=1000)
    landmark: str = Field(default="", max_length=255)
    floor: str = Field(default="", max_length=20)
    apartment: str = Field(default="", max_length=20)
    symptoms: str = Field(default="", max_length=2000)
    notes: str = Field(default="", max_length=2000)
    preferred_time: str = Field(default="", max_length=120)
    patient_gender: Optional[Literal["male", "female"]] = None  # required for shared care-home rooms
    caregiver_gender: Optional[Literal["male", "female"]] = None  # required for care-team services
    lat: Optional[float] = Field(default=None, ge=-90, le=90)
    lng: Optional[float] = Field(default=None, ge=-180, le=180)
    # Saved addresses: address_id = "use this saved address" (its data is copied into the order);
    # save_address = "also keep the typed address" (always done when the customer has none yet).
    address_id: Optional[int] = None
    save_address: bool = False
    make_default: bool = False
    address_label: str = Field(default="", max_length=40)

    @field_validator("phone")
    @classmethod
    def _p(cls, v):
        return _Phone._norm(v)


class QuoteOut(BaseModel):
    id: int
    price: float
    visit_time: str
    note: str
    state: str
    created_at: datetime


class FileOut(BaseModel):
    id: int
    name: str
    mime: str
    size: int


class RequestOut(BaseModel):
    id: str  # the public reference, e.g. A-1042
    service_id: str
    service_name_ar: str
    service_name_en: str
    category_id: str
    patient_name: str
    phone: str
    address: str
    landmark: str
    floor: str = ""
    apartment: str = ""
    symptoms: str
    notes: str
    preferred_time: str
    patient_gender: Optional[str] = None
    caregiver_gender: Optional[str] = None
    status: str
    price: Optional[float]
    visit_time: Optional[str]
    paid_online: bool
    cancel_reason: Optional[str]
    cancelled_by: Optional[str] = None  # "staff" or "customer"
    refund_state: str
    refund_amount: Optional[float]
    refund_reason: Optional[str]
    created_at: datetime
    updated_at: datetime
    quotes: List[QuoteOut] = []
    files: List[FileOut] = []
    lat: Optional[float] = None
    lng: Optional[float] = None


class AdminRequestOut(RequestOut):
    customer_id: int
    service_default_price: Optional[float] = None
    map_address: Optional[str] = None
    map_address_source: Optional[str] = None
    customer_name: str
    lat: Optional[float]
    lng: Optional[float]
    deleted: bool


class QuoteRespondIn(BaseModel):
    accept: bool


class QuoteIn(BaseModel):
    price: float = Field(gt=0, le=1_000_000)
    visit_time: str = Field(min_length=1, max_length=120)
    note: str = Field(default="", max_length=255)


class VisitTimeIn(BaseModel):
    visit_time: str = Field(min_length=1, max_length=120)


class StatusIn(BaseModel):
    status: Literal["confirmed", "on_way", "done"]
    # Optional, used by staff when confirming directly (phone agreement) or recording online payment.
    price: Optional[float] = Field(default=None, gt=0, le=1_000_000)
    visit_time: Optional[str] = Field(default=None, max_length=120)
    paid_online: Optional[bool] = None


class CancelIn(BaseModel):
    reason: str = Field(min_length=2, max_length=255)


class CustomerCancelIn(BaseModel):
    """The customer may cancel while the request is still waiting for approval; the reason is optional."""
    reason: str = Field(default="", max_length=255)


class RefundIn(BaseModel):
    action: Literal["request", "refund"]
    amount: float = Field(gt=0, le=1_000_000)
    reason: str = Field(min_length=2, max_length=255)


# ---- staff management (super admin) ----
class StaffCreateIn(BaseModel):
    username: str = Field(min_length=3, max_length=60, pattern=r"^[A-Za-z0-9._-]+$")
    name: str = Field(min_length=2, max_length=160)
    password: str = Field(min_length=8, max_length=128)
    female: bool = False
    permissions: List[Perm] = []


class StaffUpdateIn(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=160)
    female: Optional[bool] = None
    active: Optional[bool] = None
    permissions: Optional[List[Perm]] = None
    password: Optional[str] = Field(default=None, min_length=8, max_length=128)


class StaffCreatedOut(StaffOut):
    otp_provisioning_uri: Optional[str] = None


class PasswordChangeIn(BaseModel):
    current_password: str
    new_password: str = Field(min_length=8, max_length=128)


assert set(PERMISSIONS) == set(Perm.__args__)


CustomerDetail.model_rebuild()


class NotificationOut(BaseModel):
    id: int
    kind: str
    request_ref: Optional[str] = None
    title: str
    body: str = ""
    created_at: datetime
    read: bool


class NotificationsOut(BaseModel):
    unread: int
    items: List[NotificationOut]


class AddressIn(BaseModel):
    label: str = Field(default="", max_length=40)
    address: str = Field(min_length=3, max_length=1000)
    landmark: str = Field(default="", max_length=255)
    floor: str = Field(default="", max_length=20)
    apartment: str = Field(default="", max_length=20)
    lat: Optional[float] = Field(default=None, ge=-90, le=90)
    lng: Optional[float] = Field(default=None, ge=-180, le=180)
    is_default: bool = False


class AddressOut(BaseModel):
    id: int
    label: str
    address: str
    landmark: str
    floor: str
    apartment: str
    lat: Optional[float] = None
    lng: Optional[float] = None
    is_default: bool


# ---- forgotten passwords (no SMS / WhatsApp / email: the request shows on the dashboard) ----
class ForgotPasswordIn(BaseModel):
    phone: str

    @field_validator("phone")
    @classmethod
    def _p(cls, v):
        return _Phone._norm(v)


class CustomerPasswordIn(BaseModel):
    current_password: Optional[str] = None  # not asked for when the password was set by an admin
    new_password: str = Field(min_length=4, max_length=128)  # 4 is enough, no complexity rule


class TempPasswordOut(BaseModel):
    user_type: str
    user_id: int
    name: str
    phone: str = ""
    username: str = ""
    temp_password: str  # shown once, on the admin's screen only


class PasswordRequestOut(BaseModel):
    id: int
    user_type: str
    user_id: int
    name: str
    phone: str = ""
    username: str = ""
    created_at: datetime


# ---- push notifications (Android) ----
class PushTokenIn(BaseModel):
    token: str = Field(min_length=10, max_length=255)
    platform: str = "android"
