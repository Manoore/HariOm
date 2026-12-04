# Divine App — Flutter mobile client

The Android and iOS app for HariOm. It covers every role: devotee, priest,
astrologer, shop owner and admin/super admin. It talks to the FastAPI
backend in `../backend` and mirrors the React app in `../frontend/src`.

| | |
|---|---|
| State | Riverpod 3 (`flutter_riverpod`) |
| Navigation | `go_router` with redirects based on the user's role |
| HTTP | `dio` with an auth interceptor that sends `Authorization: Bearer <Firebase ID token>` and refreshes the token once on a 401 |
| Auth | Firebase Auth: email/password, Google and phone OTP (`firebase_auth`, `google_sign_in`) |
| Push | FCM (`firebase_messaging`), plus `flutter_local_notifications` for alerts while the app is in the foreground |
| Payments | Razorpay (`razorpay_flutter`) |
| Video | 100ms (`hmssdk_flutter`) |
| i18n | The same 10 languages as the web app; `assets/i18n/*.json` are copies of `frontend/src/i18n/locales/*.json` |

## Running

```bash
cd mobile
flutter pub get
flutterfire configure            # once; see "Firebase setup"
flutter run --dart-define=API_BASE_URL=https://<your-backend-host>
```

The `--dart-define` values are:

| Name | Required | Purpose |
|---|---|---|
| `API_BASE_URL` | yes | Backend origin, e.g. `https://hariom-api.onrender.com`. Leave out `/api` and any trailing slash. Nothing is hard-coded: if this is missing, the app shows a setup message instead of starting. |
| `GOOGLE_SERVER_CLIENT_ID` | for Google sign-in on Android | The **Web** OAuth client ID from Firebase → Authentication → Google. `google_sign_in` 7 needs it to return an ID token that Firebase accepts. |
| `DEV_LOGIN` | no (debug only) | `true` adds **Local test accounts** to the login screen, to sign in as the backend's seeded priest, astrologer, shop owner and admin with their passwords from the backend `.env` (`DEMO_USER_PASSWORD`, `ADMIN_PASSWORD`). Ignored in release builds. |
| `DEV_DEMO_PASSWORD`, `DEV_ADMIN_PASSWORD` | no (debug only) | With `DEV_LOGIN`: the same two passwords, so tapping a test account signs straight in. Keep them in an untracked `dart_defines.json`, never in git. |

For a local backend on an Android emulator, use
`--dart-define=API_BASE_URL=http://10.0.2.2:8001`. Plain HTTP also needs
`android:usesCleartextTraffic="true"`, so add that only in a local debug
manifest.

You can also put the values in a file with
`--dart-define-from-file=dart_defines.json`. Files matching
`dart_defines*.json` are git-ignored.

## Firebase setup (config files are not committed)

`google-services.json`, `GoogleService-Info.plist` and
`lib/firebase_options.dart` are git-ignored, both here and in the root
`.gitignore`. Each developer and each CI job generates them:

1. Install the CLIs: `npm i -g firebase-tools`, then
   `dart pub global activate flutterfire_cli`, then `firebase login`.
2. In `mobile/`, run `flutterfire configure`. Pick the **same Firebase
   project as the web app** (the one in `REACT_APP_FIREBASE_PROJECT_ID`) so
   accounts are shared. Select the android and ios platforms.
   - The Android package (applicationId) is `com.divineapp.hariom`. It is permanent once uploaded to Google Play.
   - The iOS bundle id is `com.divineapp.hariom`.

   This writes `android/app/google-services.json` and
   `ios/Runner/GoogleService-Info.plist`. Do not commit them.
3. `main.dart` calls `Firebase.initializeApp()` without options, so the
   native config files are all it needs. The generated
   `lib/firebase_options.dart` is unused and ignored.
4. Android Gradle applies the Google Services plugin **only if**
   `google-services.json` exists (`android/app/build.gradle.kts`), so fresh
   clones and CI still build. If `flutterfire configure` adds its own
   `id("com.google.gms.google-services")` lines, keep just one of the two.
5. Google sign-in:
   - Add the SHA-1 and SHA-256 of your debug and release keystores in
     Firebase → Project settings → Android app (`cd android && ./gradlew
     signingReport`).
   - On iOS, add the `REVERSED_CLIENT_ID` from the plist as a URL scheme in
     Xcode.
6. Push:
   - On iOS, upload an APNs auth key in Firebase → Cloud Messaging, and turn
     on *Push Notifications* and *Background Modes → Remote notifications*
     in Xcode.
   - On Android it works out of the box (channel `divine_default`).
