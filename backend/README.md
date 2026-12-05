# Tervina Care API

FastAPI + MySQL 8 backend for the Tervina Care app. This page explains what it does. Setup and deployment are not documented here.

## Who can do what

| Who | Can |
|---|---|
| Guest | Browse categories and services |
| Customer | Register and sign in (phone + password), place a request, follow it, accept or decline a quote, manage saved addresses, upload files, read notifications |
| Staff | See requests. With permission: change status (quote, confirm, on the way, done), cancel, handle refunds, delete (soft delete), view customers and their history, edit services and prices |
| Super admin | Everything, plus create, edit, disable and delete staff and set each person's permissions |

Request flow: `new -> quoted -> confirmed -> on_way -> done`, with side exits `declined` (customer) and `cancelled` (staff).
Every action is written to a request event log. Permissions are checked on the server on every call.

## Staff sign-in

Username and password, then a one-time code (authenticator app). The admin session lasts 48 hours.

## Permissions

`orders`, `change_status`, `cancel`, `returns`, `delete`, `customers`, `services`, `users`. The super admin has all of them.
Only a super admin can grant `users` or edit someone who has it.

## Customers and addresses

A customer is a phone number and name. Saved addresses (with map pin, floor and apartment) prefill the next request.
The address text from the map pin comes from a reverse-geocoding service.

## Files

Customers can attach up to 5 files (JPG, PNG, WEBP, PDF) per request. The server checks the real file type from the bytes.
Images are resized and converted to WebP with a thumbnail. Files are encrypted on disk and are only reachable through short-lived links
(5 minutes) issued to the owner or to staff.

## Notifications

Status changes and quotes create notifications for the customer, and new requests create them for staff. The app checks for new ones periodically.

## Admin dashboard

Order counts by status, revenue and response-time figures for a day, week or month.

## Security

- Passwords hashed with Argon2. Accounts lock after repeated wrong passwords. Per-IP rate limits on sign-in, registration and uploads.
- Standard security headers on every response. Secrets are read from environment settings and are never committed.
- Startup checks refuse weak or unsafe settings in production.
- A built-in self-check command produces a graded report (A to F); see `SECURITY.md` for incident guidance.
- Dependencies are pinned with hashes, scanned in CI, and kept current by Dependabot.

## Backups

`scripts/backup.py` writes one archive holding the database dump, the uploads and `FILES_KEY`, checks every
checksum in it, and can copy it off the box with rsync. `FILES_KEY` travels with the archive because without
it the uploads inside cannot be opened.

```
# nightly at 2:30, with a copy that leaves the box
30 2 * * * cd /opt/tervina/app/backend && .venv/bin/python scripts/backup.py backup \
    --out /var/backups/tervina --offsite backup@other-host:/srv/tervina-backups --require-offsite
```

`python scripts/backup.py verify --from ARCHIVE` recomputes the checksums, and `restore` puts the database,
the uploads and the key back (see `--help`). Restore one archive somewhere harmless every few months: a
backup nobody has restored is only a guess.

## Folders

```
app/       API code (routers, models, security, helpers)
sql/       database schema and numbered migrations
scripts/   maintenance scripts
tests/     automated tests covering the whole request flow
```
