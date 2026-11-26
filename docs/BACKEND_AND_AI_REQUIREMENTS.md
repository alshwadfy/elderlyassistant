# Rafiq (رفيق) — Backend & AI Team Integration Requirements

> **Target Mobile Client:** Flutter Dual-Role App (`elderlyassistant` — Figma v4 Frosted Glass Redesign)  
> **Architecture:** Feature-Based Clean Architecture (`flutter_bloc` + `RafiqApiClient` + `SocketService` + `RafiqMapView` + `VibrationService`)  
> **Status of Mobile App:** UI, state streams, Google Maps polylines/markers/geofences, hardware haptic patterns, hand-tremor double-tap protection, offline fallbacks, and automated tests are **100% implemented** and ready to switch to live endpoints via `--dart-define`.

---

## 1. Runtime Configuration & Keys Needed by Mobile

The Flutter app reads endpoints and keys at build/run time with zero code edits required:

```bash
flutter run \
  --dart-define=API_BASE_URL=https://api.rafiq-care.com \
  --dart-define=AI_BASE_URL=https://ai.rafiq-care.com \
  --dart-define=SOCKET_URL=https://ws.rafiq-care.com \
  --dart-define=GOOGLE_MAPS_API_KEY=<RESTRICTED_MOBILE_MAPS_KEY>
```

### Cloud Keys & Infrastructure Needed from Backend / DevOps
1. **Google Maps Platform API Key(s):**
   - Enable **Maps SDK for Android** (restricted by Android package name + SHA-1 fingerprint; injected via `MAPS_API_KEY` in `android/local.properties` or `GOOGLE_MAPS_API_KEY` env var).
   - Enable **Maps SDK for iOS** (restricted by iOS Bundle Identifier; injected in `ios/Runner/Info.plist` -> `GOOGLE_MAPS_API_KEY`).
   - Enable **Directions API** & **Geocoding API** on the **Backend** (server-restricted key) so `/api/way-home/route` and `/api/hospitals/nearby` return real street polylines and travel ETAs without exposing unrestricted billing keys on client devices.
2. **SMS OTP Provider (Egyptian `+20` & International):**
   - Required for Figma v4 Phone-First Registration (`POST /api/auth/register`) and Password Recovery (`POST /api/auth/forgot-password`) delivering 6-digit numeric SMS codes (`TTL = 5 minutes`, resend cooldown `45s`).
3. **Push Notifications (FCM + APNs):**
   - High-priority data + notification payloads for **Incoming SOS (`alert_triggered`)** and **Medication Reminders** so caregiver phones wake up and vibrate even when the app is backgrounded or terminated.

---

## 2. Global HTTP Conventions (Auth, Idempotency & Error Envelope)

### Headers Sent by Mobile
```http
Content-Type: application/json; charset=utf-8
Accept: application/json
Authorization: Bearer <access_token>
Accept-Language: ar   # or "en"
X-Idempotency-Key: <uuid-v4>   # recommended on POST /log-dose, /emergency/trigger, /reminders
```

> **Why `X-Idempotency-Key` Matters:** Although the mobile app enforces a `500ms` hand-tremor tap throttle (`TapThrottle` / `SafeTap`) and in-flight async lock, network retries on flaky 3G/4G connections can still replay `POST` requests. Deduplicating `X-Idempotency-Key` for `60 seconds` in Redis/PostgreSQL prevents duplicate SOS events or double-decrementing pill stock.

### Standard Error Envelope (HTTP `4xx` / `5xx`)
```json
{
  "error": {
    "code": "INVALID_OTP",
    "message_ar": "رمز التحقق غير صحيح أو منتهي الصلاحية",
    "message_en": "Verification code is invalid or expired"
  }
}
```

### Phone Number Normalization Rule
- Mobile users may type Western (`0100 123 4567`) or Arabic-Indic (`٠١٠٠١٢٣٤٥٦٧`) digits.
- Mobile normalizes digits to Western before sending, and Backend should store canonical E.164 (`+201001234567`) while accepting local Egyptian `01XXXXXXXXX` on lookup.

---

## 3. Backend Team Requirements — REST API Endpoints (Node.js + PostgreSQL)

### 3.1 Authentication & Account Linking (Figma v4 Phone-First)

#### `POST /api/auth/register`
Creates an unverified `ElderUser` or `Caregiver` + `CaregiverAccount` and dispatches a 6-digit SMS OTP.
- **Request:**
```json
{
  "name": "حسن إبراهيم",
  "phone": "01001234567",
  "password": "plainOrClientHashedMin8Chars",
  "role": "elder"
}
```
  *(`role` is `"elder"` or `"family"`)*
