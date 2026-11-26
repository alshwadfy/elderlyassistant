import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/di/rafiq_app_providers.dart';
import 'core/bloc/rafiq_bloc_observer.dart';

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

  runApp(RafiqAppProviders(sharedPreferences: prefs, child: const MyApp()));
}
