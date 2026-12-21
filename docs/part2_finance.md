# LifeSync Part 2 — Finance delivery and setup

## What changed

Budget & Expenses remains in its existing navigation position. Create a wallet
with an opening amount, then add income, expenses and transfers. Tap a wallet
to see its history and manage its alerts. Profile → Financial integrations &
permissions provides import settings, account monitoring, Gmail consent and
the latest 100 audit events. The bell on Budget shows financial notices.

The dashboard displays the combined balance, independent wallet cards, current
calendar month progress, six months of income and spending, account breakdowns,
search and editable records. Transfers move value between two selected wallets
without inflating income or expenses. The general AI chat no longer receives
spending fields automatically. The Budget AI button sends six months of grouped
amounts, account numbers assigned for display, types, balances and the monthly
limit. It excludes notes, account names, raw messages, references and transfer
amounts from spending. Gemini has no payment or ledger write capability.

## Deployment order

**Check the project mapping before touching live data.** The local alias
`lifesync-bc39f` pointed to `library-5a1d7` during implementation. Follow the
[Part 1 instructions](firebase_setup.md) to establish a verified, distinct
`lifesync-part1` alias for the actual LifeSync Firebase project. Keep that
same project for both parts. Verify the target, billing, Node 22 runtime,
Firestore rules and signing configuration. Back up the snapshot collection
before rollout. No production changes were made during development.

1. Install dependencies with `flutter pub get` and `npm ci --prefix functions`.
2. Merge and review any existing rules outside this repository. Deploying
   rules replaces the previously published rules. Protect the new collections
   before enabling finance. Confirm Part 1 FCM registration and secret setup.
3. Deploy these functions before distributing the app. Include the updated
   general assistant to stop sending legacy spending fields.

```sh
firebase deploy --only firestore:rules --project lifesync-part1
firebase deploy --only functions:financeCommand,functions:financeNotice,functions:financeInsights,functions:lifesyncAssistant --project lifesync-part1
```

4. Configure the optional Gmail endpoints below. Leave the restricted SMS
   build disabled unless approval and applicable consent requirements are met.
5. Test on a staging project with synthetic records and fresh accounts before
   enabling production imports. Retire older app versions that write the old
   snapshot budget list. Changes on those clients after migration do not
   update the new ledger.

## Data model and APIs

- `financeCommand` authenticates the caller. Actions are init, account, cycle,
  archive, auto, post, import, approve, edit, void and read. The backend
  validates amounts, dates, references, account membership and record versions.
  A Firestore transaction serializes balance deltas, history, audit entries
  and notices. Money is stored in integer PKR paisa. The client cannot write
  the ledger directly.
- `users/{uid}/finance/ledger` holds accounts, configuration and the current
  revision. Its entries, alerts and audit subcollections are owner-readable.
  The references subcollection is server-only. The first initialization copies
  legacy entries to Previous records once and leaves the source unchanged.
  The original monthly limit remains in the Part 1 snapshot. Older entries
  are rounded to paisa. Account removal archives an empty wallet. Restore
  archived accounts before adjusting their history. Voiding an entry reverses
  the posting and retains evidence. It does not erase the audit record.
- `financeNotice` reacts to alert creation. In-app alerts show the remaining
  amount and percentage. FCM uses generic lock-screen text and the Part 1
  device registry. System notifications require the original reminders switch
  and device permission. Account monitoring controls threshold and large
  expense notices. Routine transaction history remains available.
- The initial baseline is the opening balance or first positive funding.
  Funding above the old baseline or recovery from nonpositive funds starts
  another cycle. Use Start cycle at current balance after smaller top-ups.
  Default crossings are 50%, 40% and 20%. Each level fires once per cycle.
  Spending at least 30% of the cycle baseline in one expense triggers a
  rule-based large expense alert. AI commentary is requested separately.
- `financeInsights` uses the existing GEMINI_API_KEY and Gemini model settings.
  It summarizes the selected month and previous five months from posted rows.
  Review suggestions against the ledger. The app does not initiate payments.

## Imports and privacy

Automatic posting starts off. Turning it on permits clear, referenced matches
with compatible direction and category to post. Known incoming sources can
create a separate wallet. Supported names include EasyPaisa, JazzCash, HBL,
UBL, Meezan, Bank Alfalah, MCB and Allied Bank. Use exact bank names.
Uncertain records go to Needs review. Select both accounts for transfers and
ATM withdrawals, or change the direction for a payment to someone else.
Discard a second alert for a transfer already recorded under another reference.
The backend deduplicates stable source IDs and normalized references across
channels per user. If two institutions reuse the same reference, verify the
second transaction independently and enter it manually if distinct. Records
with different references or no reference still require human reconciliation.
Imports are evidence supplied by the user or issuer. They cannot verify a bank
balance independently. The parser is conservative and can miss formats.

### SMS and CSV

Standard Android builds support explicitly shared text and paste. iOS and web
support paste, manual entry and CSV. No general inbox access is requested on
these builds. Never supply passwords, security codes or private message threads.

