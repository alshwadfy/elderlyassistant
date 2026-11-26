/// Compile-time configuration for Rafiq (رفيق) Backend, AI, Socket & Maps APIs.
///
/// Pass values with `--dart-define`:
/// - `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000`
/// - `flutter run --dart-define=AI_BASE_URL=http://192.168.1.10:8000`
/// - `flutter run --dart-define=SOCKET_URL=http://192.168.1.10:3000`
/// - `flutter run --dart-define=GOOGLE_MAPS_API_KEY=AIzaSy...`
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String aiBaseUrl = String.fromEnvironment('AI_BASE_URL');
  static const String socketUrl = String.fromEnvironment('SOCKET_URL');
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
  );

  static bool get isApiConfigured => apiBaseUrl.isNotEmpty;
  static bool get isAiConfigured => aiBaseUrl.isNotEmpty;
  static bool get isSocketConfigured => socketUrl.isNotEmpty;
  static bool get isGoogleMapsConfigured => googleMapsApiKey.isNotEmpty;
}
