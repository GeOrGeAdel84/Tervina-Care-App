import hmac
import re
import secrets
import time
from datetime import datetime, timedelta, timezone
from typing import Optional

import jwt
import pyotp
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

from .config import get_settings

_ph = PasswordHasher()
_AR_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "01234567890123456789")


def hash_secret(value: str) -> str:
    return _ph.hash(value)


def verify_secret(value: str, hashed: Optional[str]) -> bool:
    if not hashed:
        return False
    try:
        return _ph.verify(hashed, value)
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False


def normalize_phone(raw: str) -> str:
    """Egyptian mobile to the local 11 digit form (01xxxxxxxxx). Raises ValueError if invalid."""
    s = (raw or "").translate(_AR_DIGITS)
    s = re.sub(r"[^\d+]", "", s)
    if s.startswith("+20"):
        s = "0" + s[3:]
    elif s.startswith("0020"):
        s = "0" + s[4:]
    elif s.startswith("20") and len(s) == 12:
        s = "0" + s[2:]
    if not re.fullmatch(r"01[0125]\d{8}", s):
        raise ValueError("Invalid Egyptian mobile number")
    return s


def now_utc() -> datetime:
    """Naive UTC datetime (what the DATETIME columns store)."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


def create_token(subject_id: int, kind: str, hours: int, pwd_ver: int = 0, tmp: bool = False) -> str:
    """pv = the password version this token was issued for; tmp = 1 when the sign-in used a temporary
    password, so only that session may replace it."""
    s = get_settings()
    now = datetime.now(timezone.utc)
    payload = {"sub": str(subject_id), "typ": kind, "pv": int(pwd_ver or 0), "tmp": 1 if tmp else 0,
               "iat": now, "exp": now + timedelta(hours=hours)}
    return jwt.encode(payload, s.jwt_secret, algorithm="HS256")


def decode_claims(token: str, kind: str) -> Optional[dict]:
    """The token's claims, or None when it is not a valid token of this kind."""
    s = get_settings()
    try:
        data = jwt.decode(token, s.jwt_secret, algorithms=["HS256"])
    except jwt.PyJWTError:
        return None
    if data.get("typ") != kind:
        return None
    try:
        int(data["sub"])
    except (KeyError, ValueError, TypeError):
        return None
    return data


def decode_token(token: str, kind: str) -> Optional[int]:
    data = decode_claims(token, kind)
    return int(data["sub"]) if data else None


def new_challenge_id() -> str:
    return secrets.token_urlsafe(32)


def new_totp_secret() -> str:
    return pyotp.random_base32()


def totp_uri(secret: str, username: str) -> str:
    return pyotp.TOTP(secret).provisioning_uri(name=username, issuer_name="Tervina Care")


def totp_match_step(secret: str, code: str, valid_window: int = 1) -> Optional[int]:
    """The 30 second step a TOTP code belongs to, or None when the code does not match.

    Returning the step lets the caller refuse a code that was already used: a TOTP code stays valid for
    its whole window (and here for one step either side), so without this a code seen on a shoulder or in
    a screenshot can simply be replayed.
    """
    code = (code or "").strip()
    if not secret or not code:
        return None
    t = pyotp.TOTP(secret)
    current = int(time.time() // 30)
    for offset in range(-valid_window, valid_window + 1):
        step = current + offset
        if hmac.compare_digest(t.at(step * 30), code):
            return step
    return None
