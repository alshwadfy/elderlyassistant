import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../error/app_failure.dart';
import '../network/rafiq_api_client.dart';

/// 4-field OCR result extracted strictly from a printed Egyptian medicine box
/// (`POST /api/reminders/scan-box` -> `POST /ai/scan-medication`).
///
/// Clinical safety (`OS-1`): AI never guesses daily frequency, meal timing, or
/// prescriptions; caregiver verifies all extracted fields before saving.
class MedicineBoxScanResult extends Equatable {
  const MedicineBoxScanResult({
    required this.detected,
    this.nameAr,
    this.nameEn,
    this.strength,
    this.form = 'tablet',
    this.pillsPerBox,
    this.confidence = 'high',
  });

  final bool detected;
  final String? nameAr;
  final String? nameEn;
  final String? strength;
  final String form;
  final int? pillsPerBox;
  final String confidence;

  String get displayName {
    final ar = nameAr?.trim() ?? '';
    final en = nameEn?.trim() ?? '';
    if (ar.isNotEmpty && en.isNotEmpty) return '$ar ($en)';
    if (ar.isNotEmpty) return ar;
    if (en.isNotEmpty) return en;
    return '';
  }

  String formLabel({required bool isArabic}) {
    return switch (form) {
      'tablet' => isArabic ? 'أقراص (Tablet)' : 'Tablets',
      'capsule' => isArabic ? 'كبسولات (Capsule)' : 'Capsules',
      'syrup' => isArabic ? 'شراب (Syrup)' : 'Syrup',
      'drops' => isArabic ? 'قطرة (Drops)' : 'Drops',
      'injection' => isArabic ? 'حقنة (Injection)' : 'Injection',
      _ => isArabic ? 'دواء (Other)' : 'Other',
    };
  }

  factory MedicineBoxScanResult.fromJson(Map<String, dynamic> json) {
    final rawPills = json['pills_per_box'];
    return MedicineBoxScanResult(
      detected: json['detected'] == true,
      nameAr: json['name_ar']?.toString(),
      nameEn: json['name_en']?.toString(),
      strength: json['strength']?.toString(),
      form: (json['form'] ?? 'tablet').toString(),
      pillsPerBox: rawPills is int
          ? rawPills
          : int.tryParse(rawPills?.toString() ?? ''),
      confidence: (json['confidence'] ?? 'low').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'detected': detected,
    'name_ar': nameAr,
    'name_en': nameEn,
    'strength': strength,
    'form': form,
    'pills_per_box': pillsPerBox,
    'confidence': confidence,
  };

  @override
  List<Object?> get props => [
    detected,
    nameAr,
    nameEn,
    strength,
    form,
    pillsPerBox,
    confidence,
  ];
}

class PickedMedicineImage {
  const PickedMedicineImage({
    required this.bytes,
    required this.filename,
    this.mimeType = 'image/jpeg',
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

/// Injectable Printed Medicine Box OCR Service.
///
/// Compresses picked photos to `maxWidth: 1024, imageQuality: 80` and sends
/// RAM-only bytes to `POST /api/reminders/scan-box` (never persisted to disk).
class MedicineScannerService {
  MedicineScannerService({
    RafiqApiClient? apiClient,
    ImagePicker? picker,
    Future<PickedMedicineImage?> Function(bool fromCamera)? imagePickerOverride,
  }) : _apiClient = apiClient ?? RafiqApiClient(),
       _picker = picker,
       _imagePickerOverride = imagePickerOverride;

  static final MedicineScannerService _fallbackInstance =
      MedicineScannerService();

  static MedicineScannerService of(BuildContext context) {
    try {
      return RepositoryProvider.of<MedicineScannerService>(
        context,
        listen: false,
      );
    } catch (_) {
      return _fallbackInstance;
    }
  }

  final RafiqApiClient _apiClient;
  ImagePicker? _picker;
  final Future<PickedMedicineImage?> Function(bool fromCamera)?
  _imagePickerOverride;

  Future<PickedMedicineImage?> pickBoxImage({required bool fromCamera}) async {
    if (_imagePickerOverride != null) {
      return _imagePickerOverride(fromCamera);
    }
    try {
      _picker ??= ImagePicker();
      final file = await _picker!.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final name = file.name.isNotEmpty ? file.name : 'medicine_box.jpg';
      final lower = name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      return PickedMedicineImage(
        bytes: bytes,
        filename: name,
        mimeType: mime,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[MedicineScannerService] pickBoxImage error: $e');
      }
      return null;
    }
  }

  Future<Result<MedicineBoxScanResult>> scanImage(
    PickedMedicineImage image,
  ) {
    return _apiClient.scanMedicineBox(
      bytes: image.bytes,
      filename: image.filename,
      mimeType: image.mimeType,
    );
  }

  /// Deterministic canonical printed box preview (`Glucophage 500 mg · 30 Tablets`)
  /// used in offline demos / emulators without a camera.
  MedicineBoxScanResult simulateDemoScan() {
    return const MedicineBoxScanResult(
      detected: true,
      nameAr: 'جلوكوفاج',
      nameEn: 'Glucophage',
      strength: '500 mg',
      form: 'tablet',
      pillsPerBox: 30,
      confidence: 'high',
    );
  }
}