The optional Android release overlay requests only READ_SMS after the user
enables checking and chooses one institution sender ID or short code.
[Google Play policy](https://support.google.com/googleplay/android-developer/answer/10208820)
requires eligibility and approval for this restricted use. Only after approval
and legal review, the Android release build can use the Gradle property
`lifesyncApprovedSms=true`. Keep it absent from ordinary releases. The device
must also permit the restricted permission. The app queries matching new
messages while foregrounded, approximately once a minute, and catches up from
the saved cursor. It applies sender, amount-marker, transaction-word and
security-message exclusions at the Android provider, then parses locally.
It transmits structured fields and a deduplication digest. It does not upload
inbox contents. Filtering is heuristic and cannot guarantee every issuer uses
recognizable OTP wording. Disable detection and revoke SMS in Android settings
if the sender mixes alerts with sensitive material. There is no background SMS
receiver. This native path still needs approved-device verification.

CSV accepts UTF-8, up to 100 data rows and 500 KB per import. Amounts are
positive decimals. Use Income, Expense or Transfer. Use confirmed as the final
status. Failed, pending, declined and reversed rows are skipped. Rows are
processed separately. Retrying the same file preserves stable row IDs.

```csv
date,account,type,amount,category,reference,status
2026-12-01,EasyPaisa,Income,10000.00,Salary,DEMO1001,confirmed
2026-12-02,EasyPaisa,Expense,2000.00,Bills,DEMO1002,confirmed
```

### Gmail

1. Enable the Gmail API and configure a web OAuth client and consent screen.
   Use the [Google web server OAuth flow](https://developers.google.com/identity/protocols/oauth2/web-server).
   The [gmail.readonly scope](https://developers.google.com/workspace/gmail/api/auth/scopes)
   is mailbox-wide and restricted. Complete Google verification and the
   applicable security assessment before distributing server-side access.
2. Add FINANCE_GOOGLE_ID and FINANCE_REDIRECT to the ignored functions/.env.
   Use the actual HTTPS URL of financeOAuth and register the identical redirect
   URI in Google Cloud. The default region is us-central1. Do not put any
   secret in Flutter, a URL, a checked-in file or the OAuth client ID.
3. Set the OAuth client secret at the secret prompt. Generate a unique 32-byte
   base64 encryption key directly into Secret Manager. Keep it stable. Replacing
   it without migrating stored tokens will prevent decryption and revocation.

```sh
firebase functions:secrets:set FINANCE_GOOGLE_SECRET --project lifesync-part1
openssl rand -base64 32 | firebase functions:secrets:set FINANCE_TOKEN_KEY --data-file - --project lifesync-part1
firebase deploy --only functions:financeMailbox,functions:financeOAuth,functions:financeMailSync --project lifesync-part1
```

4. Create a Gmail label named LifeSyncFinance and filter only the institution's
   transaction alerts into it. In Financial integrations choose Connect Gmail,
   provide the exact sender, finish Google consent and confirm the connected
   address. The app supports one connected mailbox and sender per LifeSync
   account. Enable browser pop-ups for the consent window if needed.
5. financeMailbox manages connection, sync, pause, enable and disconnect.
   financeOAuth consumes a one-use state valid for ten minutes. financeMailSync
   polls every 15 minutes through Cloud Scheduler. Sync now runs the same query.
   The sender, label, time window and subject are checked before fetching
   matched messages. Plain text is supported. HTML-only messages are skipped.
   Missing sender authentication evidence forces review. Pausing stops sync.
   Disconnect revokes the token and deletes connection data. Existing financial
   entries remain available for correction or removal.
6. Server-only financeMail documents store the encrypted refresh token, sender
   and cursor. financeConsent stores short-lived OAuth state metadata. Set a
   cleanup policy for abandoned state records. The ledger exposes connection
   status and email to its owner. Firestore may cache records on signed-in
   devices. Use device protection and review retention before rollout.

## Verification

```sh
flutter analyze
flutter test
flutter build web
firebase emulators:exec --project demo-lifesync --only auth,firestore 'GCLOUD_PROJECT=demo-lifesync node --test functions/*.test.js'
```

35 Flutter tests and 17 backend tests passed, including the Part 1 suite.
Static analysis was clean and the web release compiled. Tests used isolated
Firebase emulators, synthetic financial records and simulated Google and FCM
responses. The Auth emulator confirmed that the owner could read their ledger,
could not write it directly and could not read another user's ledger or
server-only mail data. Tests covered account navigation at 360 pixels, manual
entries, legacy import, corrections, concurrent duplicate events, transfers,
thresholds, custom levels, SMS and CSV parsing, Gmail authorization and
revocation logic, sender filtering and AI aggregation.

Android SDK and full Xcode were unavailable. Device permissions, Android
sharing and restricted queries, native builds, live OAuth, scheduled delivery,
Gemini output quality and real push delivery remain unverified. Test the native
flows with synthetic alerts only. Never use real transfers for acceptance tests.

## Part 2 file inventory

Created

- android/app/src/approvedSms/AndroidManifest.xml
- docs/part2_finance.md
- functions/finance.js
- functions/finance_mail.js
- functions/finance.test.js
- lib/screens/finance_settings.dart
- lib/services/finance_import.dart
- lib/services/finance_service.dart
- test/services/finance_test.dart

Modified

- README.md and docs/firebase_setup.md
- android/app/build.gradle.kts
- android/app/src/main/AndroidManifest.xml
- android/app/src/main/kotlin/com/merub/lifesync/MainActivity.kt
- firebase.json, firestore.rules and functions/index.js
- lib/main.dart and lib/models/life_sync_models.dart
- lib/screens/ai_assistant_screen.dart, budget_screen.dart, dashboard_screen.dart and profile_screen.dart
- lib/state/app_controller.dart
- pubspec.yaml and pubspec.lock
- test/screens/feature_screens_test.dart
- Flutter regenerated the tracked .dart_tool/package_config.json, .dart_tool/package_graph.json and .dart_tool/dartpad/web_plugin_registrant.dart.