7. Phone OTP sign-in:
   - Firebase → Authentication → Sign-in method → turn on **Phone**.
   - **Android:** register the SHA-1 **and** SHA-256 of every keystore that
     signs the app (debug, release and the Play App Signing key) in Firebase
     → Project settings → Android app. Firebase checks the app with Play
     Integrity; without the fingerprints, verification fails with
     `app-not-authorized` / `missing-client-identifier`. Make sure the
     *Play Integrity API* is enabled in the linked Google Cloud project.
     When Play Integrity is unavailable (e.g. an emulator without Play
     services), Firebase falls back to a reCAPTCHA page in a browser tab.
   - **iOS:** Firebase verifies the device with a silent APNs push, so the
     APNs auth key from step 6 is required here as well. As a fallback it
     shows a reCAPTCHA page, which needs a URL scheme: in Xcode → Runner →
     Info → URL Types, add the `REVERSED_CLIENT_ID` value from
     `GoogleService-Info.plist` (the same entry Google sign-in uses — add
     it once). Without it, the app crashes when the reCAPTCHA fallback
     starts.
   - **Testing for free:** add fictional numbers with fixed codes in
     Firebase → Authentication → Sign-in method → Phone → *Phone numbers for
     testing* (e.g. `+91 98765 43210` → `123456`). They send no SMS, don't
     use quota, and work on emulators and simulators.
   - Real SMS are billed and rate-limited per project (Blaze plan). In
     production, consider setting an SMS region policy that allows India
     only (Authentication → Settings → SMS region policy).

The backend verifies the same ID tokens with the Firebase Admin SDK. Its
service account must belong to the same project.

## How it maps to the backend

| Concern | Mobile | Backend (unchanged) |
|---|---|---|
| Login sync | `AuthRepository.sync` | `POST /api/auth/firebase-sync` (same body as `AuthContext.js`; `firebase_uid` must match the token) |
| Sign-up with a role | `AuthRepository.register` | `POST /api/auth/firebase-sync` with `role`, then `PUT /api/users/profile` for the phone number |
| Phone OTP | `PhoneAuthScreen` → `AuthController.completePhoneSignIn` | `FirebaseAuth.verifyPhoneNumber`, then `POST /api/auth/firebase-sync` with `email` = the phone number (placeholder, as the web does), `phone`, `name`, `auth_type: "phone"`, plus `role` at sign-up |
| Push token | `FcmPushService` | `POST /api/notifications/register-push-token`, and `DELETE /api/notifications/push-token` on logout |
| Puja booking | `BookingScreen` | `POST /api/bookings`, then Razorpay, then `POST /api/bookings/{id}/confirm-payment {payment_id}` |
| Shop checkout | `CheckoutScreen` | `POST /api/checkout`, then Razorpay, then `POST /api/razorpay/verify` |
| Wallet recharge | `WalletScreen` | `POST /api/wallet/create-recharge-intent`, then Razorpay, then `POST /api/wallet/recharge` |
| Paid class | `ClassesScreen` | `POST /api/classes/{id}/enroll`, then Razorpay, then the same call again with `{payment_confirmed, payment_id}` |
| Astrologer call | `startConsultation` | `POST /api/consultation/start` (100ms `user_token`), then `process-minute` every 60 s, then `end` |
| Astrologer answering | `AstrologerOverviewTab` | Polls `GET /api/astrologer/incoming-calls` and joins with `astrologer_token` |

Every repository method names the route it calls in its doc comment, under
`lib/features/*/data/`.

## Project layout

```
lib/
  main.dart, app.dart           bootstrap, Firebase, ProviderScope, MaterialApp.router
  core/
    api/                        ApiClient (dio), AuthInterceptor, ApiException, JSON helpers
    config/env.dart             --dart-define values
    i18n/app_strings.dart       loader for the web JSON files, language picker state
    router/app_router.dart      routes + role redirects
    theme/app_theme.dart        saffron / maroon / gold palette from design_guidelines.json
    widgets/common.dart         AsyncView, StatTile, StatusChip, dialogs…
  shared/models.dart            Priest, Booking, Product, Order, VedicClass, ChatRoom…
  features/
    auth/      identity gateway (Firebase), backend sync, controller, login/sign-up
    push/      FCM registration
    payments/  Razorpay gateway + pay-and-confirm helper
    video/     100ms room screen
    common/    role shell, notifications, chat, settings
    devotee/   home, priests, booking, astrology/wallet, store/cart/checkout, classes, temples, scriptures
    priest/    overview, bookings, classes, services, availability
    astrologer/ overview + incoming calls, call history, earnings, profile
    shop_owner/ overview, orders, products/stock, earnings
    admin/     stats, approvals, users, announcements
test/          widget + unit tests against an in-memory fake backend
```

## Translations

The 10 locale files are verbatim copies of the web's files. After editing
them on the web side, re-sync with:

```bash
cp ../frontend/src/i18n/locales/*.json assets/i18n/
```