- **Response (`201 Created`):**
```json
{
  "user_id": "elder_hassan",
  "phone_masked": "0100 ••• 4567",
  "otp_expires_in_seconds": 300
}
```

#### `POST /api/auth/verify-otp`
Verifies the 6-digit SMS code from `VerifyCodeScreen` (`223:238`).
- **Request:**
```json
{
  "phone": "01001234567",
  "code": "482910",
  "purpose": "register"
}
```
  *(`purpose`: `"register"` | `"password_reset"`)*
- **Response (`200 OK`):**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIs...",
  "refresh_token": "eyJhbGciOiJIUzI1NiIs...",
  "user_id": "elder_hassan",
  "role": "elder",
  "name": "حسن إبراهيم",
  "phone": "+201001234567",
  "home_address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
  "pairing_code": "RFQ-4829"
}
```

#### `POST /api/auth/login`
Already wired directly in `AuthCubit.loginWithPhone()`!
- **Request:**
```json
{
  "phone": "01001234567",
  "password": "secretPassword",
  "role": "elder"
}
```
- **Response (`200 OK`):**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIs...",
  "refresh_token": "eyJhbGciOiJIUzI1NiIs...",
  "user_id": "elder_hassan",
  "role": "elder",
  "name": "حسن إبراهيم",
  "phone": "0100 123 4567",
  "home_address": "14 شارع الجلاء، مصر الجديدة، القاهرة"
}
```

#### `POST /api/auth/forgot-password` & `POST /api/auth/reset-password`
- `forgot-password` body: `{ "phone": "01001234567" }` -> triggers SMS OTP.
- `reset-password` body: `{ "phone": "01001234567", "reset_token": "...", "new_password": "..." }`.

#### `POST /api/family/link-request`
Used by `FamilyLinkingScreen` (`223:4176` `ربط حساب الوالد`). Looks up the elder by `pairing_code` (`RFQ-4829`) **or** `phone` (`01001234567`) and creates a `pending` row in `ElderCaregiverLink`.
- **Request:**
```json
{
  "elder_code_or_phone": "RFQ-4829",
  "caregiver_name": "طارق حسن",
  "relation": "الابن",
  "phone": "+201155443322"
}
```
- **Response (`201 Created`):**
```json
{
  "request_id": "req_tarek_hassan",
  "elder_id": "elder_hassan",
  "status": "pending",
  "requested_at": "2026-10-23T09:15:00Z"
}
```

#### `PATCH /api/family/link-request/:requestId`
Used by Elder's `ElderFamilyScreen` (`موافقة` / `رفض`).
- **Business Rule:** When `status == "approved"`, Backend **must** atomically activate `ElderCaregiverLink` **and** insert the caregiver into `EmergencyContact` (at the next `priority_order` index) if not already present.
- **Request:** `{ "status": "approved" }` (`"approved"` | `"declined"`)

---

### 3.2 Linked Elders, Senior Medical Card & Sharing Permissions

#### `GET /api/family/elders`
Returns all elders linked to the authenticated caregiver (powers the top switcher `حسن إبراهيم | كمال فاروق` on `FamilyOverviewScreen`).
```json
{
  "elders": [
    {
      "elder_id": "elder_hassan",
      "name": "حسن إبراهيم",
      "age": 78,
      "relation_ar": "الأب",
      "relation_en": "Father",
      "conditions_ar": "ارتفاع ضغط الدم · السكري",
      "conditions_en": "Hypertension · Diabetes",
      "initials": "ح.إ",
      "home_address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
      "phone": "0100 123 4567",
      "pairing_code": "RFQ-4829"
    }
  ]
}
```

#### `GET /api/elders/:elderId/medical-card` & `PUT /api/elders/:elderId/medical-card`
Powers `SeniorMedicalCardScreen` (`223:4587`) and `EditSeniorMedicalCardScreen` (`223:4930`).
- **Payload (`GET` & `PUT`):**
```json
{
  "elder_id": "elder_hassan",
  "blood_type": "O+",
  "allergies": ["البنسلين (Penicillin)"],
  "chronic_conditions": ["السكري من النوع الثاني", "ارتفاع ضغط الدم"],
  "doctor_name": "د. كريم منصور",
  "doctor_specialty": "استشاري الباطنة والقلب · مستشفى الأمل",
  "doctor_phone": "+20 100 456 7890",
  "emergency_notes": "يحمل جهاز قياس سكر منزلي.",
  "updated_at": "2026-10-23T10:30:00Z",
  "updated_by_name": "فاطمة أحمد"
}
```

