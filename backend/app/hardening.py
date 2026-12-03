"""Response security headers and a small per-IP rate limiter (in memory, one process).

Rate limit: sign in, register and OTP are limited per IP (default 20 per minute), uploads 30 per minute.
This sits next to the per-account lockout (5 wrong passwords lock the account for 15 minutes).
With several server processes each keeps its own count, so put a reverse proxy or WAF in front for stronger limits.
"""
import time
from collections import defaultdict, deque

from starlette.requests import Request
from starlette.responses import JSONResponse
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .config import get_settings

_AUTH_PATHS = {"/api/auth/login", "/api/auth/register", "/api/auth/forgot-password",
               "/api/admin/login", "/api/admin/verify-otp"}
_NO_CSP_PREFIXES = ("/docs", "/openapi.json", "/api/files/dl")  # docs page needs scripts; PDF viewer needs its own


class SecurityHeadersMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        path = scope["path"]
        prod = get_settings().is_production

        async def wrapped(message: Message) -> None:
            if message["type"] == "http.response.start":
                h = {k.decode().lower() for k, _ in message["headers"]}
                add = {
                    "x-content-type-options": "nosniff",
                    "x-frame-options": "DENY",
                    "referrer-policy": "no-referrer",
                    "permissions-policy": "geolocation=(), camera=(), microphone=(), payment=()",
                    "cross-origin-opener-policy": "same-origin",
                }
                if not path.startswith(_NO_CSP_PREFIXES):
                    add["content-security-policy"] = "default-src 'none'; frame-ancestors 'none'"
                if prod:
                    add["strict-transport-security"] = "max-age=31536000; includeSubDomains"
                if "cache-control" not in h and path.startswith("/api/") and not path.startswith("/api/health"):
                    add["cache-control"] = "no-store"  # API answers are personal data: never keep them in shared caches
                for k, v in add.items():
                    if k not in h:
                        message["headers"].append((k.encode(), v.encode()))
            await send(message)

        await self.app(scope, receive, wrapped)


class RateLimitMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app
        self.hits: dict[tuple[str, str], deque] = defaultdict(deque)
        self._last_prune = time.monotonic()

    def _ip(self, scope: Scope, request: Request) -> str:
        if get_settings().trust_proxy:
            fwd = request.headers.get("x-forwarded-for", "")
            if fwd:
                return fwd.split(",")[0].strip()
        client = scope.get("client")
        return client[0] if client else "unknown"

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http" or scope["method"] == "OPTIONS":
            await self.app(scope, receive, send)
            return
        path, method = scope["path"], scope["method"]
        s = get_settings()
        if method == "POST" and path in _AUTH_PATHS:
            group, limit = "auth", s.rate_limit_auth_per_min
        elif method == "POST" and path.startswith("/api/requests/") and path.endswith("/files"):
            group, limit = "upload", s.rate_limit_upload_per_min
        else:
            await self.app(scope, receive, send)
            return
        now = time.monotonic()
        q = self.hits[(self._ip(scope, Request(scope)), group)]
        while q and q[0] < now - 60:
            q.popleft()
        if len(q) >= limit:
            retry = max(1, int(60 - (now - q[0])))
            resp = JSONResponse({"detail": "محاولات كتير، استنى شوية وجرب تاني / Too many attempts, try again in a minute"},
                                status_code=429, headers={"Retry-After": str(retry)})
            await resp(scope, receive, send)
            return
        q.append(now)
        if now - self._last_prune > 300:  # forget idle IPs
            self._last_prune = now
            for k in [k for k, v in self.hits.items() if not v or v[-1] < now - 60]:
                del self.hits[k]
        await self.app(scope, receive, send)
