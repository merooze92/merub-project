# LifeSync

LifeSync is a personal organizer built with Flutter. The app currently includes a
dashboard, task manager, wardrobe and outfit planner, budget tracker, lost and
found tracker, and a profile screen.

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

- Tasks, wardrobe items and outfits, budget entries, lost/found records, and the
  local profile are persisted on the current device using `shared_preferences`.
- Data is not synced between devices and is not backed up to a server.
- Guests can open the dashboard and browse all feature screens. Creating,
  editing, or deleting data, and saving profile changes, requires an account.
- Guest mode shows the app layout and empty states without exposing saved user
  records.
- Until Firebase is configured, sign-in, account creation, sign-out, and
  password reset cannot complete; guests can still explore the app.
- The sign-in screen validates login and sign-up input, but no password is
  stored or sent while Firebase is unconfigured.
- Local preferences are device-local and not encrypted; do not put passwords,
  payment credentials, or other secrets in the profile or app records.
- The authentication and data-store interfaces are in `lib/services/`; model
  serialization is in `lib/models/`.

See [docs/firebase_setup.md](docs/firebase_setup.md) for the Firebase integration
handoff and `config/firebase.example.json` for the environment configuration
shape. No Firebase values are configured in this repository.

## Checks

```sh
flutter analyze
flutter test
```