#### `GET /api/family/permissions` & `PUT /api/family/permissions`
Powers `FamilyPortalCircleScreen` (`223:3924`) & `FamilyAccountSettingsScreen` (`223:4636`).
```json
{
  "elder_id": "elder_hassan",
  "share_missed_meds": true,
  "share_sos_alerts": true,
  "share_location": true,
  "caregiver_med_notifs": true,
  "caregiver_daily_summary": true
}
```

---

### 3.3 Medications, Audited Dose Logging & Bottle Stock (`Reminder` Table)

> **Schema Note:** Please add `remaining_pills INTEGER NULL` and `logged_by VARCHAR(32) NULL` (`'elder' | 'familyAssisted'`), `logged_by_name VARCHAR(120) NULL` to the `Reminder` (or daily dose log) table to support Figma v4's Low-Stock Alert (`223:3687`) and Caregiver Assisted Audit Trail!

#### `GET /api/reminders?elder_id=elder_hassan&date=2026-10-23`
Returns `ReminderEntity[]` matching `ReminderEntity.fromJson`:
```json
{
  "reminders": [
    {
      "reminder_id": "rem_metformin_noon",
      "elder_id": "elder_hassan",
      "elder_name": "حسن إبراهيم",
      "type": "medication",
      "title": "ميتفورمين (حبة السكر)",
      "scheduled_time": "2026-10-23T13:00:00.000Z",
      "time_label_ar": "1:00 م",
      "time_label_en": "1:00 PM",
      "repeat_pattern": "يومياً",
      "status": "pending",
      "completed_at": null,
      "logged_by": null,
      "logged_by_name": null,
      "duration_days": 30,
      "dosage": "500 ملغ",
      "instructions": "مع الغداء",
      "start_date": "2026-10-01T00:00:00.000Z",
      "remaining_pills": 4
    }
  ]
}
```

#### `POST /api/reminders` & `PATCH /api/reminders/:reminderId` & `DELETE /api/reminders/:reminderId`
- Already wired in `RafiqApiClient.createReminderRemote()`.
- On create/update/delete, broadcast Socket.io `reminder_synced` to `elder:<elder_id>` and all linked `caregiver:<id>` rooms.

#### `POST /api/reminders/:reminderId/log-dose`
Already wired in `RafiqApiClient.notifyFamilyDoseLogged()`.
- **Request:**
```json
{
  "reminder_id": "rem_metformin_noon",
  "elder_id": "elder_hassan",
  "title": "ميتفورمين (حبة السكر)",
  "status": "completed",
  "logged_by": "elder",
  "logged_by_name": "حسن إبراهيم",
  "logged_at": "2026-10-23T13:02:11.000Z",
  "notify_family": true
}
```
- **Backend Side Effects:**
  1. Update status (`completed` | `pending` | `skipped` | `missed`).
  2. If transitioning `pending -> completed` and `remaining_pills > 0`, decrement `remaining_pills` by `1`. If transitioning `completed -> pending` (undo), increment `remaining_pills` by `1`.
  3. If `remaining_pills <= 5`, create a `low_stock` notification and emit `low_stock_alert` + `reminder_synced` over Socket.io.

#### `PATCH /api/reminders/:reminderId/refill`
Already wired in `RafiqApiClient.refillReminderStockRemote()` (triggered by `تجديد العبوة` on `223:3687`).
- **Request:** `{ "remaining_pills": 34 }`

---

### 3.4 Nearby Hospitals & Family Visit Plans (`HealthcareProvider` & `VisitPlan` Tables)

#### `GET /api/hospitals/nearby?lat=30.0886&lng=31.3219&specialty=القلب&q=`
Already wired in `RafiqApiClient.fetchNearbyHospitals()`. Must include `latitude` and `longitude` so `HospitalsScreen` (`223:436`) plots Google Maps pins!
```json
{
  "providers": [
    {
      "provider_id": "hosp_amal",
      "name": "مستشفى الأمل",
      "type": "العيادات الخارجية • عام والقلب",
      "address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
      "latitude": 30.0912,
      "longitude": 31.3245,
      "distance_km": 1.2,
      "estimated_minutes": 5,
      "distance_label_ar": "1.2 كم · 5 دقائق بالسيارة",
      "distance_label_en": "1.2 km · 5 min drive",
      "specialties": ["عيادة العيون", "عيادة القلب", "عيادة العظام", "عام"],
      "phone": "+20 2 2415 1001"
    }
  ]
}
```

#### `GET /api/appointments?elder_id=elder_hassan`
Returns `upcoming` and `past` `VisitPlanEntity` items.

