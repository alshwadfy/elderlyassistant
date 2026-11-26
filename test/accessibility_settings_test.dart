import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/l10n/app_localizations.dart';
import 'package:elderlyassistant/core/network/rafiq_api_client.dart';
import 'package:elderlyassistant/core/theme/app_theme.dart';
import 'package:elderlyassistant/core/widgets/accessibility_floating_button.dart';
import 'package:elderlyassistant/features/check_in/presentation/cubit/daily_check_in_cubit.dart';
import 'package:elderlyassistant/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:elderlyassistant/features/settings/presentation/cubit/app_settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppSettingsCubit, Theme, Persistence & DailyCheckIn', () {
    test('Equatable deduplicates identical state & bounds clamping works', () {
      final cubit = AppSettingsCubit(clock: () => DateTime(2026, 10, 23, 12));
      expect(cubit.state.fontScale, equals(1.0));
      expect(cubit.state.themeMode, equals(ThemeMode.light));

      cubit.increaseFontSize();
      expect(cubit.state.fontScale, equals(1.15));

      cubit.setFontScale(9.0);
      expect(cubit.state.fontScale, equals(1.45));

      cubit.increaseTextSpacing();
      expect(cubit.state.letterSpacing, equals(0.5));

      cubit.toggleHighContrast();
      expect(cubit.state.highContrast, isTrue);

      cubit.resetAccessibility();
      expect(cubit.state.fontScale, equals(1.0));
      expect(cubit.state.letterSpacing, equals(0.0));
      expect(cubit.state.highContrast, isFalse);
      cubit.close();
    });

    test('AppAppearanceMode.auto resolves Dark at night and Light by day', () {
      final nightCubit = AppSettingsCubit(
        clock: () => DateTime(2026, 10, 23, 21, 0),
      );
      expect(nightCubit.state.themeMode, equals(ThemeMode.dark));
      nightCubit.close();

      final dayCubit = AppSettingsCubit(
        clock: () => DateTime(2026, 10, 23, 10, 0),
      );
      expect(dayCubit.state.themeMode, equals(ThemeMode.light));
      dayCubit.close();
    });

    test(
      'REGRESSION P1: AppTheme uses Cairo & zero negative letterSpacing for Arabic ligatures',
      () {
        for (final theme in [
          AppTheme.lightTheme,
          AppTheme.darkTheme,
          AppTheme.lightHighContrastTheme,
          AppTheme.darkHighContrastTheme,
        ]) {
          final styles = [
            theme.textTheme.displayLarge,
            theme.textTheme.displayMedium,
            theme.textTheme.headlineLarge,
            theme.textTheme.headlineMedium,
            theme.textTheme.titleLarge,
            theme.textTheme.bodyLarge,
            theme.textTheme.bodyMedium,
            theme.textTheme.labelLarge,
          ];
          for (final s in styles) {
            expect(s?.fontFamily, equals('Cairo'));
            expect((s?.letterSpacing ?? 0.0) >= 0.0, isTrue);
          }
        }
        expect(
          AppTheme.themeFor(brightness: Brightness.light, highContrast: true),
          equals(AppTheme.lightHighContrastTheme),
        );
      },
    );

    test('persists locale and highContrast in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final repo = SettingsRepositoryImpl(
        preferences: prefs,
        clock: () => DateTime(2026, 10, 23, 10),
      );
      final cubit = AppSettingsCubit(repository: repo);
      cubit.setLocale(const Locale('en'));
      cubit.setHighContrast(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await cubit.close();

      final restored = SettingsRepositoryImpl(
        preferences: prefs,
        clock: () => DateTime(2026, 10, 23, 10),
      ).loadSync();
      expect(restored.locale.languageCode, equals('en'));
      expect(restored.highContrast, isTrue);
    });

    test(
      'NEGATIVE: failed DailyCheckInCubit submission keeps lastSubmittedAt null',
      () async {
        final api = RafiqApiClient(
          apiBaseUrl: 'https://api.example.com',
          client: MockClient((_) async => http.Response('Server Error', 500)),
        );
        final cubit = DailyCheckInCubit(apiClient: api);
        final ok = await cubit.submitCheckIn();
        expect(ok, isFalse);
        expect(cubit.state.lastSubmittedAt, isNull);
        expect(cubit.state.errorMessage, isNotNull);

        await cubit.close();
        api.dispose();
      },
    );

    testWidgets(
      'AccessibilityFloatingButton opens localized AccessibilityMenuSheet',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MaterialApp(
              locale: Locale('en'),
              localizationsDelegates: [AppLocalizations.delegate],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                floatingActionButton: AccessibilityFloatingButton(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(find.byType(AccessibilityMenuSheet), findsOneWidget);
        expect(find.text('Font Size'), findsOneWidget);
        expect(find.text('High Contrast Mode'), findsOneWidget);
        expect(find.text('Read Screen Aloud'), findsOneWidget);
      },
    );
  });
}
