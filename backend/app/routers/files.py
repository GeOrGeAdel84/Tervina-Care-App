"""Attachments (prescription photos, PDFs) on a request.

Upload is a raw body (no multipart dependency): POST /api/requests/{ref}/files?name=rx.jpg
with the file bytes as the body. Files are encrypted (Fernet, key FILES_KEY from .env) and stored under UPLOAD_DIR (outside the repo) with random
names. Nobody gets a public URL: the owner or staff ask for a short-lived link (5 minutes), which is
then used to view or download.
"""
import io
import re
import uuid
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from cryptography.fernet import Fernet, InvalidToken
from fastapi.responses import Response
from PIL import Image, ImageOps
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import schemas
from ..config import get_settings
from ..db import get_db
from ..deps import current_customer, require_perm
from ..helpers import log_event
from ..models import Customer, RequestFile, ServiceRequest, StaffUser
from ..security import create_token, decode_token

router = APIRouter(prefix="/api", tags=["files"])

_TYPES = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "application/pdf": ".pdf"}


def sniff(data: bytes) -> str | None:
    """Decide the type from the bytes, never from what the client claims."""
    if data[:3] == b"\xff\xd8\xff":
        return "image/jpeg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "image/png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    if data[:5] == b"%PDF-":
        return "application/pdf"
    return None


IMAGE_MAX_PX = 1600   # longest side kept for the stored picture
THUMB_PX = 320        # small preview shown in lists
Image.MAX_IMAGE_PIXELS = 40_000_000  # refuse decompression bombs


def compress_image(data: bytes) -> tuple[bytes, bytes]:
    """Original photo -> (WebP at most 1600 px, WebP thumbnail 320 px). Raises ValueError on a broken image."""
    try:
        im = Image.open(io.BytesIO(data))
        im = ImageOps.exif_transpose(im)
        im.load()
    except Exception as e:  # noqa: BLE001 - Pillow raises many kinds
        raise ValueError("bad image") from e
    im = im.convert("RGBA" if "A" in im.getbands() else "RGB")

    def _webp(img: Image.Image, px: int, quality: int) -> bytes:
        img = img.copy()
        img.thumbnail((px, px))
        out = io.BytesIO()
        img.save(out, "WEBP", quality=quality, method=4)
        return out.getvalue()

    return _webp(im, IMAGE_MAX_PX, 80), _webp(im, THUMB_PX, 70)


def _thumb_name(stored: str) -> str:
    return stored.rsplit(".", 1)[0] + "_t.webp"


def _fernet() -> Fernet:
    key = get_settings().files_key.strip()
    try:
        return Fernet(key.encode())
    except Exception:
        raise HTTPException(503, "رفع الملفات غير مفعّل: FILES_KEY ناقص في ملف .env / File uploads are off: FILES_KEY is missing or invalid in .env")


def _clean_name(name: str, ext: str) -> str:
    base = re.split(r"[\\/]", name or "")[-1]
    base = re.sub(r"[^\w.\- \u0600-\u06FF]", "_", base).strip(" .")[:120]
    return base or f"file{ext}"


def _own(db: Session, c: Customer, ref: str) -> ServiceRequest:
    r = db.scalar(select(ServiceRequest).where(ServiceRequest.ref == ref, ServiceRequest.customer_id == c.id,
                                               ServiceRequest.deleted_at.is_(None)))
    if not r:
        raise HTTPException(404, "Request not found")
    return r


def _file(db: Session, ref: str, fid: int, customer_id: int | None = None) -> RequestFile:
    q = (select(RequestFile).join(ServiceRequest, ServiceRequest.id == RequestFile.request_id)
         .where(ServiceRequest.ref == ref, RequestFile.id == fid))
    if customer_id is not None:
        q = q.where(ServiceRequest.customer_id == customer_id, ServiceRequest.deleted_at.is_(None))
    f = db.scalar(q)
    if not f:
        raise HTTPException(404, "File not found")
    return f


