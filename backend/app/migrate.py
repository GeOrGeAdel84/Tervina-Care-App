"""Apply sql/migrations/*.sql in order, remembering what ran in schema_migrations.

    python -m app.migrate

Use this OR run sql/schema.sql by hand (schema.sql already records its versions,
so migrate afterwards only applies newer files).
"""
import re
from pathlib import Path

from sqlalchemy import text

from .db import engine

# If a version is recorded but its change is missing (e.g. a script stopped half way), re-apply it.
VERIFY = {"003_customers": ("customers", "address"), "004_request_files": ("request_files", "stored_name"),
          "005_map_address": ("requests", "map_address"),
          "006_prices_floor": ("services", "default_price"),
          "008_notifications": ("notifications", "read_at"),
          "009_customer_addresses": ("customer_addresses", "is_default"),
          "012_customer_cancel": ("requests", "cancelled_by"),
          "013_doctor_visit": ("categories", "parent_code"),
          "014_care_team": ("requests", "caregiver_gender"),
          "015_care_home": ("requests", "patient_gender"),
          "019_admin_login_hardening": ("staff_users", "otp_last_step"),
          "020_password_version": ("customers", "pwd_ver")}
MIGRATIONS = Path(__file__).resolve().parent.parent / "sql" / "migrations"


def split_statements(sql: str):
    sql = re.sub(r"^\s*--.*$", "", sql, flags=re.M)
    return [s.strip() for s in re.split(r";\s*(?:\n|$)", sql) if s.strip()]


def main() -> None:
    with engine.begin() as conn:
        conn.execute(text("CREATE TABLE IF NOT EXISTS schema_migrations (version VARCHAR(100) NOT NULL PRIMARY KEY, "
                          "applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP) DEFAULT CHARSET=utf8mb4"))
        for version, (table, column) in VERIFY.items():
            has_table = conn.execute(text("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :t"), {"t": table}).scalar()
            has_col = conn.execute(text("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = :t AND column_name = :c"), {"t": table, "c": column}).scalar()
            if not has_col:
                conn.execute(text("DELETE FROM schema_migrations WHERE version = :v"), {"v": version})
        done = {r[0] for r in conn.execute(text("SELECT version FROM schema_migrations"))}
    for f in sorted(MIGRATIONS.glob("*.sql")):
        version = f.stem
        if version in done:
            continue
        print("applying", version)
        with engine.begin() as conn:
            for stmt in split_statements(f.read_text(encoding="utf-8")):
                conn.exec_driver_sql(stmt.replace("%", "%%"))
            conn.execute(text("INSERT IGNORE INTO schema_migrations (version) VALUES (:v)"), {"v": version})
    print("database is up to date")


if __name__ == "__main__":
    main()
