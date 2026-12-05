from typing import Callable

from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from .db import get_db
from .models import Customer, StaffUser
from .security import decode_claims

_bearer = HTTPBearer(auto_error=False)

# While a temporary password is in place only these stay open, so the user has to set a real one.
_PASSWORD_CHANGE_PATHS = {"/api/auth/password", "/api/admin/me/password", "/api/me", "/api/admin/me"}


def _force_password_change(user, request: Request) -> None:
    if getattr(user, "must_change_password", False) and request.url.path not in _PASSWORD_CHANGE_PATHS:
        raise HTTPException(status.HTTP_403_FORBIDDEN,
                            "Password change required / لازم تغيّر كلمة المرور الأول")


def _token(creds: HTTPAuthorizationCredentials | None) -> str:
    if creds is None or not creds.credentials:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Not signed in", headers={"WWW-Authenticate": "Bearer"})
    return creds.credentials


def current_customer(
    request: Request, creds: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)
) -> Customer:
    claims = decode_claims(_token(creds), "customer")
    user = db.get(Customer, int(claims["sub"])) if claims else None
    if user is None or not user.active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired session")
    # A token issued before the last password change or reset is dead, even if it was stolen.
    if int(claims.get("pv", 0)) != int(user.pwd_ver or 0):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Session expired / الجلسة انتهت. Sign in again.")
    request.state.token_claims = claims
    _force_password_change(user, request)
    return user


def current_staff(
    request: Request, creds: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)
) -> StaffUser:
    claims = decode_claims(_token(creds), "staff")
    user = db.get(StaffUser, int(claims["sub"])) if claims else None
    if user is None or not user.active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired session")
    if int(claims.get("pv", 0)) != int(user.pwd_ver or 0):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Session expired / الجلسة انتهت. Sign in again.")
    request.state.token_claims = claims
    _force_password_change(user, request)
    return user


def require_super(user: StaffUser = Depends(current_staff)) -> StaffUser:
    if not user.is_super:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Super admin only")
    return user


def require_perm(perm: str) -> Callable:
    """Permissions are always checked here on the server, never trusted from the app."""

    def dep(user: StaffUser = Depends(current_staff)) -> StaffUser:
        if not user.can(perm):
            raise HTTPException(status.HTTP_403_FORBIDDEN, f"Missing permission: {perm}")
        return user

    return dep
