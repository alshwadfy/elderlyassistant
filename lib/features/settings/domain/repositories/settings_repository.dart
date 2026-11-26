import '../entities/app_settings.dart';

/// Contract for persisting user accessibility, theme, language, and alert settings.
abstract interface class SettingsRepository {
  AppSettingsState loadSync();
  Future<void> save(AppSettingsState state);
}
