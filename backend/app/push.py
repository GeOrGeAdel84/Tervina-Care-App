"""Android push notifications through Firebase Cloud Messaging (HTTP v1).

Off unless configured: put the service account JSON file on the server and point
FCM_SERVICE_ACCOUNT_FILE at it, with FCM_PROJECT_ID. Without them every send is a
silent no-op, so the app works exactly as before until the project is set up.

Nothing secret is in the repo: the key file lives on the server only. Signing uses
the cryptography library that is already a dependency, and plain urllib for HTTP,
so no new package is needed.
"""
import json
import threading
import time
import urllib.error
import urllib.request
from typing import Iterable, List, Optional

from sqlalchemy import select

from .config import get_settings

_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
_TOKEN_URL = "https://oauth2.googleapis.com/token"
_FCM_URL = "https://fcm.googleapis.com/v1/projects/{project}/messages:send"

_lock = threading.Lock()
_cached_token: Optional[str] = None
_cached_until = 0.0


def _b64(data: bytes) -> str:
    import base64
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def _service_account() -> Optional[dict]:
    s = get_settings()
    path = (s.fcm_service_account_file or "").strip()
    if not path or not (s.fcm_project_id or "").strip():
        return None
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def enabled() -> bool:
    return _service_account() is not None


def _access_token() -> Optional[str]:
    """OAuth2 access token for the service account, cached until shortly before it expires."""
    global _cached_token, _cached_until
    with _lock:
        if _cached_token and time.time() < _cached_until:
            return _cached_token
        acc = _service_account()
        if acc is None:
            return None
        try:
            from cryptography.hazmat.primitives import hashes, serialization
            from cryptography.hazmat.primitives.asymmetric import padding

            now = int(time.time())
            header = _b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
            claims = _b64(json.dumps({
                "iss": acc["client_email"], "scope": _SCOPE, "aud": _TOKEN_URL,
                "iat": now, "exp": now + 3600,
            }).encode())
            signing_input = f"{header}.{claims}".encode()
            key = serialization.load_pem_private_key(acc["private_key"].encode(), password=None)
            signature = key.sign(signing_input, padding.PKCS1v15(), hashes.SHA256())
            assertion = f"{header}.{claims}.{_b64(signature)}"
            body = urllib.parse.urlencode({
                "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                "assertion": assertion,
            }).encode()
            req = urllib.request.Request(_TOKEN_URL, data=body,
                                         headers={"Content-Type": "application/x-www-form-urlencoded"})
            with urllib.request.urlopen(req, timeout=8) as r:  # noqa: S310 (fixed https host)
                data = json.loads(r.read().decode())
            _cached_token = data.get("access_token")
            _cached_until = time.time() + max(60, int(data.get("expires_in", 3600)) - 120)
            return _cached_token
        except Exception:  # noqa: BLE001 - push must never break a request
            return None


def tokens_for(db, user_type: str, user_ids: Iterable[int]) -> List[str]:
    from .models import DeviceToken

    ids = [int(i) for i in user_ids]
    if not ids:
        return []
    rows = db.scalars(select(DeviceToken).where(DeviceToken.user_type == user_type,
                                                DeviceToken.user_id.in_(ids)))
    return [r.token for r in rows]


def _send_one(token: str, title: str, body: str, data: dict) -> bool:
    """True when the token is dead and should be deleted."""
    s = get_settings()
    access = _access_token()
    if not access:
        return False
    # No channel_id on purpose: the app uses Firebase's default channel, so a missing
    # channel can never swallow the notification.
    payload = {"message": {"token": token, "notification": {"title": title, "body": body},
                           "android": {"priority": "high"}}}
    if data:
        payload["message"]["data"] = {k: str(v) for k, v in data.items()}
    req = urllib.request.Request(
        _FCM_URL.format(project=s.fcm_project_id.strip()), data=json.dumps(payload).encode(),
        headers={"Authorization": "Bearer " + access, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:  # noqa: S310 (fixed https host)
            r.read()
        return False
    except urllib.error.HTTPError as e:
        try:
            err = json.loads(e.read().decode()).get("error", {})
        except Exception:  # noqa: BLE001
            return False
        status = (err.get("status") or "").upper()
        details = json.dumps(err)
        return e.code == 404 or status == "NOT_FOUND" or "UNREGISTERED" in details
    except Exception:  # noqa: BLE001
        return False


def _drop(tokens: List[str]) -> None:
    from .db import SessionLocal
    from .models import DeviceToken

    if not tokens:
        return
    db = SessionLocal()
    try:
        for t in db.scalars(select(DeviceToken).where(DeviceToken.token.in_(tokens))):
            db.delete(t)
        db.commit()
    except Exception:  # noqa: BLE001
        db.rollback()
    finally:
        db.close()


def _worker(tokens: List[str], title: str, body: str, data: dict) -> None:
    dead = [t for t in tokens if _send_one(t, title, body, data)]
    _drop(dead)


def send_async(tokens: List[str], title: str, body: str, data: Optional[dict] = None) -> None:
    """Send in a background thread so a request never waits on Google."""
    tokens = [t for t in tokens if t]
    if not tokens or not enabled():
        return
    threading.Thread(target=_worker, args=(tokens, title, body[:200], data or {}), daemon=True).start()


def notify_users(db, user_type: str, user_ids: Iterable[int], title: str, body: str,
                 data: Optional[dict] = None) -> None:
    send_async(tokens_for(db, user_type, user_ids), title, body, data)
