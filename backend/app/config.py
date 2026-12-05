"""Settings, read from environment variables or a local .env file.

Nothing secret lives in the repo. Copy .env.example to .env and fill it in.
"""
from functools import lru_cache
from typing import List, Optional

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import URL


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_env: str = "dev"  # dev | production

    # Database. Either one full URL, or the separate DB_* parts (easier when the
    # password has special characters, no URL-encoding needed).
    database_url: Optional[str] = None
    db_host: str = "127.0.0.1"
    db_port: int = 3306
    db_name: str = "tervina"
    db_user: str = "root"
    db_password: str = ""
    auto_create_tables: bool = False  # keep False with MySQL: run sql/schema.sql instead

    # Auth
    jwt_secret: str = ""
    customer_token_hours: int = 24 * 30
    staff_token_hours: int = 720  # 30 days: the admin signs in once per device and stays signed in until they log out
    otp_mode: str = "dev"  # dev (fixed code, for testing) | totp (authenticator app)
    # Admin sign-in step 2. False (the testing-period setting) = username + password only, no
    # authenticator code. Set ADMIN_OTP_REQUIRED=true before launch to bring the token step back:
    # that is the one value, no code change. Accounts that already enrolled a secret keep working.
    admin_otp_required: bool = False
    dev_otp: str = "123456"
    otp_ttl_minutes: int = 5
    max_failed_logins: int = 5
    lockout_minutes: int = 15
    # Per-IP request limits (per minute). 429 when exceeded. Sign in / register / OTP are the sensitive ones.
    rate_limit_auth_per_min: int = 20
    rate_limit_upload_per_min: int = 30
    # Only true behind your own reverse proxy (nginx, Caddy, Cloudflare): then the real IP comes from X-Forwarded-For.
    trust_proxy: bool = False

    # First super admin, created by `python -m app.seed`
    superadmin_username: str = "admin"
    superadmin_password: str = ""
    superadmin_name: str = "مدير النظام"

    # Uploaded prescriptions / photos. Keep this OUTSIDE the repo. Default: ~/tervina_uploads
    upload_dir: str = ""
    # Key used to encrypt uploaded files on disk (Fernet). Generate: python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
    # Keep it in .env only. If you lose it, existing uploads cannot be opened.
    files_key: str = ""
    # Address from the map pin. Empty key = free OpenStreetMap (Nominatim). With a Google key = better quality.
    google_maps_api_key: str = ""
    geocoder_contact: str = ""  # your email, sent to OpenStreetMap as part of the User-Agent (their rule)
    max_upload_mb: int = 8
    max_files_per_request: int = 5

    cors_origins: str = "*"  # comma separated list, or *

    # Android push (Firebase Cloud Messaging). Leave both empty to keep push off.
    # Put the service account JSON file on the server (outside the repo) and point this at it.
    fcm_service_account_file: str = ""
    fcm_project_id: str = ""

    @field_validator("app_env", "otp_mode")
    @classmethod
    def _lower(cls, v: str) -> str:
        return v.strip().lower()

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"

    @property
    def upload_path(self):
        from pathlib import Path
        return Path(self.upload_dir).expanduser() if self.upload_dir.strip() else Path.home() / "tervina_uploads"

    @property
    def cors_list(self) -> List[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def sqlalchemy_url(self):
        if self.database_url:
            return self.database_url
        return URL.create(
            "mysql+pymysql",
            username=self.db_user,
            password=self.db_password or None,
            host=self.db_host,
            port=self.db_port,
            database=self.db_name,
            query={"charset": "utf8mb4"},
        )

    def check(self) -> None:
        """Fail fast on unsafe configuration."""
        if len(self.jwt_secret) < 32:
            raise RuntimeError(
                "JWT_SECRET is missing or too short (need 32+ characters). "
                "Generate one with: python -c \"import secrets; print(secrets.token_urlsafe(48))\""
            )
        if self.otp_mode not in ("dev", "totp"):
            raise RuntimeError("OTP_MODE must be 'dev' or 'totp'")
        if self.is_production and self.otp_mode == "dev":
            raise RuntimeError("OTP_MODE=dev is not allowed when APP_ENV=production. Use totp.")
        if self.is_production and self.cors_origins.strip() == "*":
            raise RuntimeError("Set CORS_ORIGINS to your real app origins when APP_ENV=production.")


@lru_cache
def get_settings() -> Settings:
    return Settings()
