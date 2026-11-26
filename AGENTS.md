# AI Elderly Assistant — Rafiq (رفيق) Flutter Client (`AGENTS.md`)

## Project Context
- Voice-first Dual-Role Flutter mobile app serving **Older Adults** (3-tab Elder UI + raised center Mic FAB) and **Family Caregivers** (4-tab Caregiver Mobile Portal with 15 Figma v4 screens).
- Canonical Figma Design: [رفيق — Rafiq redesign v4 (Frosted Glass)](https://www.figma.com/design/XLkhepKoILMkrrjC8dFREm/%D8%B1%D9%81%D9%8A%D9%82-%E2%80%94-Rafiq-redesign--Day---Night-?node-id=223-2)
  - `223:2 — Rafiq Redesign v4 (Frosted Glass)` (Mobile Senior Rows 0–5 + Mobile Family Caregiver Rows 7, 7B, 7C)
- Backend & AI Integration Specification: `docs/BACKEND_AND_AI_REQUIREMENTS.md` (mirrors `../BACKEND_AND_AI_REQUIREMENTS.md`).

## Build & Verification
- Install dependencies: `flutter pub get`
- Static analysis: `flutter analyze` (must pass with `No issues found!`)
- Automated tests: `flutter test -r expanded` (must pass 100%)
- Run app: `flutter run --dart-define=GOOGLE_MAPS_API_KEY=<KEY>`

## Architecture & State Management
- **Feature-Based Clean Architecture:** `lib/features/<feature>/{domain,data,presentation}` + shared infrastructure in `lib/core/` and root wiring in `lib/app/di/rafiq_app_providers.dart`.
- **Hybrid `flutter_bloc` (`v9.1.1`) + `bloc_concurrency`:**
  - Event-driven `Bloc`s (`EmergencyBloc`, `VoiceAssistantBloc` with `droppable()`) for multi-step async workflows and timers.
  - Lightweight `Cubit`s (`AppSettingsCubit`, `AuthCubit`, `MedicationsCubit`, `HospitalsCubit`, `VisitsCubit`, `FamilyContactsCubit`, `CaregiverRequestsCubit`, `LinkedEldersCubit`, `SelectedElderCubit`, `SeniorMedicalCardCubit`, `SafeZoneCubit`, `FamilyPermissionsCubit`, `FamilyNotificationsCubit`, `FamilyAlertsCubit`, `DailyCheckInCubit`, `WayHomeCubit`, `SocketCubit`) subscribed to synchronous broadcast repository streams (`StreamController.broadcast(sync: true)`).
- **Hardware Services & Tremor Protection:**
  - `RafiqMapView` (`lib/core/maps/rafiq_map_view.dart`): mounts native `GoogleMap` when `GOOGLE_MAPS_API_KEY` is configured on Android/iOS and renders a coordinate-accurate interactive preview in `flutter test` / keyless dev builds.
  - `VibrationService` (`lib/core/services/vibration_service.dart`): custom waveform haptics gated by `pillVibration` (with `forceOnSos: true` for life-critical SOS patterns).
  - `TapThrottle`, `SafeTap`, `SafeNavigator` (`lib/core/widgets/safe_tap.dart`): `500ms` cooldown + async in-flight lock preventing hand-tremor double-taps and duplicate route pushes.

## Accessibility & Typography Rules (Mandatory)
- Bundled offline `Cairo` font (`assets/fonts/`) — **never** apply negative `letterSpacing` (breaks Arabic cursive ligatures).
- Minimum touch target: `48×48 dp` (`56–72 dp` for primary CTAs and SOS controls).
- WCAG AAA contrast (`RafiqColors` `ThemeExtension` supporting Day, Night `#0E1730`, and High-Contrast modes).
- Permanent text labels on all bottom navigation tabs; explicit `Material` ancestor for any `ListTile` / `SwitchListTile` / `CheckboxListTile`.
- Bilingual `AppLocalizations` (`ar` + `en`) across every screen.
