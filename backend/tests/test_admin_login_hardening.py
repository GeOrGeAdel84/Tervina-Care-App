"""Review C1: admin sign-in hardening.

Every test here fails on 507f70d and passes after the fix:
staff accounts were exempt from the lockout, a password-only admin was accepted in production
without a deliberate opt-out, one account could mint unlimited OTP challenges, and a TOTP code
could be replayed inside its 30 second window.
"""
import pytest
import pyotp
from sqlalchemy import func, select, update

from app.config import Settings, get_settings
from app.db import SessionLocal
from app.models import OtpChallenge, StaffUser
from app.security import hash_secret, new_totp_secret
from tests.test_flow import staff_login

ROOT = "root"
ROOT_PASSWORD = "Sup3rSecret!"


@pytest.fixture
def clean_staff():
    """One shared database: a lockout, an enrolled secret or an extra challenge must not leak."""
    yield
    with SessionLocal() as db:
        db.execute(update(StaffUser).values(failed_logins=0, locked_until=None, otp_secret=None, otp_last_step=None))
        db.commit()


@pytest.fixture
def settings_override(monkeypatch):
    def apply(**env):
        for key, value in env.items():
            monkeypatch.setenv(key, str(value))
        get_settings.cache_clear()
        return get_settings()
    yield apply
    monkeypatch.undo()
    get_settings.cache_clear()


def test_staff_account_locks_after_repeated_bad_passwords(client, clean_staff):
    for _ in range(5):
        assert client.post("/api/admin/login", json={"username": ROOT, "password": "wrong-password"}).status_code == 401
    # The right password must not walk past the lockout.
    assert client.post("/api/admin/login", json={"username": ROOT, "password": ROOT_PASSWORD}).status_code == 429


def test_default_is_password_plus_code_in_production():
    assert Settings.model_fields["admin_otp_required"].default is True
    assert Settings.model_fields["app_env"].default == "production"
    assert Settings.model_fields["allow_password_only_admin"].default is False


def test_production_refuses_password_only_admin_without_the_opt_in():
    base = dict(jwt_secret="x" * 48, otp_mode="totp", cors_origins="https://app.example", app_env="production")
    with pytest.raises(RuntimeError):
        Settings(admin_otp_required=False, allow_password_only_admin=False, **base).check()
    Settings(admin_otp_required=False, allow_password_only_admin=True, **base).check()
    Settings(admin_otp_required=True, **base).check()


def test_otp_challenges_are_capped_per_account_per_hour(client, clean_staff, settings_override):
    with SessionLocal() as db:
        used = db.scalar(select(func.count()).select_from(OtpChallenge).join(
            StaffUser, StaffUser.id == OtpChallenge.staff_id).where(StaffUser.username == ROOT)) or 0
    settings_override(OTP_CHALLENGES_PER_HOUR=used + 2)
    for _ in range(2):
        r = client.post("/api/admin/login", json={"username": ROOT, "password": ROOT_PASSWORD})
        assert r.status_code == 200, r.text
        assert r.json()["otp_required"] is True
    assert client.post("/api/admin/login", json={"username": ROOT, "password": ROOT_PASSWORD}).status_code == 429


def test_totp_code_cannot_be_used_twice(client, clean_staff, settings_override):
    secret = new_totp_secret()
    with SessionLocal() as db:
        db.execute(update(StaffUser).where(StaffUser.username == ROOT).values(otp_secret=secret))
        db.commit()
    settings_override(OTP_MODE="totp")
    code = pyotp.TOTP(secret).now()
    first = client.post("/api/admin/login", json={"username": ROOT, "password": ROOT_PASSWORD})
    assert first.status_code == 200, first.text
    assert client.post("/api/admin/verify-otp", json={"challenge_id": first.json()["challenge_id"], "code": code}).status_code == 200
    # A fresh challenge does not make the same code valid again.
    second = client.post("/api/admin/login", json={"username": ROOT, "password": ROOT_PASSWORD})
    assert second.status_code == 200, second.text
    assert client.post("/api/admin/verify-otp", json={"challenge_id": second.json()["challenge_id"], "code": code}).status_code == 401


def test_full_sign_in_still_works_with_the_code(client, clean_staff):
    headers = staff_login(client, ROOT, ROOT_PASSWORD)
    assert client.get("/api/admin/me", headers=headers).json()["username"] == ROOT
