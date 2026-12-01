"""Rebuild sql/schema.sql (the one script to run in MySQL) from sql/migrations/*.sql."""
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "sql"
head = (
    "-- Tervina Care: full MySQL 8 schema + seed catalog. GENERATED from sql/migrations/*.sql\n"
    "-- (python scripts/build_schema.py). Run once on an empty database:\n"
    "--   CREATE DATABASE tervina CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\n"
    "--   USE tervina;  then run this file.\n"
    "-- It contains no passwords. The first super admin is created by `python -m app.seed`.\n\n"
)
parts = [p.read_text(encoding="utf-8") for p in sorted((root / "migrations").glob("*.sql"))]
(root / "schema.sql").write_text(head + "\n\n".join(parts), encoding="utf-8")
print("wrote", root / "schema.sql")