#### `POST /api/appointments` & `PATCH /api/appointments/:id` & `PATCH /api/appointments/:id/cancel`
Already wired in `RafiqApiClient` (`createVisitPlanRemote`, `updateVisitPlanRemote`, `cancelVisitPlanRemote`).
- **Request (`POST` / `PATCH`):**
```json
{
  "appointment_id": "visit_amal_hassan",
  "user_id": "elder_hassan",
  "elder_name": "حسن إبراهيم",
  "provider_id": "hosp_amal",
  "doctor_name": "د. كريم نبيل",
  "doctor_type": "استشاري أمراض القلب",
  "hospital_name": "مستشفى الأمل",
  "department": "العيادات الخارجية",
  "specialty": "القلب",
  "scheduled_at": "2026-10-29T10:00:00.000Z",
  "date_label_ar": "29 أكتوبر 2026",
  "date_label_en": "Oct 29, 2026",
  "time_label_ar": "10:00 ص",
  "time_label_en": "10:00 AM",
  "address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
  "companion_name": "فاطمة أحمد",
  "companion_relation": "الابنة · المرافق المحدد",
  "companion_phone": "+20 10 1234 5678",
  "family_note": "إحضار نتائج تحليل السكر التراكمي.",
  "status": "upcoming",
  "reminder_enabled": true
}
```
- **Backend Side Effect:** Emit `visit_plan_synced` over Socket.io so Elder's `NextVisitScreen` (`223:989`) updates immediately.

---

### 3.5 Emergency SOS & Priority Escalation (`EmergencyEvent`, `EmergencyAction`, `EmergencyContact`)

