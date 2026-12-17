# Rafiq (رفيق) — Firebase Push Notifications & Google Maps Guide

> **Plain-English Engineering Guide** for Mobile (`elderlyassistant/`) and Backend (`Node.js`)  
> Answers two key questions:
> 1. **Why do we still need Firebase (FCM) when we already have Node.js + Socket.io?**
> 2. **How do we configure and use Google Maps — including what already works with zero backend?**

---

## Quick Reality Check: What the Existing Docs Already Say

FCM/APNs push and Google Maps are **already part of the locked Rafiq architecture**, though there was no single step-by-step setup guide until now:

| Document | Existing Reference |
| :--- | :--- |
| `BACKEND_AND_AI_REQUIREMENTS.md` | **§1 / Quick Start (lines 17–27):** Google Maps SDK keys for Android/iOS + Push Notifications (FCM + APNs)<br>**§2.1 (lines 141–142):** `POST /api/devices`, `DELETE /api/devices/:deviceId`, `POST /api/auth/logout` device token cleanup<br>**§3.5 (line 397):** Dual-channel SOS alert (`alert_triggered` over Socket.io **+** critical FCM/APNs push) |
| `final_endpoints.md` | **Endpoint Table (line 36):** *"Register FCM/APNs token. Push cannot work without it."*<br>**Locked Decisions #7, #10, #11 (lines 116–120):** SMS/WhatsApp fallback if FCM isn't acked; `fcm_token` column on `ElderUser`/`Caregiver`; local notifications handle due reminders while Node handles missed-dose push |
| `02_Rafiq_Single_Source_of_Truth.md` | **Line 56:** Medication reminders fire via on-device local notifications backed by push notifications |

---

## Part 1 — Why We Need Firebase (FCM) Even Though We Have Node.js

### The Short Answer
**Socket.io (on Node.js) only works while the app is open on screen.**  
The moment a caregiver puts their phone in their pocket, locks the screen, or swipes Rafiq out of recent apps, Android and iOS **kill background WebSocket/Socket.io connections** to save battery.

Node.js **cannot** open a network connection to a sleeping phone on its own. Android only trusts **Google Firebase Cloud Messaging (FCM)** and iOS only trusts **Apple Push Notification service (APNs)** to wake up a closed phone and ring an SOS alarm.

> **Privacy Note — Background Push ≠ Background GPS:**  
> Rafiq collects **zero background GPS** (`ACCESS_BACKGROUND_LOCATION` on Android and `NSLocationAlways` on iOS are intentionally omitted). Location is only read on-demand while the app is open (`WhenInUse` for `WayHome`, `Hospitals`, and an active `SOS`). FCM/APNs does not track location — it only wakes up the **caregiver's** locked phone to ring an urgent SOS or missed-dose alert.

### How All 3 Notification Channels Work Together

| Scenario | Who Sends It? | Needs Firebase? | Needs Backend Open? |
| :--- | :--- | :--- | :--- |
| **App is open** (`ElderHome` / `FamilyShell`) | **Node.js → Socket.io** (`alert_triggered`) | No | Yes |
| **App is closed / phone locked** (Urgent SOS or missed-dose caregiver alert) | **Node.js (`firebase-admin`) → FCM / APNs → Phone OS** | **Yes** | Yes |
| **Elder's daily medication alarm** | **Phone OS local scheduler** (`flutter_local_notifications`) | No | No (works offline) |

### What Firebase Does vs. What Stays in Node.js

You are **NOT** migrating the database, login, or backend to Firebase:

| Responsibility | Owned By |
| :--- | :--- |
| User accounts, OTP auth, JWT tokens, family circle | **Node.js + PostgreSQL** |
| SOS 12-second priority escalation & missed-dose cron | **Node.js + Redis / BullMQ** |
| Live in-app updates (location, meds synced, incoming SOS) | **Node.js + Socket.io** |
| **Waking up a locked/killed phone to show an urgent alert** | **Firebase FCM (Android) & APNs (iOS)** *(free Spark tier)* |

