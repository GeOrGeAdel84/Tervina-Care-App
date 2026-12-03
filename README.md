# Tervena Home Care — تيرفينا للرعاية الطبية

تطبيق خدمات صحية وتمريض منزلي (الزيتون، القاهرة). Flutter + FastAPI.

Home healthcare and private nursing app (El-Zeitoun, Cairo). Flutter patient app + FastAPI backend.

## Structure

```
app/          Flutter patient app (Arabic first, RTL, English toggle, dark mode)
api/          Old phase-0 FastAPI skeleton (superseded by backend/)
backend/      Phase 2 backend: FastAPI + MySQL 8, see backend/README.md
screenshots/  Rendered screenshots of every screen (light + dark home)
```

## Branding — كل الهوية في ملف واحد

`app/lib/config/brand.dart` — the name (Arabic + English), tagline, phones,
address, coverage and all colours. Change this one file and the whole app follows.

## Run the app — تشغيل التطبيق

1. Install Flutter (stable) and Android Studio, or VS Code with the Flutter extension.
2. ```
   cd app
   flutter pub get
   flutter run
   ```
3. Screenshots regenerate with: `flutter test --update-goldens test/screens_test.dart`

The app runs on mock data (`MockCareRepository`) behind a repository
interface. `ApiCareRepository` is the stub that will talk to the backend;
swapping it in is a one-line change in `main.dart`.

## Run the API — تشغيل السيرفر

1. Install Python 3.12+ (and MySQL, or XAMPP on Windows).
2. ```
   cd api
   pip install -r requirements.txt
   uvicorn app.main:app --reload
   ```
3. Docs at http://127.0.0.1:8000/docs

Defaults to SQLite for zero-setup local runs. For MySQL:

```
set DATABASE_URL=mysql+pymysql://user:password@localhost:3306/tervena
```

Endpoints: categories, services, auth (request/verify code), requests
(create, list by phone, detail), quote respond (accept/decline).
Seeds the five real services on first run.

## Notes

- Login code is a dev stub (`1234`) until the SMS/WhatsApp provider is chosen.
- Location pin and photo upload are UI placeholders until maps and storage land.
- Safety line shown in-app: the app organises medical service requests and
  gives no automated diagnosis; emergencies call 123.

## Phase 2 backend and the app

See `backend/README.md`. The app runs in demo mode by default; real mode: `--dart-define=API_MODE=real` (default server https://prod.esmartsoft.net; for a local backend add `--dart-define=API_BASE_URL=http://localhost:8000`).
