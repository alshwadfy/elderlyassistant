import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/l10n/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/cubit/auth_cubit.dart';
import '../features/auth/presentation/screens/landing_screen.dart';
import '../features/family/presentation/screens/family_shell_screen.dart';
import '../features/home/presentation/screens/elder_shell_screen.dart';
import '../features/settings/presentation/cubit/app_settings_cubit.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.homeOverride});

  final Widget? homeOverride;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final auth = context.select<AuthCubit, ({bool isAuth, UserRole role})>(
      (cubit) => (isAuth: cubit.state.isAuthenticated, role: cubit.state.role),
    );

    final Widget initialHome;
    if (homeOverride != null) {
      initialHome = homeOverride!;
    } else if (auth.isAuth) {
      initialHome = auth.role == UserRole.family
          ? const FamilyShellScreen()
          : const ElderShellScreen();
    } else {
      initialHome = const LandingScreen();
    }

    return MaterialApp(
      title: 'Rafiq - رفيق',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(
        brightness: Brightness.light,
        highContrast: settings.highContrast,
        letterSpacing: settings.letterSpacing,
        isArabic: settings.isArabic,
      ),
      darkTheme: AppTheme.themeFor(
        brightness: Brightness.dark,
        highContrast: settings.highContrast,
        letterSpacing: settings.letterSpacing,
        isArabic: settings.isArabic,
      ),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(
              mq.textScaler.scale(1.0) * settings.fontScale,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: initialHome,
    );
  }
}
