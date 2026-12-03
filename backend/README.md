# Tervina Care API (Phase 2)

FastAPI + MySQL 8. Customers sign in with phone + password (no OTP). Staff sign in with
username + password + OTP. The super admin manages staff and per-user permissions.

## What it does

| Who | Can |
|---|---|
| Guest | Browse categories and services |
| Customer | Register / sign in (phone + password), place a request, follow it, accept or decline a quote |
| Staff | See all requests. With permission: **change_status** (quote, confirm, on the way, done), **cancel**, **returns** (refund), **delete** (soft delete), **customers** (customer list, detail, order history, spend) |
| Super admin | Everything, plus create/edit/disable/delete staff and set each user's permissions |

Request flow: `new -> quoted -> confirmed -> on_way -> done`; side exits `declined` (customer) and `cancelled` (staff).
Staff can also confirm directly with a price (phone agreement). Every action is written to `request_events`.
Permissions are checked on the server on every call. Docs at `/docs` (dev only).

## Windows setup (MySQL already installed)

1. Install Python 3.12 (tick "Add to PATH").
2. In MySQL (Workbench or `mysql -u root -p`) create the database and an app user (pick your own password):
   ```sql
   CREATE DATABASE tervina CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   CREATE USER 'tervina_app'@'localhost' IDENTIFIED BY 'CHOOSE_A_PASSWORD';
   GRANT ALL ON tervina.* TO 'tervina_app'@'localhost';
   ```
3. Run the schema: open `backend/sql/schema.sql` in Workbench, select the `tervina` database, execute it.
   (Or: `mysql -u root -p tervina < sql\schema.sql`)
4. In the `backend` folder:
   ```
   python -m venv .venv
   .venv\Scripts\pip install -r requirements.txt
   copy .env.example .env
   ```
5. Edit `.env` yourself: `DB_PASSWORD`, `JWT_SECRET` (generate with
   `python -c "import secrets; print(secrets.token_urlsafe(48))"`), `SUPERADMIN_PASSWORD`. Nobody else sees this file; it is git-ignored.
6. Seed the service catalog and the first super admin:
   ```
   .venv\Scripts\python -m app.seed
   ```
   (`--demo` also adds two demo staff users with random passwords printed once.)
7. Start: `run.bat` (or `.venv\Scripts\uvicorn app.main:app --reload`). Open http://localhost:8000/docs

## Docker

```
copy .env.example .env      (fill DB_PASSWORD, JWT_SECRET, SUPERADMIN_PASSWORD)
docker compose up -d --build
docker compose exec api python -m app.seed
```
This starts its own MySQL 8 (port 3307 on your PC, schema loaded automatically) and the API on 8000.
To use the MySQL already on your PC instead: set `DOCKER_DB_HOST=host.docker.internal` and `DOCKER_DB_PORT=3306`
in `.env` and run `docker compose up -d --build api --no-deps`.

## OTP for staff

- `OTP_MODE=dev`: fixed code from `DEV_OTP` in `.env`. For testing only. Refused when `APP_ENV=production`.
- `OTP_MODE=totp`: real authenticator app (Google Authenticator, Microsoft Authenticator). Creating a staff user
  returns an `otp_provisioning_uri` once (turn it into a QR code to scan); `POST /api/admin/staff/{id}/otp/reset` issues a new one.
  `python -m app.seed` prints the super admin's URI once.
- No SMS provider is wired yet. If you want codes by SMS/WhatsApp later, that plugs into `routers/admin.py` login.

## Customers

A customer is a phone number + name. After an order the name, address, landmark and location are saved on the profile
(shown in customer detail, used to prefill the next order). Endpoints (need the `customers` permission):
`GET /api/admin/customers?q=&sort=recent|orders|spend`, `GET /api/admin/customers/{id}`.
`GET /api/admin/stats/overview?range=day|week|month` gives real stats (any staff).
Spend = completed orders minus refunds. Upgrading: run `python -m app.migrate` (applies 003), then the super admin grants `customers` to staff.

## Location and attachments

- The request form captures the device/browser location (lat/lng) and saves it on the request and the customer profile.
- Customers can attach up to 5 files (JPG, PNG, WEBP, PDF, 8 MB each). The server checks the real file type from the bytes.
  Files are encrypted (Fernet) with `FILES_KEY` from `.env` and stored in `UPLOAD_DIR` (default `~/tervina_uploads`, outside the repo).
  MySQL only keeps the metadata (`request_files`, migration 004).
