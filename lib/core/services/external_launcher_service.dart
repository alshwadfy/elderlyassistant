import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

/// Safe external dialer & maps URL launcher for Rafiq (رفيق).
///
/// Attempts native `tel:` or `https://www.google.com/maps/...` launch and
/// returns `false` cleanly (never throwing uncaught platform exceptions) when
/// running on emulators, desktop, or `flutter test`.
class ExternalLauncherService {
  ExternalLauncherService({Future<bool> Function(Uri uri)? launchFn})
    : _launchFn = launchFn;

  static final ExternalLauncherService _fallbackInstance =
      ExternalLauncherService();

  static ExternalLauncherService of(BuildContext context) {
    try {
      return RepositoryProvider.of<ExternalLauncherService>(
        context,
        listen: false,
      );
    } catch (_) {
      return _fallbackInstance;
    }
  }

  final Future<bool> Function(Uri uri)? _launchFn;
  final List<Uri> _launchedUris = <Uri>[];

  List<Uri> get launchedUris => List<Uri>.unmodifiable(_launchedUris);

  Future<bool> dialPhone(String rawPhone) async {
    final cleaned = rawPhone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: cleaned);
    return _launch(uri);
  }

  Future<bool> openGoogleMapsDirections({
    required double destLat,
    required double destLng,
    String travelMode = 'walking',
  }) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destLat,$destLng&travelmode=$travelMode',
    );
    return _launch(uri);
  }

  Future<bool> _launch(Uri uri) async {
    _launchedUris.add(uri);
    try {
      if (_launchFn != null) {
        return await _launchFn(uri);
      }
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ExternalLauncherService] Could not launch $uri: $e');
      }
      return false;
    }
  }
}
