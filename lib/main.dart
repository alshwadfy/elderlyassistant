import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/di/rafiq_app_providers.dart';
import 'core/bloc/rafiq_bloc_observer.dart';
import 'core/services/secure_token_storage.dart';

export 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Bloc.observer = const RafiqBlocObserver();

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Fallback safely to in-memory storage if platform channel is unavailable.
  }

  final tokenStorage = SecureTokenStorage(preferences: prefs);
  try {
    await tokenStorage.hydrate();
  } catch (_) {
    // Fallback safely if secure storage platform channel is unavailable on cold start.
  }

  runApp(
    RafiqAppProviders(
      sharedPreferences: prefs,
      secureTokenStorage: tokenStorage,
      child: const MyApp(),
    ),
  );
}
