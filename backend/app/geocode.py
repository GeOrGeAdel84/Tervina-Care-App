"""Reverse geocoding: coordinates -> a readable Arabic address.

Default: OpenStreetMap Nominatim (free, no key). Fair-use rules: max 1 request per second, a real
User-Agent, and cache results (we store the answer on the request, so each request is looked up once).
Better quality: set GOOGLE_MAPS_API_KEY in .env and Google's Geocoding API is used instead (paid per call
after Google's free monthly credit). The key lives only in .env.
"""
import json
import threading
import time
import urllib.parse
import urllib.request
from typing import Optional, Tuple

from .config import get_settings

_lock = threading.Lock()
_last = 0.0


def _get(url: str, headers: dict) -> dict:
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=6) as r:  # noqa: S310 (fixed https hosts)
        return json.loads(r.read().decode("utf-8"))


def _nominatim(lat: float, lng: float) -> Optional[str]:
    global _last
    s = get_settings()
    with _lock:  # one request per second at most
        wait = 1.1 - (time.monotonic() - _last)
        if wait > 0:
            time.sleep(wait)
        _last = time.monotonic()
    ua = "TervinaCare/1.0" + (f" ({s.geocoder_contact})" if s.geocoder_contact else "")
    q = urllib.parse.urlencode({"format": "jsonv2", "lat": f"{lat:.7f}", "lon": f"{lng:.7f}", "zoom": 18,
                                "addressdetails": 1, "accept-language": "ar"})
    data = _get("https://nominatim.openstreetmap.org/reverse?" + q, {"User-Agent": ua, "Accept-Language": "ar"})
    a = data.get("address") or {}
    street = " ".join(x for x in [a.get("house_number"), a.get("road")] if x)
    parts = [street, a.get("neighbourhood") or a.get("quarter"), a.get("suburb"),
             a.get("city_district"), a.get("city") or a.get("town") or a.get("village"), a.get("state")]
    out, seen = [], set()
    for p in parts:
        if p and p not in seen:
            seen.add(p)
            out.append(p)
    return "، ".join(out) or data.get("display_name")


def _google(lat: float, lng: float) -> Optional[str]:
    s = get_settings()
    q = urllib.parse.urlencode({"latlng": f"{lat:.7f},{lng:.7f}", "language": "ar", "key": s.google_maps_api_key})
    data = _get("https://maps.googleapis.com/maps/api/geocode/json?" + q, {})
    if data.get("status") != "OK":
        raise RuntimeError(f"Google geocoding: {data.get('status')} {data.get('error_message', '')}".strip())
    results = data.get("results") or []
    best = next((r for r in results if {"street_address", "premise", "subpremise"} & set(r.get("types", []))), None) \
        or next((r for r in results if "route" in r.get("types", [])), None) or (results[0] if results else None)
    return best.get("formatted_address") if best else None


def reverse(lat: float, lng: float) -> Tuple[Optional[str], str]:
    """Returns (address or None, source name). Never raises: a failure just returns (None, source)."""
    s = get_settings()
    source = "google" if s.google_maps_api_key.strip() else "osm"
    try:
        addr = _google(lat, lng) if source == "google" else _nominatim(lat, lng)
        return (addr.strip() if addr else None), source
    except Exception:
        return None, source