#### `POST /api/emergency/trigger`
Already wired in `RafiqApiClient.triggerEmergency()` (called after Elder's 15-second local cancel window expires or on immediate tap).
- **Request:**
```json
{
  "user_id": "elder_hassan",
  "lat": 30.0886,
  "lng": 31.3219,
  "address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
  "triggered_at": "2026-10-23T09:45:00.000Z"
}
```
- **Response (`201 Created`):**
```json
{
  "event_id": "emg_1730001234567",
  "status": "active",
  "active_priority_order": 1
}
```
- **Server-Side Escalation Engine (Sequence Diagram 3):**
  1. Fetch `EmergencyContact` rows for `user_id` where `is_emergency_contact = true` ordered by `priority_order ASC` (`1: فاطمة -> 2: طارق -> 3: منى`).
  2. Immediately notify Priority #1 via Socket.io (`alert_triggered`) + critical FCM/APNs push.
  3. Start a `12-second` response timer per priority tier (`FamilyIncomingSosScreen` `223:3876`). If unacknowledged after 12s, log `"no_answer"` in `EmergencyAction` and escalate to Priority #2, then Priority #3, then mark `all_contacts_exhausted` so UI highlights `الإسعاف 123`.

#### `PATCH /api/emergency/:eventId`
Already wired in `RafiqApiClient.updateEmergencyStatus()`.
- **Request:**
```json
{
  "status": "acknowledged",
  "responder_name": "فاطمة",
  "responder_lat": 30.0745,
  "responder_lng": 31.3340,
  "resolved_at": "2026-10-23T09:45:08.000Z"
}
```
  *(`status` values: `"cancelled_by_elder"` | `"acknowledged"` | `"resolved"`)*
- **Race-Condition Guard:** Mobile `EmergencyBloc` guarantees that if the elder cancels while `POST /api/emergency/trigger` is still in flight over slow cellular, mobile immediately sends `PATCH /api/emergency/:eventId` with `"cancelled_by_elder"` as soon as `event_id` returns. Backend must stop all escalation timers immediately upon receiving `"cancelled_by_elder"` or `"acknowledged"`.

#### `PUT /api/elders/:elderId/emergency-contacts/order`
Powers priority reordering on `FamilyPortalCircleScreen` (`223:3924`).
- **Request:** `{ "ordered_contact_ids": ["contact_tarek", "contact_fatima", "contact_mona"] }`
- **Validation Rule:** Refuse `DELETE` if it would leave `0` contacts with `is_emergency_contact == true` (`409 Conflict`).

---

### 3.6 Safe Zone Geofence & Way Home Directions (`LocationLog`)

#### `GET /api/elders/:elderId/safe-zone` & `PUT /api/elders/:elderId/safe-zone`
Powers `SafeLocationScreen` (`117:4763` / `223:4450`).
```json
{
  "elder_id": "elder_hassan",
  "home_address": "14 شارع الجلاء، مصر الجديدة، القاهرة",
  "center_lat": 30.0886,
  "center_lng": 31.3219,
  "radius_meters": 150,
  "is_inside_safe_zone": true,
  "last_seen_ar": "في المنزل · منذ 10 دقائق",
  "last_seen_en": "At home · 10 min ago"
}
```

#### `POST /api/locations/log`
- **Privacy Constraint:** Only logged when Elder opens `WayHomeScreen`, triggers `EmergencyScreen`, or opts into safe-zone check. Never require continuous background tracking when consent is disabled.
- **Request:** `{ "user_id": "elder_hassan", "lat": 30.0842, "lng": 31.3185, "context": "way_home" }`

#### `GET /api/way-home/route?origin_lat=30.0842&origin_lng=31.3185&dest_lat=30.0886&dest_lng=31.3219&mode=walking`
Calls Google Directions API (`language=ar`) on the server and returns simplified senior-friendly walking steps + polyline coordinates for `WayHomeScreen` (`117:1608`) and `FamilyActiveSosScreen` (`223:4511` with `mode=driving`):
```json
{
  "distance_meters": 600,
  "duration_minutes": 8,
  "polyline": [
    { "lat": 30.0842, "lng": 31.3185 },
    { "lat": 30.0858, "lng": 31.3198 },
    { "lat": 30.0886, "lng": 31.3219 }
  ],
  "steps": [
    {
      "instruction_ar": "امشِ للأمام 100 متر",
      "instruction_en": "Walk straight ahead 100 m",
      "sub_instruction_ar": "ثم انعطف يميناً · خطوة بخطوة",
      "sub_instruction_en": "Then turn right · Step by step",
      "distance_meters": 600,
      "minutes_remaining": 8
    }
  ]
}
```

---

### 3.7 Daily Check-In, Weekly Reassurance Report & Notifications

#### `POST /api/checkins`
Already wired in `RafiqApiClient.submitDailyCheckIn()`.
```json
{
  "user_id": "elder_hassan",
  "mood": "happy",
  "took_medicines": true,
  "drank_water": true,
  "moved_today": true,
  "created_at": "2026-10-23T10:15:00.000Z"
}
```

#### `GET /api/elders/:elderId/weekly-report` & `GET /api/elders/:elderId/weekly-report/pdf`
Powers `WeeklyReportScreen` (`223:4041`) and the `88%` adherence bar chart on `FamilyRemindersScreen` (`223:3687`).
```json
{
  "elder_id": "elder_hassan",
  "adherence_percent": 88,
  "delta_vs_last_week_percent": 4,
  "daily_adherence": [
    { "day_ar": "س", "day_en": "S", "ratio": 0.90, "mood": "happy" },
    { "day_ar": "ح", "day_en": "S", "ratio": 0.85, "mood": "fine" },
    { "day_ar": "ن", "day_en": "M", "ratio": 1.00, "mood": "happy" },
    { "day_ar": "ث", "day_en": "T", "ratio": 0.72, "mood": "tired" },
    { "day_ar": "ر", "day_en": "W", "ratio": 0.92, "mood": "happy" },
    { "day_ar": "خ", "day_en": "T", "ratio": 0.88, "mood": "fine" },
    { "day_ar": "ج", "day_en": "F", "ratio": 0.90, "mood": "happy" }
  ],
  "hydration_cups_avg": 6,
  "hydration_cups_goal": 8,
  "active_movement_days": 5,
  "pdf_download_url": "https://api.rafiq-care.com/api/elders/elder_hassan/weekly-report/pdf"
}
```

#### `GET /api/notifications?elder_id=elder_hassan&category=all` & `PATCH /api/notifications/read-all`
Powers `FamilyAlertsScreen` (`223:4237` 4-tab filter: `all | meds | sos | daily`).

---

## 4. Real-Time Socket.io Contract (`SocketService`)

- **Namespace / Transport:** Default namespace `/`, transports `['websocket', 'polling']`.
- **Auth Handshake:** Pass JWT in `socket.handshake.auth.token` (or `Authorization` header); server joins socket into `elder:<user_id>` or linked `caregiver:<caregiver_id>` rooms and immediately emits `connection_ack`.

### Exact Server -> Client Events Already Parsed by Mobile (`lib/core/realtime/socket_event_models.dart`)

| Event Name | Emitted When | Exact JSON Payload Expected by Mobile |
| :--- | :--- | :--- |
| `connection_ack` | Socket authenticates & joins rooms | `{ "user_id": "elder_hassan", "room": "elder:elder_hassan", "connected_at": "2026-10-23T09:00:00Z" }` |
| `alert_triggered` | Elder triggers SOS (`POST /api/emergency/trigger`) | `{ "alert_id": "emg_123", "elder_id": "elder_hassan", "alert_type": "09:45 ص · زر المساعدة في التطبيق", "severity": "critical", "timestamp": "2026-10-23T09:45:00Z" }` |
| `emergency_acknowledged` | A family member taps `استجبت — أنا في الطريق` | `{ "event_id": "emg_123", "responder_name": "فاطمة", "acknowledged_at": "2026-10-23T09:45:08Z" }` |
| `reminder_synced` | Reminder created, updated, refilled, or dose logged | Full `ReminderEntity` JSON object (same schema as `GET /api/reminders` item) |
| `visit_plan_synced` | Family creates, edits, or cancels a medical visit | Full `VisitPlanEntity` JSON object (same schema as `POST /api/appointments`) |
| `elder_status_update` | Elder submits check-in, logs dose, or updates safe zone | `{ "elder_id": "elder_hassan", "status": "at_home", "mood": "happy", "updated_at": "2026-10-23T10:15:00Z" }` |

---

## 5. AI Team Requirements — FastAPI Voice & NLU Service

### 5.1 Architecture Flow (Sequence Diagrams 1 & 2)
1. Mobile sends spoken audio (or text fallback from `أو اكتب سؤالك`) to Backend `POST /api/voice/interact` (which logs `VoiceInteraction` in PostgreSQL and forwards to FastAPI `POST /ai/process-voice`).
2. FastAPI performs **Arabic STT (Whisper)** -> **Intent Classification + Entity Extraction** -> **Response Generation** -> **Arabic TTS synthesis** and returns the structured JSON below.

### 5.2 Endpoint 1: `POST /ai/process-voice`
Must accept **both**:
- `application/json` (when mobile sends `transcript` text directly or from device STT), AND
- `multipart/form-data` (`audio_file` `.m4a`/`.wav` 16kHz mono + metadata fields `user_id`, `voice_persona`, `speech_rate`, `language`).

#### Request JSON (or Form Fields)
```json
{
  "user_id": "elder_hassan",
  "transcript": "أخذت حبة ميتفورمين المساء",
  "voice_persona": "warm",
  "speech_rate": 1.0,
  "language": "ar",
  "elder_context": {
    "first_name": "حسن",
    "primary_contact_name": "فاطمة",
    "active_medications": [
      "أملوديبين (حبة الصباح)",
      "ميتفورمين (حبة السكر)",
      "ميتفورمين المساء"
    ]
  }
}
```

#### Exact Response JSON (`AiVoiceApiResponse.fromJson` in Mobile)
```json
{
  "transcript": "أخذت حبة ميتفورمين المساء",
  "intent": "LOG_DOSE",
  "entities": {
    "medication": "ميتفورمين المساء",
    "time": "2026-10-23T19:02:00Z"
  },
  "client_action": {
    "type": "LOG_DOSE",
    "medication": "ميتفورمين المساء"
  },
  "response_text": "رائع يا حسن! سُجّلت جرعة ميتفورمين المساء.",
  "dose_logged": true,
  "next_dose_time": "8:00 ص",
  "audio_url": "https://ai.rafiq-care.com/audio/tts_9f82c1.mp3"
}
```

### 5.2B How the AI Tells the Mobile App to Execute Actions (Client Action Dispatch Protocol)
The AI service **never** needs direct access to the phone's OS or UI. Instead, FastAPI returns a structured **`intent` + `entities` + `client_action`** JSON command inside `POST /ai/process-voice`. When the Flutter `VoiceAssistantBloc` receives that JSON, it dispatches the corresponding local repository mutation, OS launcher, or screen navigation automatically:

1. **Calling Someone (`CALL_FAMILY` / `DIAL_PHONE`):**
   - Elder says: *«اتصل بطارق»* or *«كلمي ابنتي فاطمة»*.
   - AI returns: `"intent": "CALL_FAMILY"`, `"entities": { "contact_name": "طارق", "relation": "الابن" }`, `"client_action": { "type": "DIAL_PHONE", "contact_name": "طارق" }`.
   - Mobile `VoiceAssistantBloc` looks up `"طارق"` in `FamilyRepository.currentContacts`, attaches `+20 11 9876 5432`, emits `VoiceNavigationEffect.dialPhone`, and `VoiceAssistantScreen` immediately invokes `ExternalLauncherService.dialPhone('tel:+201198765432')` while displaying a tap-to-redial card.
2. **Adding a Reminder (`CREATE_REMINDER` / `ADD_REMINDER`):**
   - Elder says: *«ذكّرني بفيتامين د الساعة 5 مساءً»*.
   - AI returns: `"intent": "CREATE_REMINDER"`, `"entities": { "medication": "فيتامين د", "time_label": "5:00 م" }`, `"next_dose_time": "5:00 م"`.
   - Backend persists the new row in PostgreSQL `Reminder` (and emits Socket.io `reminder_synced` to family caregivers), while Mobile `VoiceAssistantBloc` inserts the `ReminderEntity` directly into `MedicationRepository` so both `الرئيسية` and `أدويتي` update in `< 16ms` + triggers `VibrationService.confirm()`.
3. **Checking Upcoming Appointments (`CHECK_APPOINTMENTS`):**
   - Elder says: *«متى زيارتي القادمة؟»* or *«امتى ميعاد الدكتور؟»*.
   - AI returns: `"intent": "CHECK_APPOINTMENTS"`, `"entities": { "scope": "upcoming" }`.
   - Backend/AI can inject the elder's upcoming `VisitPlan` into `response_text`, **and** Mobile `VoiceAssistantBloc` reads `HealthcareRepository.currentVisits` (`status == upcoming`) to render an interactive `ChatBubbleKind.appointmentInfo` card (`مستشفى الأمل · د. كريم نبيل · المرافق: فاطمة أحمد`) that opens `NextVisitScreen` on tap.

### 5.3 All 9 Intents & Entity Contracts Required by Mobile (`VoiceAssistantBloc`)

| `intent` Enum (Exact String) | Example Egyptian Arabic / MSA Utterances | Required `entities` Keys | Mobile Action Triggered |
| :--- | :--- | :--- | :--- |
| `EMERGENCY` | «إلحقوني»، «مش قادر أتنفس»، «وقعت»، «أحتاج إسعاف طوارئ»، «تعبان جداً» | `{ "urgency": "high" }` | Immediately opens `EmergencyScreen` (`VoiceNavigationEffect.openEmergency`) & starts SOS |
| `LOG_DOSE` | «أخذت حبة السكر»، «شربت دواء الضغط»، «تناولت ميتفورمين المساء»، «نعم أخذته» | `{ "medication": "<matched_title_or_null>" }` | Logs exact matched medication in `MedicationRepository` (refuses to guess if an unknown drug name is spoken!) |
| `CREATE_REMINDER` | «ذكّرني بفيتامين د الساعة 5 مساءً»، «نبهني أشرب المية» | `{ "medication": "فيتامين د", "time_label": "5:00 م" }` | Inserts new `ReminderEntity` into Elder's schedule & syncs to Family |
| `CHECK_REMINDERS` | «ما هي أدويتي القادمة؟»، «فاضل إيه من أدوية النهاردة؟»، «موعد دوائي امتى؟» | `{}` | Lists pending medication reminders **without** marking any dose taken |
| `CHECK_APPOINTMENTS` | «متى زيارتي القادمة؟»، «امتى موعد الطبيب؟»، «عندي حجز دكتور امتى؟» | `{ "scope": "upcoming" }` | Reads upcoming `VisitPlanEntity` (`HealthcareRepository`) & renders tappable appointment card -> `NextVisitScreen` |
| `FIND_HOSPITAL` | «أين أقرب مستشفى للقلب؟»، «عايز دكتور عيون قريب» | `{ "specialty": "القلب" \| "العيون" \| "العظام" \| "الأسنان" \| "الجلدية" \| "عام" \| "الكل" }` | Renders interactive hospital cards filtered by `specialty` |
| `WAY_HOME` | «ساعدني أرجع للبيت»، «أنا تائه»، «فين طريق المنزل؟» | `{ "destination": "home" }` | Opens `WayHomeScreen` (`VoiceNavigationEffect.openWayHome`) with Google Maps walking route |
| `CALL_FAMILY` | «اتصل بابنتي»، «كلم طارق»، «اتصل بعائلتي» | `{ "contact_name": "طارق", "relation": "الابن" }` | Matches requested family contact & launches OS phone dialer (`ExternalLauncherService.dialPhone`) |
| `GENERAL_QUESTION` | «صباح الخير يا رفيق»، «إزيك النهاردة؟» | `{}` | Speaks warm conversational reassurance |

### 5.4 Critical AI Quality, Dialect & Safety Rules
1. **Emergency Fast-Path (`< 800 ms` SLA):** Run a lightweight keyword/acoustic distress detector **before** heavy LLM calls. Any chest pain, fall, fainting, or breathlessness phrase in Egyptian Arabic (`مش قادر آخد نفسي`, `وقعت على الأرض`, `دوخة شديدة`) must return `intent: "EMERGENCY"` in `< 800 ms`.
2. **Arabic Normalization & Medication Disambiguation:**
   - Normalize Alef variants (`أ/إ/آ -> ا`), Taa Marbuta (`ة -> ه`), Alef Maqsura (`ى -> ي`), and strip diacritics when matching `elder_context.active_medications`.
   - Map colloquial Egyptian descriptions (`حبة السكر` -> `ميتفورمين`, `حبة الضغط` / `حبة الصباح` -> `أملوديبين`), **and** distinguish time-of-day qualifiers (`ميتفورمين المساء` vs noon `ميتفورمين`).
   - **Never hallucinate medical prescriptions or alter dosages.** If an elder asks *"Should I double my insulin dose?"*, respond with a polite refusal advising them to call their treating doctor (`د. كريم منصور`) or family caregiver.
3. **Voice Personas (`OnboardingScreen` `223:879` & `VoiceSpeechScreen`):**
   - `warm` (`دافئ ولطيف`): Soft, reassuring tone (`«صباح الخير يا حسن!»`).
   - `clear` (`واضح ومباشر`): Crisp articulation, slightly slower phrasing, ideal for hearing impairment.
   - `family` (`أسلوب فرد من العائلة`): Warm Egyptian colloquial encouragement (`«صباح النور يا عم حسن! طمئنّي عليك اليوم»`).
   - Honor `speech_rate`: `0.85` (Slow), `1.0` (Normal), `1.15` (Fast).

---

## 6. Database Schema Alignment Checklist (15 Tables)

All mobile models map 1-to-1 to `03_Database_Diagrams/02_Relational_Database_Schema_and_Mapping.pdf`, with **4 small column additions** needed for Figma v4 features:

| Table | v4 Column / Constraint to Verify | Used By Mobile Feature |
| :--- | :--- | :--- |
| `ElderUser` | Add `pairing_code VARCHAR(12) UNIQUE` (e.g. `RFQ-4829`), `safe_zone_lat`, `safe_zone_lng`, `safe_zone_radius_m INT DEFAULT 150`, `blood_type`, `allergies JSONB`, `chronic_conditions JSONB`, `treating_doctor_name`, `treating_doctor_phone` | `FamilyLinkingScreen`, `SafeLocationScreen`, `SeniorMedicalCardScreen` |
| `Reminder` | Add `remaining_pills INT NULL`, `logged_by VARCHAR(32) NULL`, `logged_by_name VARCHAR(120) NULL` | `FamilyRemindersScreen` (`223:3687` low-stock alert & `familyAssisted` badge) |
| `HealthcareProvider` | Ensure `latitude DOUBLE PRECISION`, `longitude DOUBLE PRECISION`, `specialties TEXT[]` are populated | `HospitalsScreen` & `NextVisitScreen` Google Maps pins |
| `VisitPlan` | Add `reminder_enabled BOOLEAN DEFAULT TRUE`, `companion_name`, `companion_relation`, `companion_phone` | `FamilyVisitsListScreen` (`223:4373`) & `FamilyAddEditVisitScreen` (`223:3805`) |

---

## 7. End-to-End Integration Smoke-Test Checklist (Before Go-Live)

- [ ] **Phone Auth & OTP:** Registering `01001234567` sends 6-digit OTP; `POST /api/auth/verify-otp` returns JWT + `pairing_code`.
- [ ] **Caregiver Link Flow:** Caregiver submits `RFQ-4829` -> Elder sees pending card in `عائلتي` -> Approving adds caregiver to `EmergencyContact` priority list.
- [ ] **Dose Sync & Low Stock:** Elder taps `أخذت الدواء ✓` -> Caregiver's `لوحة الطمأنينة` ring increments in `< 500ms` via Socket.io `reminder_synced` and decrements `remaining_pills`.
- [ ] **Visit Plan Sync:** Caregiver adds/edits visit in `إضافة زيارة طبية` -> Elder's `زيارتي القادمة` updates live with hospital Google Map pin.
- [ ] **SOS Escalation Loop:** Elder triggers SOS -> Caregiver receives `alert_triggered` -> Taps `استجبت — أنا في الطريق` -> Elder screen turns green (`فاطمة في الطريق إليك`) and displays responder route.
- [ ] **AI Voice Loop:** Elder speaks Arabic medication / hospital / way-home query -> FastAPI returns `AiVoiceApiResponse` in `< 2.0s` (`< 800ms` for `EMERGENCY`).
