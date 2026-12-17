# AI Elderly Assistant — Rafiq (رفيق) Flutter Client (`AGENTS.md`)

## Project Context
- Voice-first Dual-Role Flutter mobile app serving **Older Adults** (3-tab Elder UI + raised center Mic FAB) and **Family Caregivers** (4-tab Caregiver Mobile Portal aligned with Figma Final).
- Canonical Figma Design: [Rafiq — High-Fidelity (Final)](https://www.figma.com/design/XLkhepKoILMkrrjC8dFREm/%D8%B1%D9%81%D9%8A%D9%82-%E2%80%94-Rafiq-redesign--Day---Night-?node-id=1411-6343)
  - `#1411:6343 — Rafiq — High-Fidelity (Final)` (replaces legacy v4 `223:2`)
- Canonical Demo Persona: **Al-Hagah Nadia Saeed (`elder_nadia`, 69y, Al-Agami / Al-Bitash, Alexandria)** alongside linked elders **Kamal Farouk (`elder_kamal`)** and **Soad Mahmoud (`elder_soad`)**, primary caregiver **Fatima Hassan (`caregiver_fatima`)**, and 3 private Al-Agami hospitals (`مستشفى العجمي النموذجي`, `مستشفى الأمل التخصصي`, `مركز النور الطبي`).
- Single API Gateway Architecture: Mobile communicates **only** with the Node.js backend via `API_BASE_URL` (legacy `AI_BASE_URL` was removed; all AI/Voice/OCR routes proxy through Node.js). Background safe-zone geofencing and radius alerts were removed (`SafeLocationScreen` is strictly Home Address management `عنوان المنزل`).
- Master Reference & API Specification: `../documentation_rafiq/05_Master_Reference/02_Rafiq_Single_Source_of_Truth.md` and `../documentation_rafiq/06_Engineering_and_AI_Guides/final_endpoints.md`.

## Build & Verification
- Install dependencies: `flutter pub get`
- Static analysis: `flutter analyze` (must pass with `No issues found!`)
- Automated tests: `flutter test -r expanded` (must pass 100%)
- Run app: `flutter run --dart-define=GOOGLE_MAPS_API_KEY=<KEY> --dart-define=API_BASE_URL=<NODE_URL>`

## Architecture & State Management
- **Feature-Based Clean Architecture:** `lib/features/<feature>/{domain,data,presentation}` + shared infrastructure in `lib/core/` and root wiring in `lib/app/di/rafiq_app_providers.dart`.
- **Hybrid `flutter_bloc` (`v9.1.1`) + `bloc_concurrency`:**
  - Event-driven `Bloc`s (`EmergencyBloc` with 15s Elder cancel countdown + 12s per-contact SOS escalation, `VoiceAssistantBloc` with `droppable()` covering 10 intents including `SYMPTOM_GUIDANCE` and live RAM-only WAV PCM16 16kHz mono voice capture) for multi-step async workflows and timers.
  - Lightweight `Cubit`s (`AppSettingsCubit`, `AuthCubit`, `MedicationsCubit`, `WellnessCubit`, `HospitalsCubit`, `VisitsCubit`, `FamilyContactsCubit`, `CaregiverRequestsCubit`, `LinkedEldersCubit`, `SelectedElderCubit`, `SeniorMedicalCardCubit`, `SafeZoneCubit`, `FamilyPermissionsCubit`, `FamilyNotificationsCubit`, `FamilyAlertsCubit`, `SupportReportsCubit`, `PlatformBroadcastsCubit`, `DailyCheckInCubit`, `WayHomeCubit`, `SocketCubit`) subscribed to synchronous broadcast repository streams (`StreamController.broadcast(sync: true)`).
- **Hardware, Networking & Tremor Protection:**
  - `RafiqApiClient` (`lib/core/network/rafiq_api_client.dart`): reactive JWT `Authorization: Bearer`, `401` single-retry refresh (`POST /api/auth/refresh`), strict UUIDv4 `Idempotency-Key` preserved across retries, top-level JSON array decoding, full REST parity with `final_endpoints.md`.
  - `SecureTokenStorage` (`lib/core/services/secure_token_storage.dart`), `PushDeviceService` (`lib/core/services/push_device_service.dart`), `LocalNotificationService` (`lib/core/services/local_notification_service.dart`), and `VoiceAudioService` (`lib/core/services/voice_audio_service.dart`): secure token storage, push device registration hook, offline local medication alarms, and RAM-only WAV PCM16 16kHz mono recording/playback (all test-guarded against `MissingPluginException`).
  - `RafiqMapView` (`lib/core/maps/rafiq_map_view.dart`): mounts native `GoogleMap` when `GOOGLE_MAPS_API_KEY` is configured on Android/iOS and renders a coordinate-accurate interactive preview in `flutter test` / keyless dev builds.
  - `TtsService` (`lib/core/services/tts_service.dart`): offline Native OS TTS wrapper (`flutter_tts`) for reading Emergency Medical Cards aloud without network, guarded against `MissingPluginException` in headless tests.
  - `MedicineScannerService` (`lib/core/services/medicine_scanner_service.dart`): wraps `ImagePicker` (`maxWidth: 1024, imageQuality: 80`) for Medicine Box OCR scans with demo fallback.
  - `VibrationService` (`lib/core/services/vibration_service.dart`): custom waveform haptics gated by `pillVibration` (with `forceOnSos: true` for life-critical SOS patterns).
  - `TapThrottle`, `SafeTap`, `SafeNavigator` (`lib/core/widgets/safe_tap.dart`): `500ms` cooldown + async in-flight lock preventing hand-tremor double-taps and duplicate route pushes.

## Accessibility & Typography Rules (Mandatory)
- Bundled offline `Cairo` font (`assets/fonts/`) — **strictly lock Arabic `letterSpacing` to `0.0`** (any non-zero `letterSpacing` breaks Arabic cursive ligatures; text-spacing preference translates to line-height relief for Arabic).
- Minimum touch target: `48×48 dp` (`56–72 dp` for primary CTAs and SOS controls).
- WCAG AAA contrast (`RafiqColors` `ThemeExtension` supporting Day, Night `#0E1730`, and 1-tap High-Contrast `تباين عالٍ` Solid Mode).
- Permanent text labels on all bottom navigation tabs; explicit `Material` ancestor for any `ListTile` / `SwitchListTile` / `CheckboxListTile`.
- Bilingual `AppLocalizations` (`ar` + `en`) across every screen.