Lookups use i18next-style keys (`context.tr('auth.login', 'Login')`). A
missing key falls back to English, then to the inline text. Mobile-only
strings that aren't in the web files yet use that inline English text.
Flutter has no Material localizations for Sanskrit (`sa`), so system widgets
such as date pickers use Hindi there.

## Tests

```bash
flutter analyze
flutter test
```

The tests don't use Firebase, the network or plugins. `test/helpers/fake_backend.dart`
plugs a fake `HttpClientAdapter` into Dio, so the real repositories, JSON
parsing and auth interceptor are exercised and the tests check the exact
routes and bodies sent. They cover:

- **Login:** email login (Bearer token, sync, role routing), validation,
  sign-up with a role, and a failed sync (shows an error, signs out).
- **Phone OTP:** +91 default, typed code → sync body and role routing;
  sign-up with name and role; resend only after the cooldown (with the
  resend token); Android auto-retrieval; name required at sign-up; invalid
  number; wrong code and Firebase failures; E.164 normalisation.
- **Devotee:** the priest list, and booking → Razorpay → confirm-payment.
- **Priest:** accepting a booking.
- **Astrologer:** going online.
- **Shop owner:** updating an order's status.
- **Admin:** approving a provider.
- **Core:** all 10 locales load, the token refreshes on a 401, and models
  tolerate missing fields.

**Android build:**

```bash
flutter build apk --debug --dart-define=API_BASE_URL=https://<backend>
```

The build needs:

- Android Gradle Plugin 9.1 and Gradle 9.3.1, because androidx core 1.19
  requires them.
- compileSdk 37 and core library desugaring, for the plugins.

All of these are already set.

**Windows note:** Windows MAX_PATH (260 characters) can break builds when
the repo lives in a very deep folder. Symptoms:

- `PathNotFoundException ... FlutterGeneratedPluginSwiftPackage` during
  `flutter pub get`.
- `impellerc failure: Could not write file ... ink_sparkle.frag` during
  `flutter build apk`.

Clone into a short path such as `C:\src\HariOm`, or turn on Win32 long
paths. `flutter test --no-pub` and `flutter analyze --no-pub` work from any
path once dependencies are resolved. SwiftPM is disabled in `pubspec.yaml`,
so iOS uses CocoaPods, which the 100ms and Razorpay plugins ship.

## Releasing (Firebase App Distribution → stores)

Hosting plan for the whole project: web on **Firebase Hosting**, phone apps
via **Firebase App Distribution** for testers, API on **Render**, database on
**Atlas** (see `../DEPLOYMENT_GUIDE.md`). App Distribution sends builds to
testers by email; public release still goes through Google Play and the App
Store.

One-time:

1. Run `flutterfire configure` (see "Firebase setup") so the Android/iOS apps
   exist in project `divine-104d4`.
2. Firebase console → **App Distribution** → Get started, then Testers &
   Groups → create a group `internal` and add tester emails.
3. Note the Android **App ID** (Project settings → Your apps, looks like
   `1:123456789:android:abc123`).

