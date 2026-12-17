import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// Canonical Al-Agami (Al-Bitash, Alexandria) home coordinates (`العجمي (البيطاش)، الإسكندرية`).
  static const GeoPoint agamiHome = GeoPoint(31.0950, 29.7610);

  /// Elder walking starting point ~600m southwest of Al-Agami home.
  static const GeoPoint agamiWalkStart = GeoPoint(31.0910, 29.7575);

  /// Caregiver driving position ~2.4km away (`في الطريق للوالد`).
  static const GeoPoint caregiverApproachStart = GeoPoint(31.1040, 29.7740);

  /// Legacy Heliopolis reference kept for map coordinate compatibility.
  static const GeoPoint heliopolisHome = agamiHome;

  /// Legacy walking start alias.
  static const GeoPoint heliopolisWalkStart = agamiWalkStart;

  @override
  List<Object?> get props => [latitude, longitude];
}

/// Opt-in Geolocation wrapper around `package:geolocator`.
///
/// Honors Rafiq's privacy-first rule ("Location while using the app only") and
/// falls back deterministically to Heliopolis coordinates when permissions are
/// denied, GPS is off, or running in widget/unit tests.
class LocationService {
  LocationService({Future<GeoPoint?> Function()? positionProvider})
    : _positionProvider = positionProvider;

  static final LocationService _fallbackInstance = LocationService();

  static LocationService of(BuildContext context) {
    try {
      return RepositoryProvider.of<LocationService>(context, listen: false);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  final Future<GeoPoint?> Function()? _positionProvider;

  bool get _supportsGeolocator {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<GeoPoint> getCurrentOrFallback({
    GeoPoint fallback = GeoPoint.heliopolisHome,
    bool locationConsentEnabled = true,
  }) async {
    if (!locationConsentEnabled) return fallback;

    if (_positionProvider != null) {
      final custom = await _positionProvider();
      return custom ?? fallback;
    }

    if (!_supportsGeolocator) return fallback;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return fallback;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return fallback;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return GeoPoint(pos.latitude, pos.longitude);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[LocationService] Falling back to default coordinates: $e');
      }
      return fallback;
    }
  }
}
