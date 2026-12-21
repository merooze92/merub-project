# LifeSync

LifeSync is a personal organizer built with Flutter. The app currently includes a
dashboard, task manager, wardrobe and outfit planner, budget tracker, lost and
found tracker, travel tracking, and Gemini chat, wardrobe styling and mobile reminders.

## Integrated and configured locally

- Firebase Authentication and Firestore-backed app snapshots.
- Open-Meteo weather and browser/app geolocation.
- OSRM public route calculation and OpenStreetMap map tiles.
- Authenticated Firebase callable functions for Gemini chat and photo analysis.
  The API key belongs in Secret Manager.
- Versioned snapshot models for tasks, wardrobe, outfits, budget entries,
  lost/found records, events, trips, notifications, and settings.

## Run locally

```sh
flutter pub get
flutter run -d chrome
```

Android and iOS platform projects are included. The Android application ID is
`com.merub.lifesync`; change it before publishing if you use a different
organization ID. Android builds require the Android SDK; iOS builds require
macOS with Xcode installed. Configure a private release keystore before
publishing Android builds; the generated release configuration uses the debug
signing key for local development.

## Current data and authentication behavior

- Authenticated app data is persisted to per-user Firestore documents.
- Guests can browse the app but account data remains unavailable.
- Local fallback storage is used only when no Firebase app is initialized,
  mainly for tests and local development.
- Guests can open the dashboard and browse all feature screens. Creating,
  editing, or deleting data, and saving profile changes, requires an account.
- Guest mode shows the app layout and empty states without exposing saved user
  records.
- Until Firebase is configured, sign-in and account-only actions cannot
  complete; guests can still explore the app.
- The sign-in screen validates login and sign-up input, but no password is
  stored or sent while Firebase is unconfigured.
- Local preferences are device-local and not encrypted; do not put passwords,
  payment credentials, or other secrets in the profile or app records.
- The authentication and data-store interfaces are in `lib/services/`; model
  serialization is in `lib/models/`.

See [Firebase setup](docs/firebase_setup.md) for the project alias warning,
Gemini secret, database rules, push configuration and integration tests.

See [Part 2 finance](docs/part2_finance.md) for ledger deployment, privacy, imports and finance tests.

## Checks

```sh
flutter analyze
flutter test
```
