"""Tervina Care API (Phase 2). Run: uvicorn app.main:app --reload"""
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import get_settings
from .hardening import RateLimitMiddleware, SecurityHeadersMiddleware

settings = get_settings()
settings.check()

from .db import Base, engine  # noqa: E402  (after settings check on purpose)
from .routers import (admin, admin_customers, addresses, admin_services, customer, files, notifications,
                       password_resets, public, push as push_router, staff)  # noqa: E402


@asynccontextmanager
async def lifespan(_: FastAPI):
    if settings.auto_create_tables:
        Base.metadata.create_all(engine)
    if settings.is_production and not settings.admin_otp_required:
        logging.getLogger("tervina").warning(
            "Admin sign-in is password only in production (ADMIN_OTP_REQUIRED=false, allowed by "
            "ALLOW_PASSWORD_ONLY_ADMIN=true). Set ADMIN_OTP_REQUIRED=true and drop the opt-out to require the code.")
    yield


app = FastAPI(
    title="Tervina Care API",
    version="2.0.0",
    lifespan=lifespan,
    docs_url=None if settings.is_production else "/docs",
    redoc_url=None,
    openapi_url=None if settings.is_production else "/openapi.json",
)
app.add_middleware(RateLimitMiddleware)
app.add_middleware(SecurityHeadersMiddleware)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_list,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/api/health", tags=["health"])
def health():
    return {"status": "ok"}


app.include_router(public.router)
app.include_router(customer.router)
app.include_router(admin.router)
app.include_router(staff.router)
app.include_router(admin_customers.router)
app.include_router(files.router)
app.include_router(notifications.router)
app.include_router(addresses.router)
app.include_router(admin_services.router)
app.include_router(password_resets.router)
app.include_router(push_router.router)
