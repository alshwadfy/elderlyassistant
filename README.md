# Rafiq (رفيق) — AI Elderly Assistant (Dual-Role Flutter Client · Figma Final)

A voice-first Dual-Role Flutter mobile application serving both **Older Adults** and **Family Caregivers**, built to the **Figma Final (`#1411:6343` Rafiq — High-Fidelity)** specification and `02_Rafiq_Single_Source_of_Truth.md`, with **Al-Hagah Nadia Saeed (`elder_nadia`, Al-Agami, Alexandria)** as the canonical demo persona, Google Maps integration, offline Native OS TTS, Medicine Box OCR scanning, hardware tactile vibrations, hand-tremor double-tap guards, WCAG AAA accessibility, offline `Cairo` Arabic typography, and real-time Socket.io synchronization.

> **Graduation Project** | Alexandria National University  
> **Figma Design (`Rafiq — High-Fidelity Final`)**: [Rafiq — High-Fidelity (Final)](https://www.figma.com/design/XLkhepKoILMkrrjC8dFREm/%D8%B1%D9%81%D9%8A%D9%82-%E2%80%94-Rafiq-redesign--Day---Night-?node-id=1411-6343)  
> **Master Reference & API Contract**: [../documentation_rafiq/05_Master_Reference/02_Rafiq_Single_Source_of_Truth.md](../documentation_rafiq/05_Master_Reference/02_Rafiq_Single_Source_of_Truth.md)

---

## Architecture Highlights

- **Single Node.js API Gateway:** Mobile connects exclusively to the Node.js backend (`API_BASE_URL`). `AI_BASE_URL` has been removed; all AI Voice, Symptom Guidance, and Medicine Box OCR calls route through Node.js.
- **No Background Geofencing:** Continuous background safe-zone geofencing and radius breach alerts (`100m/150m/250m`) were removed in favor of an explicit on-demand **Home Address (`عنوان المنزل`)** editor paired with opt-in SOS/Way-Home GPS sharing.

---

## Tech Stack & Architecture

| Layer | Technology | Usage in Codebase |
| :--- | :--- | :--- |
| **Framework** | Flutter (`Dart ^3.8.1`) | Cross-platform Android & iOS mobile client (+ Desktop/Web preview) |
| **Architecture** | Feature-Based Clean (`domain / data / presentation`) | Pure `Equatable` entities, abstract repositories, sync broadcast streams |
| **State Management** | `flutter_bloc` (`^9.1.1`) + `bloc_concurrency` | `EmergencyBloc`, `VoiceAssistantBloc` (`droppable()`), and reactive `Cubit`s |
| **Maps & Location** | `google_maps_flutter` (`^2.19.0`) + `geolocator` (`^14.1.2`) | `RafiqMapView` (Al-Agami coordinates, walking/driving polylines, night map style) |
| **OCR & Offline TTS** | `image_picker` (`^1.1.2`) + `flutter_tts` (`^4.2.0`) | Medicine Box OCR photo scan + Offline Native OS Medical Card read-aloud |
| **Haptics & Tremor Guard** | `vibration` (`^3.2.1`) + `TapThrottle` / `SafeTap` / `SafeNavigator` | Custom SOS/medicine/navigation waveforms + `500ms` double-tap tremor guard |
| **Voice & Offline Alarms** | `record` (`^6.0.0`), `audioplayers` (`^6.4.0`), `flutter_local_notifications` (`^19.0.0`) | RAM-only WAV PCM16 16kHz mono voice recording, `POST /api/voice/tts` playback, offline daily medication alarms |
| **Networking & Real-Time** | `http` (`^1.3.0`), `http_parser` (`^4.1.2`), `uuid` (`^4.5.1`), `socket_io_client` (`^3.0.2`) | Reactive JWT + `401` refresh interceptor, UUIDv4 `Idempotency-Key`, authenticated `SocketService` with infinite backoff |
| **Persistence & L10n** | `flutter_secure_storage` (`^11.2.0`), `shared_preferences` (`^2.5.3`), `AppLocalizations` | Secure JWT/refresh/pairing storage, offline Medical Card & daily reminders cache, hydration/movement habits, full `ar`/`en` |

---

## Implemented Modules (`lib/features/`)

1. **`auth/`** — Frosted-sky Landing, 3-Step Branded Intro Onboarding (`1411:6569`/`6585`/`6619`), Phone + Password Login (`1411:6430`), Dual-Role Registration, 6-Box SMS OTP Verification, Set New Password (`1411:6504`), Permissions & Privacy, and Voice Persona Onboarding.
2. **`home/`** — Elder 3-tab shell (`الرئيسية | اسأل مساعدك 🎙 | حسابي`) with 1-tap `تباين عالٍ` Solid High-Contrast toggle pill, active `PlatformBroadcastBanner` (`#21`), top-bar SOS pill, due-medication hero card, `سجلاتي` shortcut, and daily schedule.
3. **`voice_assistant/`** — 10-intent Arabic/English conversational assistant including safe non-pharmacological `SYMPTOM_GUIDANCE` (`1411:7208`, zero drug names + disclaimer), `< 800ms` Red-Flag chest-pain/breathing SOS escalation, `ASK_IF_HELP_NEEDED`, `OS-1` dosage refusal naming treating physician (`د. كريم منصور`), `needs_info` choice pills (`1411:7020`), and offline recovery actions.
4. **`medications/` & `wellness/`** — Unified 4-tab **`سجلاتي`** (`الأدوية | الماء | الحركة | المواعيد`), bottle pill stock tracking, low-stock warnings, `IncomingMedAlarmScreen` (`1411:8611` Take Now / Snooze 10 min / Skip), and persisted Hydration + Light Movement habit tracking.
5. **`emergency/`** — **15-second** cancelable Elder SOS countdown, safe cancellation confirmation (`SosCancelledScreen` `1411:7726` differentiating pre-dispatch vs already-dispatched cancel), sequential `1 -> 2 -> 3` priority escalation (`12s` per contact on backend), all-contacts-exhausted fallback (`SosExhaustedView` `1411:7763` with inline Medical Card & `123` EMS dialer), live GPS logging (`POST /api/locations/log`), and caregiver auto-push `FamilyIncomingSosScreen`.
6. **`healthcare/` & `way_home/`** — Caregiver-saved private Al-Agami hospitals (`1411:7835` with `طوارئ 24 ساعة` 24h filter), Next Visit (`د. كريم منصور` at `مستشفى العجمي النموذجي`), step-by-step Way Home walking guidance, and `WayHomeArrivedScreen` (`1411:7646`).
7. **`family/` (Figma Final Caregiver Portal & Revoke Access)** — Overview dashboard, unified 3-tab **`سجلات الوالد`** (`الأدوية | الماء | الحركة`), Medicine Box OCR Scanner (`1411:12102`) + upgraded Add Medication form (`1411:12025`), Home Address editor (`1411:12214`), Multi-Doctor Medical Card & Editor (`1411:12359`/`12438`) with allergy severities & accessibility care profile, Revoke Caregiver Access (`1411:8576`), and Support Reports to Admin (`#20`, `1411:12668`).
8. **`settings/`** — Profile, Read-Only Offline Elder Medical Card (`1411:8539`) with Native OS TTS overlay (`1411:23807`), Auto/Day/Night/High-Contrast themes, Voice Persona & Speed, and Medicine Alert vibration + alarm preview.

---

## Verification & Run

```bash
flutter pub get
flutter analyze
flutter test -r expanded
flutter run --dart-define=GOOGLE_MAPS_API_KEY=<YOUR_KEY>
```
