# LifeSync Part 1 setup and verification

For the local AI backend without Cloud Functions billing, start with [Smart assistant setup](smart_assistant.md). Keep the standalone server’s local .env outside the functions folder when deploying to Firebase.

## Confirm the Firebase project before deploying

The checked-in Android, iOS and web clients point to `lifesync-bc39f`.
The local untracked `.firebaserc` observed during development instead mapped
the alias `lifesync-bc39f` to `library-5a1d7`. Resolve that collision first.
Use `firebase projects:list` and `firebase use --add` to select the actual
LifeSync project and give it the distinct alias `lifesync-part1`. Verify
the resulting mapping in `.firebaserc` before running commands below.

Confirm email/password sign-in, a default Firestore database, Firebase Cloud
Messaging, billing for Cloud Functions and Node 22 support in the target project.
Review the deployed rules and merge any other required collections into
`firestore.rules` before publishing. Deploying rules replaces the current set.
Keep the device registry and delivery receipts inaccessible to clients.

## Gemini and Firebase Functions

Create a key in [Google AI Studio](https://aistudio.google.com/apikey).
Paste it only at the Firebase CLI secret prompt. Keep it out of Dart, Git,
build flags, logs and chat. Install the server dependencies from the lockfile.

```sh
npm ci --prefix functions
firebase functions:secrets:set GEMINI_API_KEY --project lifesync-part1
firebase deploy --only firestore:rules --project lifesync-part1
firebase deploy --only functions:lifesyncAssistant,functions:lifesyncOutfit,functions:lifesyncDetect,functions:reminderDevice,functions:importantTask --project lifesync-part1
```

The callable region is us-central1. Redeploy AI functions after rotating the
[secret](https://firebase.google.com/docs/functions/config-env).
The default model is [Gemini 3.1 Flash-Lite](https://ai.google.dev/gemini-api/docs/models/gemini-3.1-flash-lite).
The server selects the multimodal model in `functions/style_ai.js`.
[Free-tier terms and quotas](https://ai.google.dev/gemini-api/docs/pricing)
depend on project eligibility. Review data-use terms before processing personal
photos or financial activity. Set billing alerts and project quotas before rollout.

Chat shares the last six successful turns, the profile name, task and event
summaries, clothing, outfits, lost items and recent destination
labels with Gemini. It omits email, GPS coordinates and photos. History lives
in the current session. The wardrobe action asks for consent and sends resized
clothing photos and metadata. Creative mode uses the selected item alone.
It displays an outfit board with swatches and styling details. No synthetic
photograph is produced. The wardrobe request limit is 300 items and up to 12
photos for visual matching. The current model uses a separate request for each look.

For the separate financial ledger, SMS, Gmail and opt-in financial insights, see [Part 2 setup](part2_finance.md).

## Data and notifications

- Existing schema v2 and one saved profile per UID remain at
  `users/{uid}/appData/snapshot`. The existing `clothingImages` subcollection
  stores image chunks. Optional writerSession and writerDevice fields identify
  local writes. No migration is required. Concurrent snapshot edits can still
  overwrite one another. Large image changes may need multiple write batches.
- `reminderDevices/{tokenHash}` stores a UID and FCM token through the callable.
  A deliveries subcollection records event IDs for duplicate suppression.
  The high-priority task trigger sends a generic alert to other registered
  devices. A closed device refreshes local schedules on the next app launch.
- Mobile users can accept the one-time prompt or enable notifications in
  Profile and device settings. The app schedules the next 60 local alerts,
  refreshing after data changes and resume. Task alerts fire an hour before,
  at the deadline and an hour after if still incomplete. Event alerts fire
  15 minutes before and at the start. Planned outfits use 8 am local time.
  Android uses inexact alarms, so delivery can be delayed by the OS.
  The web app has an in-app reminder center only.
- For iOS, open Runner in Xcode, select the signing team, enable Push
  Notifications and configure an APNs key in Firebase Cloud Messaging.
  Verify the signing profile and entitlement for distribution. See
  [Firebase's Flutter client setup](https://firebase.google.com/docs/cloud-messaging/flutter/client).
  For Android install the Android SDK and use a Play Services device.
  Configure the production signing key before distributing a release.

## Verification

```sh
flutter pub get
flutter analyze
flutter test
flutter build web
firebase emulators:exec --only auth,firestore --project demo-lifesync 'GCLOUD_PROJECT=demo-lifesync node --test functions/*.test.js'
```

The emulator suite calls the handlers with test identities, real local Firestore
and simulated Gemini and FCM transports. No production writes are required.

Before release, verify live responses for travel and outfit follow-ups, then
test wardrobe matching and creative styling with a real garment photo.
On both phones test first launch, denial, relaunch, enabling from settings,
sign-out, task edits and completion, actual delivery with the app closed,
and cross-device high-priority pushes. Verify the saved name after restarting.
Use separate test accounts to check isolation.

## Weather, location, maps, and routes

- Weather uses Open-Meteo and requires no API key.
- Location uses the geolocation service and requests permission only when the
  user explicitly loads weather or starts travel.
- Routes use the public OSRM demonstration endpoint and OpenStreetMap tiles.
  For production traffic, use a licensed routing/map provider and host review
  the provider's usage and tile policies.
- Chrome/Flutter Web foreground tracking is not background tracking.
  Android background location is not implemented by this web-ready foundation.
