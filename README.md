# Rafiq (رفيق) — AI Elderly Assistant (Dual-Role Flutter Client · Figma v4)

A voice-first Dual-Role Flutter mobile application serving both **Older Adults** and **Family Caregivers**, built to the **Figma v4 (`223:2` Frosted Glass)** specification with Google Maps integration, hardware tactile vibrations, hand-tremor double-tap guards, WCAG AAA accessibility, offline `Cairo` Arabic typography, and real-time Socket.io synchronization.

> **Graduation Project** | Alexandria National University  
> **Figma Design (v4 Frosted Glass Day & Night)**: [رفيق — Rafiq redesign v4](https://www.figma.com/design/XLkhepKoILMkrrjC8dFREm/%D8%B1%D9%81%D9%8A%D9%82-%E2%80%94-Rafiq-redesign--Day---Night-?node-id=223-2)  
> **Backend & AI Integration Contract**: [docs/BACKEND_AND_AI_REQUIREMENTS.md](docs/BACKEND_AND_AI_REQUIREMENTS.md)

---

## 🛠️ Tech Stack & Architecture

| Layer | Technology | Usage in Codebase |
| :--- | :--- | :--- |
| **Framework** | Flutter (`Dart ^3.8.1`) | Cross-platform Android & iOS mobile client (+ Desktop/Web preview) |
| **Architecture** | Feature-Based Clean (`domain / data / presentation`) | Pure `Equatable` entities, abstract repositories, sync broadcast streams |
| **State Management** | `flutter_bloc` (`^9.1.1`) + `bloc_concurrency` | `EmergencyBloc`, `VoiceAssistantBloc` (`droppable()`), and reactive `Cubit`s |
| **Maps & Location** | `google_maps_flutter` (`^2.19.0`) + `geolocator` (`^14.1.2`) | `RafiqMapView` (polylines, pins, 150m safe-zone geofence, night map style) |
| **Haptics & Tremor Guard** | `vibration` (`^3.2.1`) + `TapThrottle` / `SafeTap` / `SafeNavigator` | Custom SOS/medicine/navigation waveforms + `500ms` double-tap tremor guard |
| **Networking & Real-Time** | `http` (`^1.3.0`) + `socket_io_client` (`^3.0.2`) | Pooled `RafiqApiClient` (`Result<T>`) + `SocketService` live event streams |
| **Persistence & L10n** | `shared_preferences` (`^2.5.3`) + `AppLocalizations` | Persisted session/accessibility + full Arabic (RTL) & English switching |

---

## ✨ Implemented Modules (`lib/features/`)

1. **`auth/` (Figma v4 Phone-First)** — Frosted-sky Landing, Phone + Password Login (`223:52`), Dual-Role Phone Registration (`223:166`), 6-Box SMS OTP Verification (`223:238`), Phone Password Recovery (`223:134`), Permissions & Privacy (`223:281`), and Voice Persona Onboarding (`223:879`).
2. **`home/`** — Elder 3-tab shell (`الرئيسية | اسأل مساعدك 🎙 | حسابي`) with top-bar SOS pill, frosted hero due-medication card, 2×2 quick actions, and daily schedule (`223:343`).
3. **`voice_assistant/`** — Conversational Arabic/English assistant handling all 8 intents (`LOG_DOSE`, `CREATE_REMINDER`, `CHECK_REMINDERS`, `FIND_HOSPITAL`, `CALL_FAMILY`, `WAY_HOME`, `EMERGENCY`, `GENERAL_QUESTION`).
4. **`medications/`** — Segmented Medication & Routine manager (`اليوم | كل الأدوية | السجل`) with bottle pill stock tracking, low-stock alerts, and `DoseLoggedBy.familyAssisted` audit tags.
5. **`emergency/`** — 15-second cancelable SOS countdown with `sosTick` / `sosCriticalAlert` hardware vibrations, live Google Maps GPS sharing, race-safe cancellation, and sequential priority escalation (`1. فاطمة -> 2. طارق -> 3. منى`).
6. **`healthcare/` & `way_home/`** — Google Maps Nearby Hospitals (`223:436`), Next Visit (`223:989`), and step-by-step Way Home walking polyline guidance (`117:1608`).
7. **`family/` (All 15 Figma v4 Caregiver Screens)** — Reassurance Dashboard (`لوحة الطمأنينة` `223:3584` with `2×2` Bento grid & elder switcher), Medications & Stock Manager (`223:3687`), Add/Edit Medication (`223:4313`), Medical Visits List (`223:4373`), Add/Edit Visit (`223:3805`), Incoming SOS (`223:3876`), Active SOS Driving Route (`223:4511`), Safe Location Geofence (`117:4763`), Weekly Report (`223:4041`), 4-Tab Notifications Center (`223:4237`), Priority Reordering & Permissions (`223:3924`), Account Linking (`223:4176`), Senior Medical Card & Editor (`223:4587` / `223:4930`), and Caregiver Settings (`223:4636`).
8. **`settings/`** — Profile, Auto/Day/Night Appearance, Font & High-Contrast preview, Voice Persona & Speed, and Medicine Alert vibration testing.

---

## 🚀 Verification & Run

```bash
flutter pub get
flutter analyze
flutter test -r expanded
flutter run --dart-define=GOOGLE_MAPS_API_KEY=<YOUR_KEY>
```
