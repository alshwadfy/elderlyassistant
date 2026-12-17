import 'dart:async';

import 'package:elderlyassistant/app/app.dart';
import 'package:elderlyassistant/app/di/rafiq_app_providers.dart';
import 'package:elderlyassistant/core/maps/rafiq_map_view.dart';
import 'package:elderlyassistant/core/services/location_service.dart';
import 'package:elderlyassistant/core/services/vibration_service.dart';
import 'package:elderlyassistant/core/utils/validators.dart';
import 'package:elderlyassistant/core/widgets/rafiq_frosted_widgets.dart';
import 'package:elderlyassistant/core/widgets/safe_tap.dart';
import 'package:elderlyassistant/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:elderlyassistant/features/auth/presentation/screens/register_screen.dart';
import 'package:elderlyassistant/features/auth/presentation/screens/verify_code_screen.dart';
import 'package:elderlyassistant/features/family/presentation/cubit/family_cubits.dart';
import 'package:elderlyassistant/features/family/presentation/screens/safe_location_screen.dart';
import 'package:elderlyassistant/features/healthcare/presentation/screens/hospitals_screen.dart';
import 'package:elderlyassistant/features/way_home/presentation/screens/way_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VibrationService Tactile Haptics & Gating', () {
    test(
      'POSITIVE: executes waveform patterns when hardware vibrator is present',
      () async {
        final calls = <({int duration, List<int> pattern})>[];
        var cancelled = false;
        final service = VibrationService(
          isEnabledProvider: () => true,
          hasVibratorFn: () async => true,
          vibrateFn:
              ({
                int duration = 50,
                List<int> pattern = const [],
                List<int> intensities = const [],
              }) async {
                calls.add((duration: duration, pattern: pattern));
              },
          cancelFn: () async => cancelled = true,
        );

        await service.tap();
        await service.confirm();
        await service.medicineReminder();
        await service.navigationStep();
        await service.sosCriticalAlert();
        await service.cancel();

        expect(
          service.recordedHistory,
          equals([
            HapticPattern.tap,
            HapticPattern.confirm,
            HapticPattern.medicineReminder,
            HapticPattern.navigationStep,
            HapticPattern.sosCriticalAlert,
          ]),
        );
        expect(calls.length, equals(5));
        expect(calls.first.duration, equals(22));
        expect(calls[1].pattern, isNotEmpty);
        expect(cancelled, isTrue);
      },
    );

    test(
      'NEGATIVE: disabling pillVibration suppresses routine haptics while SOS critical alerts still fire',
      () async {
        final service = VibrationService(
          isEnabledProvider: () => false,
          hasVibratorFn: () async => true,
          vibrateFn:
              ({
                int duration = 50,
                List<int> pattern = const [],
                List<int> intensities = const [],
              }) async {},
        );

        await service.tap();
        await service.confirm();
        await service.medicineReminder();
        expect(service.recordedHistory, isEmpty);

        // Life-critical SOS patterns MUST still fire even when routine vibration is off
        await service.sosTick();
        await service.sosCriticalAlert();
        expect(
          service.recordedHistory,
          equals([HapticPattern.sosTick, HapticPattern.sosCriticalAlert]),
        );
      },
    );
  });

  group('Double-Tap Tremor Protection (TapThrottle, SafeTap, SafeNavigator)', () {
    test(
      'TapThrottle rejects rapid synchronous double-taps within cooldown window',
      () {
        var now = DateTime(2026, 10, 23, 10, 0, 0);
        final throttle = TapThrottle(
          cooldown: const Duration(milliseconds: 500),
          clock: () => now,
        );

        var count = 0;
        expect(throttle.run(() => count++), isTrue);
        // 120ms later (accidental hand tremor) -> rejected!
        now = now.add(const Duration(milliseconds: 120));
        expect(throttle.run(() => count++), isFalse);
        expect(count, equals(1));

        // 600ms later -> accepted!
        now = now.add(const Duration(milliseconds: 500));
        expect(throttle.run(() => count++), isTrue);
        expect(count, equals(2));
      },
    );

    test(
      'TapThrottle.runAsync blocks overlapping async calls and unlocks even on failure',
      () async {
        var now = DateTime(2026, 10, 23, 10, 0, 0);
        final throttle = TapThrottle(
          cooldown: const Duration(milliseconds: 500),
          clock: () => now,
        );
        final completer = Completer<void>();
        var invocations = 0;

        final first = throttle.runAsync(() async {
          invocations++;
          await completer.future;
        });
        // Even if cooldown elapsed, while first Future is in flight second tap MUST be ignored
        now = now.add(const Duration(seconds: 2));
        final second = await throttle.runAsync(() async {
          invocations++;
        });
        expect(second, isNull);
        expect(invocations, equals(1));

        completer.complete();
        await first;

        // Advance clock past cooldown; throwing inside runAsync must still unlock _isBusy
        now = now.add(const Duration(seconds: 2));
        await expectLater(
          () => throttle.runAsync<void>(() async => throw StateError('boom')),
          throwsStateError,
        );
        expect(throttle.isBusy, isFalse);
      },
    );

    testWidgets(
      'SafeTap & SafeNavigator prevent duplicate screen pushes on rapid double-tap',
      (tester) async {
        SafeNavigator.resetForTest();
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: SafeTap(
                    onTap: () {
                      SafeNavigator.push<void>(
                        ctx,
                        Scaffold(
                          appBar: AppBar(title: const Text('Target Screen')),
                        ),
                      );
                    },
                    child: const Text('Open Once'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Simulate rapid double-tap on the button
        await tester.tap(find.text('Open Once'));
        await tester.tap(find.text('Open Once'), warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(find.text('Target Screen'), findsOneWidget);
        // Single pop returns directly to home (proves only 1 route was pushed!)
        Navigator.of(tester.element(find.text('Target Screen'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Open Once'), findsOneWidget);
      },
    );
  });

  group('Google Maps (RafiqMapView) & v4 Phone Auth', () {
    test(
      'RafiqMapView builds GoogleMap Marker, Polyline, and Circle objects',
      () {
        const mapWidget = RafiqMapView(
          center: GeoPoint.agamiHome,
          markers: [
            RafiqMapMarker(
              id: 'home',
              point: GeoPoint.agamiHome,
              title: 'المنزل',
              isHome: true,
            ),
            RafiqMapMarker(
              id: 'elder',
              point: GeoPoint.agamiWalkStart,
              title: 'نادية',
              isElder: true,
            ),
          ],
          routes: [
            RafiqMapRoute(
              id: 'walk_route',
              points: [GeoPoint.agamiWalkStart, GeoPoint.agamiHome],
              color: Colors.blue,
            ),
          ],
          zones: [
            RafiqMapZone(
              id: 'safe_zone',
              center: GeoPoint.agamiHome,
              radiusMeters: 150,
              strokeColor: Colors.green,
              fillColor: Colors.greenAccent,
            ),
          ],
        );

        final markers = mapWidget.buildGoogleMarkers();
        final polylines = mapWidget.buildGooglePolylines();
        final circles = mapWidget.buildGoogleCircles();

        expect(markers.length, equals(2));
        expect(
          markers
              .firstWhere((m) => m.markerId.value == 'home')
              .position
              .latitude,
          closeTo(31.0950, 0.0001),
        );
        expect(polylines.single.points.length, equals(2));
        expect(circles.single.radius, equals(150.0));
      },
    );

    testWidgets(
      'WayHomeScreen & HospitalsScreen render RafiqMapView and advance route steps',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(child: MyApp(homeOverride: WayHomeScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RafiqMapView), findsOneWidget);
        expect(find.textContaining('امشِ للأمام'), findsOneWidget);

        await tester.tap(find.text('تقدّم خطوة'));
        await tester.pumpAndSettle();
        expect(find.textContaining('انعطف يميناً'), findsOneWidget);

        await tester.pumpWidget(
          const RafiqAppProviders(
            child: MyApp(homeOverride: HospitalsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RafiqMapView), findsOneWidget);
        expect(find.text('مستشفى العجمي النموذجي'), findsOneWidget);
      },
    );

    test(
      'Validators accept Western & Arabic-Indic Egyptian phone numbers and reject invalid ones',
      () {
        expect(Validators.isValidPhone('0100 123 4567'), isTrue);
        expect(Validators.isValidPhone('٠١٠٠١٢٣٤٥٦٧'), isTrue);
        expect(Validators.isValidPhone('+20 11 9876 5432'), isTrue);
        expect(Validators.isValidPhone('12345'), isFalse);
        expect(Validators.isValidPhone('abc@example.com'), isFalse);
        expect(Validators.isValidSixDigitCode('482910'), isTrue);
        expect(Validators.isValidSixDigitCode('48291'), isFalse);
      },
    );

    testWidgets(
      'RegisterScreen v4 phone flow routes into 6-box VerifyCodeScreen',
      (tester) async {
        await tester.pumpWidget(
          const RafiqAppProviders(child: MyApp(homeOverride: RegisterScreen())),
        );
        await tester.pumpAndSettle();

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'محمود حسن');
        await tester.enterText(fields.at(1), '01005556677');
        await tester.enterText(fields.at(2), 'password123');

        final submitBtn = find.byType(RafiqGradientButton);
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.byType(VerifyCodeScreen), findsOneWidget);
        expect(find.text('تأكيد رقم الهاتف'), findsOneWidget);
      },
    );

    testWidgets(
      'POSITIVE: RafiqMapView emits onTapLatLng and SafeLocationScreen GPS button updates home coordinates without overwriting AuthCubit.homeAddress',
      (tester) async {
        GeoPoint? tappedPoint;
        await tester.pumpWidget(
          RafiqAppProviders(
            child: MaterialApp(
              home: Scaffold(
                body: RafiqMapView(
                  center: GeoPoint.agamiHome,
                  showMyLocationDot: true,
                  onTapLatLng: (pt) => tappedPoint = pt,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(RafiqMapView));
        await tester.pumpAndSettle();
        expect(tappedPoint, isNotNull);

        await tester.pumpWidget(
          RafiqAppProviders(
            locationService: LocationService(
              positionProvider: () async => const GeoPoint(31.1122, 29.7788),
            ),
            child: const MyApp(homeOverride: SafeLocationScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final authCubit = BlocProvider.of<AuthCubit>(
          tester.element(find.byType(SafeLocationScreen)),
        );
        final originalAuthAddress = authCubit.state.homeAddress;

        final gpsBtn = find.byKey(const Key('use_current_gps_home_btn'));
        await tester.ensureVisible(gpsBtn);
        await tester.tap(gpsBtn);
        await tester.pumpAndSettle();

        final zoneCubit = BlocProvider.of<SafeZoneCubit>(
          tester.element(find.byType(SafeLocationScreen)),
        );
        final updated = zoneCubit.zoneFor('elder_nadia');
        expect(updated.centerLat, closeTo(31.1122, 0.0001));
        expect(updated.centerLng, closeTo(29.7788, 0.0001));
        expect(authCubit.state.homeAddress, equals(originalAuthAddress));
      },
    );

    testWidgets(
      'NEGATIVE: SafeLocationScreen GPS button preserves fallback coordinates cleanly when LocationService returns null',
      (tester) async {
        await tester.pumpWidget(
          RafiqAppProviders(
            locationService: LocationService(positionProvider: () async => null),
            child: const MyApp(homeOverride: SafeLocationScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final zoneCubit = BlocProvider.of<SafeZoneCubit>(
          tester.element(find.byType(SafeLocationScreen)),
        );
        final before = zoneCubit.zoneFor('elder_nadia');

        final gpsBtn = find.byKey(const Key('use_current_gps_home_btn'));
        await tester.ensureVisible(gpsBtn);
        await tester.tap(gpsBtn);
        await tester.pumpAndSettle();

        final after = zoneCubit.zoneFor('elder_nadia');
        expect(after.centerLat, equals(before.centerLat));
        expect(after.centerLng, equals(before.centerLng));
      },
    );

    test(
      'POSITIVE & NEGATIVE: RafiqMapView builds OpenStreetMap Marker/Polyline/CircleMarker objects cleanly and skips <2-point routes',
      () {
        const mapWidget = RafiqMapView(
          center: GeoPoint.agamiHome,
          markers: [
            RafiqMapMarker(
              id: 'home',
              point: GeoPoint.agamiHome,
              title: 'المنزل',
              isHome: true,
            ),
          ],
          routes: [
            RafiqMapRoute(
              id: 'valid_walk',
              points: [GeoPoint.agamiWalkStart, GeoPoint.agamiHome],
              color: Colors.blue,
            ),
            RafiqMapRoute(
              id: 'invalid_single_point',
              points: [GeoPoint.agamiHome],
              color: Colors.red,
            ),
          ],
          zones: [
            RafiqMapZone(
              id: 'zone_1',
              center: GeoPoint.agamiHome,
              radiusMeters: 150,
            ),
          ],
        );

        final osmMarkers = mapWidget.buildOsmMarkers();
        final osmPolylines = mapWidget.buildOsmPolylines();
        final osmCircles = mapWidget.buildOsmCircles();

        expect(osmMarkers.length, equals(1));
        expect(osmMarkers.single.point.latitude, closeTo(31.0950, 0.0001));
        // Negative assertion: <2-point route is excluded cleanly
        expect(osmPolylines.length, equals(1));
        expect(osmPolylines.single.points.length, equals(2));
        expect(osmCircles.single.radius, equals(150.0));
        expect(osmCircles.single.useRadiusInMeter, isTrue);
      },
    );
  });
}