- There is no public URL. The owner or staff ask for a link that works for 5 minutes (`POST .../files/{id}/link`).
- Set `FILES_KEY` once: `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"` and paste into `.env`.
  Back it up: without it old uploads cannot be opened.

## Database files

- `sql/schema.sql`: the one script to run (generated; schema + catalog seed).
- `sql/migrations/001_init.sql`, `002_seed_catalog.sql`, `003_customers.sql`, `004_request_files.sql`, `005` (address from map), `006_prices_floor.sql`, `007_orders_users_perms.sql`: same content, numbered. Future changes go in new numbered files;
  `python -m app.migrate` applies the ones not yet recorded in `schema_migrations`. After editing migrations run `python scripts/build_schema.py`.

## Tests

```
pip install -r requirements-dev.txt
pytest
```
Tests run on SQLite against the whole flow (sign up, quote, accept, status, permissions, refund, delete, lockout).
Run the schema on real MySQL once to confirm: the SQL is MySQL 8 syntax, parse-checked, not yet executed against a live MySQL by the author.

## Security notes

- Passwords hashed with Argon2. Accounts lock for 15 min after 5 wrong passwords. JWT in `Authorization: Bearer`.
- Secrets only in `.env` (never committed). Production needs `APP_ENV=production`, OTP_MODE=totp, real `CORS_ORIGINS`, HTTPS in front.
- Not done yet: rate limit per IP, token revocation on password change (tokens expire: customers 30 days, staff 12 h), SMS provider, payments, photo upload.

## Connect the Flutter app

```
cd app
flutter run --dart-define=API_MODE=real --dart-define=API_BASE_URL=http://localhost:8000
```
Android emulator: `http://10.0.2.2:8000`. Real phone: your PC's LAN IP. Without the flags the app stays in demo (mock) mode.

## Service prices, floor/apartment, map address (migrations 005, 006)
- Admin screen "Services and prices" (`GET/PATCH /api/admin/services`) needs the `services` permission (super admin grants it). Each service has an optional default price; it prefills the order price. Admin can override the price per order; the default stays unchanged.
- Confirming an order needs a price: body price, else the order price, else the service default. Otherwise 422 "Set the price before confirming".
- Requests store `floor` and `apartment`; shown to admin and customer.
- Address from map: reverse geocoding with OSM Nominatim by default (free, about 1 req/sec). Optional `GOOGLE_MAPS_API_KEY` (only in .env, restrict to Geocoding API) and `GEOCODER_CONTACT` (your email, for OSM User-Agent).
- Upgrade: `git pull`, `python -m app.migrate`, restart.

## Permissions (migration 007)
Every admin feature has its own grantable permission (users screen): `orders` (see and work the orders board), `change_status`, `cancel`, `returns`, `delete`, `customers`, `services`, `users` (manage staff). Super admin has all. The server checks each call. Only a super admin can grant `users` or edit someone who has it or is super. Migration 007 gives `orders` once to existing non-super staff so nobody loses access.

## Pinned dependencies and CI

- `requirements.txt` lists what the app needs. `requirements.lock` (and `requirements-dev.lock` for tests) pin every package, including the indirect ones, with hashes, for Python 3.12. Docker and CI install from the lockfiles.
- Refresh the lockfiles after changing `requirements.txt` (needs [uv](https://docs.astral.sh/uv/)):
  `uv pip compile --python-version 3.12 --generate-hashes --no-header requirements.txt -o requirements.lock`
  `uv pip compile --python-version 3.12 --generate-hashes --no-header requirements-dev.txt -o requirements-dev.lock`
- GitHub Actions (`.github/workflows/ci.yml`) runs on every push and pull request, and weekly: backend tests, Flutter analyze and tests, `pip-audit` on the lockfiles, and Semgrep. Dependabot (`.github/dependabot.yml`) opens weekly update pull requests.
- Images: uploads are resized to at most 1600 px and saved as WebP, with a 320 px thumbnail (needs the `Pillow` package: run `pip install -r requirements.txt` after pulling). PDFs are stored as they are.

## الأمان
- فحص ذاتي: `python -m app.security_check` (أو `--url http://localhost:8000`)، تقرير عربي وتقدير A-F.
- متغيرات جديدة: `RATE_LIMIT_AUTH_PER_MIN` (20)، `RATE_LIMIT_UPLOAD_PER_MIN` (30)، `TRUST_PROXY` (false).
- خطوات الطوارئ وتغيير المفاتيح: [SECURITY.md](SECURITY.md).