### Demo Day vs. Full Production
- **If the demo stays in the foreground (phones unlocked with Rafiq open):** Socket.io delivers SOS alerts (`FamilyIncomingSosScreen`) with zero Firebase config needed.
- **To prove SOS works when a caregiver's phone is locked/closed:** FCM (via `firebase-admin` on Node) + `google-services.json` on Android **is required** — plus SMS/WhatsApp fallback per `final_endpoints.md` Decision #7.

### How Firebase Push Is Wired When You Add Keys

#### A. Flutter Client (already abstracted and ready)
Push registration is decoupled in `PushDeviceService` (`lib/core/services/push_device_service.dart`) and wired in `RafiqAppProviders` (`lib/app/di/rafiq_app_providers.dart`) so the app compiles and passes tests without `google-services.json`.

When ready to enable live push:
1. Create a Firebase project matching your Android `applicationId` (currently `com.example.elderlyassistant` in `android/app/build.gradle.kts`, update to your release ID first if changing) and iOS `CFBundleIdentifier`.
2. Download `google-services.json` → place in `android/app/google-services.json`.
3. Download `GoogleService-Info.plist` → place in `ios/Runner/GoogleService-Info.plist`.
4. Add `firebase_core` and `firebase_messaging` to `pubspec.yaml`, initialize Firebase in `lib/main.dart`, and pass:
   ```dart
   pushTokenProvider: () => FirebaseMessaging.instance.getToken(),
   ```
   into `PushDeviceService` inside `lib/app/di/rafiq_app_providers.dart`.
5. On login / session restore, `PushDeviceService.registerIfAvailable()` automatically sends `POST /api/devices` (`{ token, platform }`), and on logout `unregisterCurrentDevice()` calls `DELETE /api/devices/:deviceId`.

#### B. Node.js Backend
1. Install `firebase-admin` initialized with a Firebase service account JSON (kept only on the server).
2. Store device tokens via `POST /api/devices` and remove them via `DELETE /api/devices/:deviceId`.
3. During SOS escalation (`DEMO-5`) and missed-dose jobs, emit **both** Socket.io `alert_triggered` and an FCM high-priority message (`android.priority = "high"` + APNs `interruption-level: time-sensitive`).

---

## Part 2 — Maps Setup & Zero-Cost Default (OpenStreetMap or Google Maps)

### Zero-Cost Default: OpenStreetMap (`flutter_map`)
By default, **`RafiqMapView` renders live OpenStreetMap street tiles (`flutter_map` + `latlong2`) with \$0 cost, zero credit card, and zero API key** on Android, iOS, Windows, and Web:
- Shows real streets, Al-Agami hospital/home pins, Day & Dark-Night mode tiles, foreground GPS blue dot (`WhenInUse`), tap-to-move Home pin, and walking route polylines.
- One-tap **"Open in Google Maps"** navigation still launches the free Google Maps app externally.
- If you later add `--dart-define=GOOGLE_MAPS_API_KEY=...` + `MAPS_API_KEY` in `android/local.properties`, `RafiqMapView` automatically upgrades to native Google Maps.

### Can Google Maps Also Work Without the Backend?
**Yes — ~90% of Google Maps runs directly on the phone using only a Google Maps API key:**

| Feature | Works Without Backend? | Notes |
| :--- | :---: | :--- |
| Live interactive Google Map tiles & pan/zoom (`RafiqMapView`) | **Yes** | Runs natively via `google_maps_flutter` |
| Day / Night dark-blue map styling (`nightMapStyleJson`) | **Yes** | Embedded directly in `RafiqMapView` |
| Elder's real-time GPS blue dot (`LocationService` / `geolocator`) | **Yes** | Reads phone GPS directly |
| Home Address pin (`SafeLocationScreen`) | **Yes** | Pinpoints coordinates & shows on map |
| Saved Hospitals map pins (`HospitalsScreen`) | **Yes** | Displays Al-Agami / local hospital markers |
| One-tap turn-by-turn navigation in external Google Maps app | **Yes** | Opens native Google Maps app (`https://www.google.com/maps/...`) |
| **In-app** walking route polyline + live ETA (`WayHomeScreen`) | **Needs Backend** | Calls `GET /api/way-home/route` (Node calls Directions API); without backend, Rafiq automatically falls back to built-in step-by-step walking instructions + external Google Maps launch |

