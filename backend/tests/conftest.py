import os
import tempfile

_dir = tempfile.mkdtemp()
os.environ.update(
    APP_ENV="dev", DATABASE_URL=f"sqlite:///{_dir}/test.db", AUTO_CREATE_TABLES="true",
    JWT_SECRET="x" * 48, FILES_KEY="uXrw16mWOt5SEjp77N648gzn7PukmHDbRT1Dme4ihd0=", UPLOAD_DIR=f"{_dir}/uploads", OTP_MODE="dev", DEV_OTP="123456", OTP_CHALLENGES_PER_HOUR="1000",
    RATE_LIMIT_AUTH_PER_MIN="100000", RATE_LIMIT_UPLOAD_PER_MIN="100000",
    SUPERADMIN_USERNAME="root", SUPERADMIN_PASSWORD="Sup3rSecret!", CORS_ORIGINS="*",
)

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import seed  # noqa: E402
from app.db import Base, engine  # noqa: E402
from app.main import app  # noqa: E402


@pytest.fixture(scope="session")
def client():
    Base.metadata.create_all(engine)
    seed.main()
    with TestClient(app) as c:
        yield c
