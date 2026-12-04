# Tervena Home Care

Home healthcare and private nursing app. A Flutter mobile app for customers and staff, and a FastAPI backend with a MySQL database.

تطبيق خدمات صحية وتمريض منزلي: تطبيق موبايل للعملاء والموظفين، وسيرفر يدير الطلبات.

## What the program does

**Customers** can browse the service catalog (nursing, lab tests at home, physiotherapy and more), see prices, register with phone and password, save delivery addresses with a map pin, send a request with photos or a prescription, follow its status, accept or decline a quote, and receive notifications.

**Staff** sign in with username, password and a one-time code. They see incoming requests, send a quote or confirm with a price, move a request through its stages (new, quoted, confirmed, on the way, done), cancel or refund, and view customers and their order history. Each staff member only sees and does what their permissions allow.

**The super admin** creates staff accounts and sets each person's permissions, and manages the service catalog and prices.

The app is Arabic first with an English toggle, right-to-left layout and dark mode. It also has a demo mode with sample data and no server.

## How it is built

```
app/          Flutter app (customer and staff screens in one app)
backend/      FastAPI API, MySQL schema and migrations, tests
api/          Early prototype, superseded by backend/
docs/         Architecture diagram (docs/ARCHITECTURE.md)
screenshots/  Screens of the app
```

- Uploaded files are encrypted on the server and served through short-lived links.
- Sign-in has per-account lockout and per-IP rate limits; the API sets standard security headers.
- Branding (name, colors, contact details) lives in one file: `app/lib/config/brand.dart`.

## Build settings for the app

The app is built in one of two modes, chosen when building:

- Demo mode (default): sample data, no server needed.
- Real mode: `--dart-define=API_MODE=real --dart-define=API_BASE_URL=<your server address>`

On Windows, `build_tervina_apk.bat` runs the real-mode build and names each APK
`GA_Tervina_v<N>.apk` next to `app-release.apk`. The number counts up from a small
counter file (`tervina_apk_version.txt`) in the user folder, starting at v4.

Push notifications (Android, Firebase Cloud Messaging) are off unless the build passes all five values:

```
--dart-define=PUSH_ENABLED=true
--dart-define=FIREBASE_API_KEY=<apiKey>
--dart-define=FIREBASE_APP_ID=<app id, starts with 1:>
--dart-define=FIREBASE_SENDER_ID=<project number>
--dart-define=FIREBASE_PROJECT_ID=<project id>
```

`google-services.json` is not needed: the Firebase values are passed at build time.
On the server, push stays silent until `FCM_SERVICE_ACCOUNT_FILE` and `FCM_PROJECT_ID` are set in `.env`.

Deployment and server setup are not documented in this repository.