### Android

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com
firebase appdistribution:distribute build\app\outputs\flutter-apk\app-release.apk --app <ANDROID_APP_ID> --groups internal --release-notes "What changed"
```

Testers get an email, install the *Firebase App Tester* app once, then
install HariOm from it. The release build is minified (R8); keep rules for
Razorpay and 100ms are in `android/app/proguard-rules.pro`.

Release builds are signed with the **debug key** for now, which is fine for
App Distribution. Before Google Play: create an upload keystore
(`keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`),
add `android/key.properties` (both are git-ignored), switch
`signingConfig` in `android/app/build.gradle.kts` to it, add the upload
key's SHA-1/SHA-256 to Firebase, then upload an App Bundle
(`flutter build appbundle`) to the Play Console (one-time $25).

### iOS

Needs a Mac with Xcode and an Apple Developer account ($99/year).

- **App Distribution:** register testers' device UDIDs in the Apple
  developer portal, create an *Ad Hoc* provisioning profile, then
  `flutter build ipa --export-method ad-hoc --dart-define=API_BASE_URL=...`
  and `firebase appdistribution:distribute build/ios/ipa/*.ipa --app <IOS_APP_ID> --groups internal`.
- **TestFlight / App Store** (no UDIDs needed): `flutter build ipa` and
  upload with Xcode → Organizer or Transporter.

## iOS

You need a Mac to build. Run `cd ios && pod install`, and set the deployment
target to iOS 13 or later (100ms requires it). Camera and microphone usage
strings, background modes and the UPI app query schemes are already in
`Info.plist`.

## What's done and what's stubbed

**Done**
- Login: email/password, Google and phone OTP (India +91 by default; Android
  SMS auto-retrieval; resend after a 30 s cooldown), sign-up with a role
  for every method, password reset, routing by role, logout.
- Language picker for all 10 languages, profile editing.
- Notifications list (mark read and mark all read) and an unread badge.
- Chat list and rooms (REST polling every 5 s).
- **Devotee:**
  - Home: Panchang, daily horoscope by sign, upcoming festivals, quick
    actions.
  - Priests: search, detail and services, booking with a slot picker and
    Razorpay.
  - My bookings (cancel with a refund preview, review) and my orders (with
    tracking link).
  - Store: categories, add to cart, cart, checkout with Razorpay.
  - Astrology: wallet balance, available astrologers, and paid 100ms video
    consultations with per-minute billing.
  - Wallet: recharge with Razorpay, transaction history.
  - Vedic classes: browse, enroll (free or paid), join.
  - Temples and scriptures: browse, plus a verse of the day.
- **Priest:** overview stats, bookings (accept, complete, decline), classes
  (create, delete, start), services (CRUD), weekly availability.
- **Astrologer:** online/offline toggle, incoming-call polling, answering
  calls over 100ms, call history, earnings by day/week/month, profile and
  rate.
- **Shop owner:** overview stats, orders (status changes, tracking link),
  products (add, edit, stock), earnings.
- **Admin / super admin:** stats, provider approvals (approve, or reject with
  a reason), users (activate/deactivate, change role), announcements (admin
  role only).

**Stubbed or not yet in the app (still on the web)**
- Joining a paid class over 100ms needs two backend routes (see below).
  Until then, priests get a clear message and students fall back to the
  class's meeting link.
- Real-time chat over WebSocket (see below); the app polls REST instead.
- Kundali, birth chart and kundali matching; full scripture reader (sections
  and verses); spiritual feed and posts; live streams; video and audio
  libraries; temple detail pages; product reviews.
- Priest: portfolio, content uploads, streams, posts, earnings breakdown.
- Admin configuration: system settings, payouts and refunds, puja types,
  audio/video libraries, subcastes, feedback, admin management, payments
  dashboard.
- Image uploads (`/api/upload/image`). Products take an image URL for now.
- Release signing, app icons and splash artwork, and bundling the
  Cinzel/Manrope fonts (the theme uses a serif fallback for headings).

## Backend changes needed

The mobile app doesn't change `backend/`. These items are for whoever owns
the backend:

1. **Class video rooms aren't reachable.**
   - `backend/class_rooms.py` has `create_class_room` and
     `get_student_token`, but no router exposes them.
   - The web already calls `POST /api/priest/classes/{id}/create-room`, which
     returns 404 today.
   - Please add:
     - `POST /api/priest/classes/{class_id}/create-room` → `{room_id,
       priest_token}`
     - `GET /api/classes/{class_id}/join-token` → `{room_id, token,
       class_title}`, for enrolled, paid students.
   - The app already calls both.
2. **WebSockets reject Firebase tokens.** `/ws/chat/{room_id}` and
   `/ws/consultation/{call_id}` in `server.py` only decode the backend's own
   HS256 JWT. Firebase users can't connect, so the app polls REST. Accepting
   a Firebase ID token there (the same verification as `get_current_user`)
   would enable real-time chat and call events.
3. **`/api/auth/firebase-register` creates no provider profile.** Unlike
   `firebase-sync`, it doesn't insert the `priests` / `astrologers` / `shops`
   document, so a priest who signs up that way has no dashboard data. The
   app avoids this by using `firebase-sync` with `role`. Consider making
   register call the same profile-creation code, or removing it.
4. **Astrologer data lives in two collections.**
   - Sign-up creates an `astrologers` document, and that's where
     `approval_status` is set.
   - Availability, rates and the public list use `astrologer_profiles`.
   - `GET /api/astrologers/available` doesn't check approval, so an
     unapproved astrologer who goes online is listed.
5. **`POST /api/consultation/{call_id}/process-minute` and `/end` don't
   check that the caller is a participant.** Any signed-in user who knows a
   `call_id` can bill or end someone else's call.
6. **Announcements:** `POST /api/notifications/admin/announce` accepts
   `title` and `message` as query parameters and only role `admin`, not
   `super_admin`. The app only shows the button to admins. A JSON body and
   `require_role([ADMIN, SUPER_ADMIN])` would match the other admin routes.
7. **Push payloads:**
   - `notification_service.send_push` sets only a `webpush` config. Mobile
     still shows the top-level `notification`.
   - Adding `android=AndroidConfig(notification=AndroidNotification(channel_id="divine_default"))`
     and an `apns` config would give proper sound and priority on phones.
8. **Native clients don't need CORS.** No change is needed for
   `CORS_ORIGINS`.