> **Safety fallback built into `RafiqMapView`:** If `GOOGLE_MAPS_API_KEY` is empty at compile time (`AppConfig.isGoogleMapsConfigured == false`), `RafiqMapView` intentionally renders an interactive coordinate canvas instead of mounting native `GoogleMap`, preventing Android/iOS startup crashes before keys are configured.

---

### Step-by-Step Setup (Google Cloud + Rafiq App)

#### 1. Create & Restrict Your Key in Google Cloud Console
1. Open Google Cloud Console → select/create a project (billing must be enabled; Google provides a monthly free tier).
2. Enable these APIs:
   - **Maps SDK for Android** *(required for Android mobile)*
   - **Maps SDK for iOS** *(required for iOS mobile)*
   - **Directions API** *(for backend `GET /api/way-home/route` — keep on a separate server-only key)*
3. Create an API key and restrict it:
   - **Android key:** Package name + your debug/release SHA-1 signing certificate.
   - **iOS key:** Your iOS Bundle Identifier.

#### 2. Inject the Key in Both Required Places in `elderlyassistant/`

Rafiq intentionally checks the key at **two** layers (native manifest + Dart compile flag):

1. **Android native manifest** (never commit this file — `local.properties` is gitignored):  
   Add this line to `elderlyassistant/android/local.properties`:
   ```properties
   MAPS_API_KEY=AIzaSyYourAndroidMapsKeyHere
   ```
   *(Already wired to `manifestPlaceholders["MAPS_API_KEY"]` in `android/app/build.gradle.kts` and `<meta-data android:name="com.google.android.geo.API_KEY" ... />` in `android/app/src/main/AndroidManifest.xml`.)*

2. **iOS native Info.plist** (when building on macOS/iOS):  
   Ensure `GOOGLE_MAPS_API_KEY` is supplied via Xcode build settings or `ios/Runner/Info.plist`.

3. **Dart compile-time flag** (unlocks native `GoogleMap` widget inside `RafiqMapView` via `AppConfig.isGoogleMapsConfigured`):
   ```powershell
   flutter run --dart-define=GOOGLE_MAPS_API_KEY=AIzaSyYourAndroidMapsKeyHere
   ```
   Or when backend is also live:
   ```powershell
   flutter run `
     --dart-define=API_BASE_URL=http://<BACKEND_IP_OR_DOMAIN>:3000 `
     --dart-define=SOCKET_URL=http://<BACKEND_IP_OR_DOMAIN>:3000 `
     --dart-define=GOOGLE_MAPS_API_KEY=AIzaSyYourAndroidMapsKeyHere
   ```

---

### Quick Troubleshooting

| Symptom | Cause | Fix |
| :--- | :--- | :--- |
| Map shows custom grid canvas instead of Google Maps streets | Ran `flutter run` without `--dart-define=GOOGLE_MAPS_API_KEY=...` | Pass `--dart-define=GOOGLE_MAPS_API_KEY=<KEY>` |
| Blank / gray Google Map tiles with Google logo only | `MAPS_API_KEY` missing in `android/local.properties`, wrong SHA-1 restriction, or Maps SDK / billing not enabled | Add `MAPS_API_KEY=...` to `android/local.properties`, enable **Maps SDK for Android**, and check SHA-1 restriction |
| App crashes or rejects key on iOS | `GOOGLE_MAPS_API_KEY` empty in `Info.plist` | Provide valid iOS key or keep `GOOGLE_MAPS_API_KEY` dart-define empty for canvas fallback |
| Secret exposure risk in Git | Pasting raw API key directly into `AndroidManifest.xml` or `app_config.dart` | **Never commit keys** — keep them strictly in `local.properties` + `--dart-define` |
