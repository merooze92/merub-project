# Firebase integration handoff

The project now includes generated Firebase client configuration and Firebase
Authentication/Firestore adapters. Deploy-time credentials and secrets still
depend on the target Firebase project.

Firebase is **not configured or connected** in this repository. There are no
Firebase project IDs, generated Firebase options, service-account keys, or
Firestore security rules checked in.

Guests can open the dashboard and browse every screen. Data-changing actions
require an authenticated user and offer sign-in, sign-up, or a return to
browsing. Until a Firebase-backed `AuthService` is configured, account actions
intentionally fail with a configuration message.

## Configure a Firebase project

1. Create a Firebase project and register the Android, iOS, and/or web
   applications using their final application identifiers and domains.
2. Install the Firebase CLI and FlutterFire CLI in your development
   environment, then run `flutterfire configure` from this project.
3. Add `firebase_core`, `firebase_auth`, and `cloud_firestore` through `flutter
   pub add` only when the Firebase project is ready.
4. Copy `config/firebase.example.json` to `config/firebase.local.json` and fill
   the Firebase client configuration values, or use the generated FlutterFire
   options file. `firebase.local.json` is ignored by Git. The compile-time
   values are available through `FirebaseEnvironment` and can be supplied with
   `--dart-define-from-file=config/firebase.local.json`.
5. Initialize Firebase with the generated/platform-specific options before the
   app controller is loaded. Treat Firebase client configuration as
   environment-specific; never put service-account credentials or Admin SDK
   secrets in the Flutter app.
6. Implement a Firebase-backed `AuthService` and inject it in `lib/main.dart`
   in place of `UnconfiguredFirebaseAuthService`. Set `isConfigured` only after
   Firebase initialization succeeds. Map Firebase auth-state changes to
   `LifeSyncAuthUser`, and map Firebase Auth error codes to `AuthErrorCode`.
7. Implement sign-in, account creation, sign-out, and password reset with
   Firebase Auth. During account creation, set the Firebase Auth display name
   and create `users/{uid}` in Firestore with the `UserProfile` fields before
   reporting registration as complete. Handle profile-write failure explicitly;
   do not show a successful registration if the profile was not saved.
8. Firebase Auth's auth-state stream is the source of truth for restored
   sessions and logout. Authenticated users can access their app data; guests
   see the layout and empty states, not stored records.
9. Keep local preferences separate from authenticated data until a per-user
   Firestore/offline data strategy is implemented. Define UID ownership,
   migration, sign-out retention, and conflict behavior before syncing records.

## Suggested Firestore structure

Use the authenticated UID as the ownership boundary:

```text
users/{uid}                         profile document
users/{uid}/tasks/{taskId}
users/{uid}/clothing/{clothingId}
users/{uid}/outfits/{outfitId}
users/{uid}/budgetEntries/{entryId}
users/{uid}/lostFoundItems/{itemId}
```

The Dart models in `lib/models/life_sync_models.dart` provide JSON
serialization for these records. Keep IDs stable when syncing, store dates as
Firestore timestamps, and validate data both in the client and Firestore
security rules. Rules must restrict reads/writes to the authenticated owner;
do not deploy permissive test rules.

## Existing service boundary

- `AuthService` separates UI and state from Firebase Authentication. The current
  `UnconfiguredFirebaseAuthService` always reports that Firebase is missing; it
  never simulates a successful login. It includes a password-reset operation
  and typed auth error codes for a future Firebase adapter.
- `AuthScreen` contains sign-in, sign-up, and password-reset forms. Input is
  validated locally, but credentials are not stored and actions cannot succeed
  until the Firebase service is implemented and configured.
- The app listens to `AuthService.authStateChanges`. A restored account updates
  the user context; a null state opens guest mode. On stream errors, users can
  retry authentication or explicitly continue as a guest. Write actions remain
  gated until authentication is verified.
- `DataStore` is the persistence boundary used by `AppController`.
- `LocalDataStore` currently stores the versioned app snapshot on-device using
  `shared_preferences`. This is suitable for the current small personal data
  set, not a server database or a large offline cache.
- Before adding Firestore sync, replace or extend `DataStore` with
  per-collection CRUD/watch operations. Avoid uploading the full local snapshot
  for every edit; define ownership, offline conflict handling, deletion
  propagation, and migration behavior first.
- The current local snapshot is device-wide, not UID-scoped. Scope local
  persistence by authenticated UID or replace it with Firestore before enabling
  multiple accounts on one device; migrate legacy local data intentionally.

## Remaining Firebase-specific work

- Create/register the Firebase project and platform applications.
- Generate and supply environment-specific FlutterFire configuration.
- Add Firebase SDK dependencies and initialize Firebase.
- Implement Firebase Auth and Firestore-backed profile creation, map provider
  errors to `AuthErrorCode`, and inject the service.
- Add owner-scoped Firestore security rules and test them in the Firebase
  Emulator Suite.
- Decide local-to-cloud migration and sign-out data retention behavior.

## Gemini Cloud Function setup

1. Install the Firebase CLI and authenticate:
   `firebase login`
2. Select this project: `firebase use lifesync-bc39f`
3. Create the Gemini secret:
   `firebase functions:secrets:set GEMINI_API_KEY`
4. Install function dependencies:
   `cd functions && npm install`
5. Deploy the callable:
   `firebase deploy --only functions`
6. Open LifeSync as an authenticated user and use the AI tab.

The key remains in Firebase Functions Secret Manager. It is never added to
Flutter assets or `dart-define` values. The callable verifies authentication,
reads only `users/{uid}/appData/snapshot`, and rejects unauthenticated calls.

## Weather, location, maps, and routes

- Weather uses Open-Meteo and requires no API key.
- Location uses the geolocation service and requests permission only when the
  user explicitly loads weather or starts travel.
- Routes use the public OSRM demonstration endpoint and OpenStreetMap tiles.
  For production traffic, use a licensed routing/map provider and host review
  the provider's usage and tile policies.
- Chrome/Flutter Web foreground tracking is not background tracking.
  Android background location is not implemented by this web-ready foundation.

## Notification limitations

In-app notification settings and the notification data model are implemented.
Browser notifications and Firebase Cloud Messaging require a follow-up platform
implementation and explicit permission from the user. No notification is sent
without an actual application event.
