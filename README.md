# Faculty Consultation Scheduler

A Flutter web client and Express REST API for requesting and managing faculty
consultations. MySQL is the system of record; the client labels its sample
preview data and never saves changes while the API is unavailable.

## Requirements

- Flutter 3.13 or newer with Dart
- Node.js 20 or newer
- MySQL 8.0

## MySQL setup

Start the MySQL service using an account with permission to manage services,
then initialize the schema from the repository root:

```powershell
cmd /c "mysql -u root -p < backend\schema.sql"
```

Create a least-privilege application account in MySQL, replacing the example
password with a locally generated secret:

```sql
CREATE USER 'faculty_scheduler'@'localhost' IDENTIFIED BY 'replace-locally';
GRANT SELECT, INSERT, UPDATE, DELETE
  ON faculty_consultation_scheduler.* TO 'faculty_scheduler'@'localhost';
```

Copy `backend\.env.example` to `backend\.env`, then set the MySQL connection
values and a random `JWT_SECRET` of at least 32 characters. Keep `.env` private;
it is excluded from version control. The schema does not provision faculty or
staff accounts: register an account through the app, then have an authorized
database administrator assign the required role.

## Run locally

In one PowerShell terminal:

```powershell
Set-Location backend
npm install
npm start
```

In another terminal at the repository root:

```powershell
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 5000 `
  --dart-define=API_BASE_URL=http://localhost:3000/api
```

Open `http://localhost:5000`. Register a student account to request an
available slot. Faculty accounts can publish availability; faculty access
must be assigned by an administrator. The API health indicator confirms
whether the MySQL-backed service is reachable. When it is offline, the client
shows clearly labeled, read-only preview records.

## Run on an Android Studio emulator

Start MySQL in XAMPP and the API as above. Open the repository root in Android
Studio, start an Android Virtual Device, then run the Flutter app with this
additional Dart define:

```text
API_BASE_URL=http://10.0.2.2:3000/api
```

`10.0.2.2` is the Android emulator's route to the host computer. Local HTTP
traffic is permitted for Android debug builds only; release builds should use
an HTTPS API. For a physical device, use the computer's LAN IP and allow the
API port through the local firewall.

Production deployments must serve the API over HTTPS, restrict CORS to the
deployed client origin, store secrets in protected deployment configuration,
and operate a reminder worker for queued reminders. The app keeps its
short-lived bearer token in memory and discards it on sign-out or reload.

## Features

- Student registration and sign-in with hashed passwords and short-lived JWTs.
- Role-gated faculty slot publishing and student appointment requests.
- Transactional booking with overlap checks and conflict responses.
- Cancellation, wait-list promotion, and reminder queue records.
- Parameterized SQL, request validation, bounded result lists, security
  headers, and rate-limited authentication endpoints.
- Weekly milestone views for Weeks 13–18 and separate weekly evidence
  documents under `docs\weeks`.

Reminder rows are queued in MySQL; email/SMS delivery and an automated worker
are not included. Functional UI/API tests run without MySQL, but live database
integration, UAT, performance measurements, deployment rehearsal, and the
technical defense still require the local database and project team.

## Validation

```powershell
flutter analyze
flutter test
Set-Location backend
npm test
```

Weekly DOCX reports can be regenerated after capturing the matching screenshots:

```powershell
python tools\generate_weekly_docs.py
```

The generator refreshes the Week 13–18 DOCX reports and creates
`docs\weeks\weekly-docs-source-evidence.zip`, containing detailed reports,
verification inputs and outcomes, code excerpts, screenshots, and curated source
files. Source files are copied from the current integrated project; they are not
historical snapshots from each original week. The archive does not include local
secrets or demo-account passwords.
