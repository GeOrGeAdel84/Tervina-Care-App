from typing import Callable

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from .db import get_db
from .models import Customer, StaffUser
from .security import decode_token

_bearer = HTTPBearer(auto_error=False)


def _token(creds: HTTPAuthorizationCredentials | None) -> str:
    if creds is None or not creds.credentials:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Not signed in", headers={"WWW-Authenticate": "Bearer"})
    return creds.credentials


def current_customer(
    creds: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)
) -> Customer:
    uid = decode_token(_token(creds), "customer")
    user = db.get(Customer, uid) if uid else None
    if user is None or not user.active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired session")
    return user


def current_staff(
    creds: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)
) -> StaffUser:
    uid = decode_token(_token(creds), "staff")
    user = db.get(StaffUser, uid) if uid else None
    if user is None or not user.active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired session")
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