@router.post("/requests/{ref}/files", response_model=schemas.FileOut, status_code=201)
async def upload(ref: str, request: Request, name: str = Query(default="", max_length=200),
                 c: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    s = get_settings()
    limit = s.max_upload_mb * 1024 * 1024
    fernet = _fernet()
    r = _own(db, c, ref)
    if len(r.files) >= s.max_files_per_request:
        raise HTTPException(409, f"الحد الأقصى {s.max_files_per_request} ملفات / Max {s.max_files_per_request} files")
    declared = request.headers.get("content-length")
    if declared and declared.isdigit() and int(declared) > limit:
        raise HTTPException(413, f"الملف أكبر من {s.max_upload_mb} ميجا / File is over {s.max_upload_mb} MB")
    chunks, total = [], 0
    async for chunk in request.stream():
        total += len(chunk)
        if total > limit:
            raise HTTPException(413, f"الملف أكبر من {s.max_upload_mb} ميجا / File is over {s.max_upload_mb} MB")
        chunks.append(chunk)
    data = b"".join(chunks)
    mime = sniff(data)
    if not data or mime is None:
        raise HTTPException(415, "النوع غير مدعوم: صور (JPG, PNG, WEBP) أو PDF فقط / Only JPG, PNG, WEBP or PDF")
    thumb = None
    if mime.startswith("image/"):
        try:
            data, thumb = compress_image(data)  # smaller file, WebP, plus a thumbnail
        except ValueError:
            raise HTTPException(415, "الصورة تالفة أو غير مدعومة / The image is damaged or not supported")
        mime = "image/webp"
    folder: Path = s.upload_path
    folder.mkdir(parents=True, exist_ok=True)
    stored = uuid.uuid4().hex + _TYPES[mime]
    (folder / stored).write_bytes(fernet.encrypt(data))
    if thumb is not None:
        (folder / _thumb_name(stored)).write_bytes(fernet.encrypt(thumb))
    shown = _clean_name(name, _TYPES[mime])
    if mime == "image/webp" and not shown.lower().endswith(".webp"):
        shown = (shown.rsplit(".", 1)[0] if "." in shown else shown) + ".webp"
    f = RequestFile(request_id=r.id, original_name=shown, stored_name=stored, mime=mime, size=len(data))
    db.add(f)
    log_event(db, r, "customer", c.id, "file_added", {"name": f.original_name})
    db.commit()
    db.refresh(f)
    return schemas.FileOut(id=f.id, name=f.original_name, mime=f.mime, size=f.size)


def _link(f: RequestFile, thumb: bool = False) -> dict:
    return {"url": f"/api/files/dl?t={create_token(f.id, 'file', 5 / 60)}" + ("&thumb=1" if thumb else ""),
            "expires_in_seconds": 300}


@router.post("/requests/{ref}/files/{fid}/link")
def customer_link(ref: str, fid: int, thumb: bool = False, c: Customer = Depends(current_customer),
                  db: Session = Depends(get_db)):
    return _link(_file(db, ref, fid, c.id), thumb)


@router.post("/admin/requests/{ref}/files/{fid}/link")
def staff_link(ref: str, fid: int, thumb: bool = False, u: StaffUser = Depends(require_perm("orders")),
               db: Session = Depends(get_db)):
    return _link(_file(db, ref, fid), thumb)


@router.get("/files/dl")
def download(t: str, thumb: bool = False, db: Session = Depends(get_db)):
    fid = decode_token(t, "file")
    f = db.get(RequestFile, fid) if fid else None
    path = get_settings().upload_path / f.stored_name if f else None
    if f is not None and thumb:  # small preview when one exists, else the file itself
        tp = get_settings().upload_path / _thumb_name(f.stored_name)
        if tp.is_file():
            path = tp
    if f is None or path is None or not path.is_file():
        raise HTTPException(404, "File not found or link expired")
    try:
        data = _fernet().decrypt(path.read_bytes())
    except InvalidToken:
        raise HTTPException(500, "Cannot decrypt this file (wrong FILES_KEY?)")
    from urllib.parse import quote
    return Response(data, media_type=f.mime, headers={
        "Content-Disposition": "inline; filename*=UTF-8''" + quote(f.original_name),
        "X-Content-Type-Options": "nosniff",
        "Cache-Control": "private, max-age=300" if thumb else "private, no-store"})
