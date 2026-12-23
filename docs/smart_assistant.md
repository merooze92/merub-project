# LifeSync smart assistant

## Hosted AI on Render

1. Connect the LifeSync GitHub repository to [Render Blueprints](https://dashboard.render.com/blueprints).
   Select the branch with `render.yaml`. Review the Free plan before creating the service.
2. Enter GEMINI_API_KEY in the Render secret prompt. Keep `functions/ai.env.example` empty.
   The service binds to Render's port and accepts the LifeSync web origin.
3. Copy the public HTTPS URL from your own Render service. Check that its /health path
   returns `{"ready":true}`. This checks configuration only.
4. Run `bash tool/host_ai.sh https://YOUR-SERVICE.onrender.com` from the project root,
   replacing the example with your own URL. The script checks readiness and CORS, builds
   the frontend and deploys Firebase Hosting only. Use only a service you control because
   requests include a Firebase ID token. Native builds also need the same LIFESYNC_AI_URL flag.
5. Sign in on the live site and test a chat request. [Free services](https://render.com/docs/free)
   can sleep after inactivity. A cold start can require retrying the first request.
   This service covers chat, detection and outfits. Finance and push use separate callables.

## Local setup without Cloud Functions billing

Use Node 22.9 or later and the existing Firebase Auth and Firestore project.
From the repository root run the following once.

```sh
npm ci --prefix functions
cp -n functions/ai.env.example functions/.env
chmod 600 functions/.env
```

Set `GEMINI_API_KEY` only in the ignored `functions/.env`. Create a key in
[AI Studio](https://aistudio.google.com/apikey) on a free-tier project without
billing. Restart the server after editing. Keep provider credentials out of
Flutter, screenshots, logs, Git and chat. The server expects
`GCLOUD_PROJECT=lifesync-bc39f`. Do not use a Firebase CLI alias to infer this
value. Firebase sign-in and the owner rules in firestore.rules are required.

```sh
npm --prefix functions run check:ai
npm --prefix functions run ai
```

In a second terminal run the app and sign in.

```sh
flutter run -d chrome --dart-define=LIFESYNC_AI_URL=http://127.0.0.1:8787
```

For physical devices use a trusted HTTPS reverse proxy to the server. For a
hosted browser also set AI_WEB_ORIGIN to the exact HTTPS origin without a
trailing slash. Keep the server on loopback behind the proxy. Limit request
sizes, rate limit at the edge and disable request body and authorization
logging. The server has a per-process limit of 12 requests per minute per
UID. It verifies ID tokens and queries Firestore under that user's rules.
The URL build flag selects the three lifestyle AI routes only. Without it
the app uses Firebase callable functions in us-central1. See
[Firebase setup](firebase_setup.md) for the existing optional deployment,
cross-device push and mobile requirements. Move standalone .env out of
functions before using Firebase deployment or emulator commands that load
Functions. Firebase uses Secret Manager and reserves GCLOUD_PROJECT.

## Data and quotas

- POST lifesyncAssistant uses a question, up to six recent turn pairs,
  profile name and activity summaries. History is session-only.
- POST lifesyncDetect accepts a base64 JPEG, WebP or PNG up to 10 MiB.
  AI receives a resized JPEG. The original stays in the existing
  clothingImages subcollection when saved. Disable auto-fill before upload
  for manual entry. Check visual estimates, especially fabric and season.
- POST lifesyncOutfit accepts an owned item ID, creative flag, optional
  occasion and weather. It uses the anchor photo and up to 11 other wardrobe
  photos for owned styling, plus inventory metadata for up to 300 pieces.
  Creative styling uses the anchor photo and returns a separate color board.
- [Gemini 3.1 Flash-Lite](https://ai.google.dev/gemini-api/docs/pricing)
  handles text and photos. Optionally set ENABLE_GROQ=true and GROQ_API_KEY
  from a free [Groq account](https://console.groq.com/docs/rate-limits).
  [Groq vision](https://console.groq.com/docs/vision) uses qwen/qwen3.8-27b
  with one image plus text. This sends request context to a second provider
  on quota, timeout or availability errors, or when Gemini is unconfigured.
  Financial insights stay Gemini-only. Review provider data-use terms before
  sharing photos or private notes. Eligibility, quotas and supported regions
  vary. The server cannot determine a key's billing plan.
- For a live visual check use only garment photos you have permission to
  share. This command sends each photo for detection, then runs both outfit
  modes around the first piece without writing an account. Each request
  consumes provider quota. Compare the output to the actual garments.

```sh
npm --prefix functions run check:ai -- /path/to/kurta.jpg /path/to/trousers.jpg
```

## Notification behavior

Profile → Notification settings controls categories, quiet hours, optional
AI wording, preferences and minimum suggestion interval. Weather uses
[Open-Meteo](https://open-meteo.com/en/pricing) under its noncommercial
free terms, with location permission. AI receives conditions, not coordinates
from the weather service. Schedule and outfit suggestions can work without
an AI key. Plans indicate intended outfits, not confirmed wear.

The app creates suggestions on launch, resume, data changes and while running.
Closed mobile apps rely on previously scheduled local alerts. Web uses the
in-app center. Inexact OS delivery may be delayed. Saved times reflect the
planned schedule, not confirmation from the OS. Quiet hours suppress
time-specific alerts and defer overdue reminders. Up to 60 upcoming alerts
and 120 history records are stored alongside optional clothing attributes
and notification preferences in users/{uid}/appData/snapshot. Existing
records use defaults. No migration is needed. Dismissal keeps a record for
repeat suppression. Finance alerts have their own ledger and read status.

For device verification, deny notifications, relaunch, enable from settings,
then edit and complete a task across quiet hours. Check the scheduled alerts
after reopening and verify the action destinations on both Android and iOS.
Sign out and use another account to verify separation. Test with a real
garment photo, edit the result and reopen the wardrobe after login.
