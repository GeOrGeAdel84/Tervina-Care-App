"""Tiny in-process cache for data that rarely changes (the service catalog).

Entries live CATALOG_TTL seconds and are dropped at once when staff change a service (see clear()).
Each cached body has an ETag, so apps and browsers can revalidate and get a 304 with no body.
"""
import hashlib
import json
import time
from typing import Callable

from fastapi import Request, Response
from fastapi.encoders import jsonable_encoder

CATALOG_TTL = 300
_store: dict[str, tuple[float, bytes, str]] = {}


def clear() -> None:
    _store.clear()


def cached_json(request: Request, key: str, build: Callable[[], object]) -> Response:
    now = time.monotonic()
    hit = _store.get(key)
    if hit is None or hit[0] < now:
        body = json.dumps(jsonable_encoder(build()), ensure_ascii=False, separators=(",", ":")).encode()
        etag = '"' + hashlib.sha256(body).hexdigest()[:16] + '"'
        hit = (now + CATALOG_TTL, body, etag)
        _store[key] = hit
    _, body, etag = hit
    headers = {"ETag": etag, "Cache-Control": f"public, max-age={CATALOG_TTL}"}
    if request.headers.get("if-none-match") == etag:
        return Response(status_code=304, headers=headers)
    return Response(body, media_type="application/json", headers=headers)
