import 'package:flutter/foundation.dart';

import '../network/rafiq_api_client.dart';
import 'secure_token_storage.dart';

/// Abstracted push notification device registration hook (`POST /api/devices`,
/// `DELETE /api/devices/:deviceId`).
///
/// Decoupled from Firebase SDK initialization so the app compiles and runs
/// cleanly until `google-services.json` / `GoogleService-Info.plist` are added.
class PushDeviceService {
  PushDeviceService({
    required RafiqApiClient apiClient,
    required SecureTokenStorage tokenStorage,
    Future<String?> Function()? pushTokenProvider,
  }) : _apiClient = apiClient,
       _tokenStorage = tokenStorage,
       _pushTokenProvider = pushTokenProvider;

  final RafiqApiClient _apiClient;
  final SecureTokenStorage _tokenStorage;
  final Future<String?> Function()? _pushTokenProvider;

  String? get registeredDeviceId => _tokenStorage.cachedDeviceId;

  String get _platform {
    if (kIsWeb) return 'android';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  /// Registers the FCM/APNs push token (if supplied by `pushTokenProvider`)
  /// with `POST /api/devices` and persists the returned `device_id`.
  Future<String?> registerIfAvailable({String? explicitToken}) async {
    if (!_apiClient.isLiveConfigured) return null;
    final token = explicitToken ?? await _pushTokenProvider?.call();
    if (token == null || token.trim().isEmpty) return null;

    final result = await _apiClient.registerDeviceToken(
      token: token.trim(),
      platform: _platform,
    );
    return result.fold(
      onSuccess: (deviceId) async {
        if (deviceId != null && deviceId.isNotEmpty) {
          await _tokenStorage.saveDeviceId(deviceId);
        }
        return deviceId;
      },
      onFailure: (failure) {
        if (kDebugMode) {
          debugPrint('[PushDeviceService] register failed: ${failure.message}');
        }
        return null;
      },
    );
  }

  /// Unregisters the previously registered `device_id` on logout.
  Future<void> unregisterCurrentDevice() async {
    final deviceId = _tokenStorage.cachedDeviceId;
    if (deviceId == null || deviceId.isEmpty) return;
    if (_apiClient.isLiveConfigured) {
      await _apiClient.unregisterDeviceToken(deviceId);
    }
    await _tokenStorage.saveDeviceId(null);
  }
}
