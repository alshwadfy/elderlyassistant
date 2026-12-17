import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:record/record.dart';

/// RAM-only WAV PCM16 16kHz mono microphone recorder + WAV audio playback
/// service for `POST /api/voice/interact` and `POST /api/voice/tts`.
///
/// Privacy-first (`final_endpoints.md` §4): zero audio files written to disk;
/// raw PCM16 frames are buffered in RAM (capped at 30s / ~960 KB) and wrapped
/// in a standard 44-byte RIFF/WAVE header upon stop.
class VoiceAudioService {
  VoiceAudioService({
    AudioRecorder? recorder,
    AudioPlayer? player,
    Future<bool> Function()? onStartRecordOverride,
    Future<Uint8List?> Function()? onStopRecordOverride,
    Future<bool> Function(List<int> wavBytes)? onPlayWavOverride,
    bool isTestMode = false,
  }) : _recorder = isTestMode || onStartRecordOverride != null
           ? null
           : (recorder ?? AudioRecorder()),
       _player = isTestMode || onPlayWavOverride != null
           ? null
           : (player ?? AudioPlayer()),
       _onStartRecordOverride = onStartRecordOverride,
       _onStopRecordOverride = onStopRecordOverride,
       _onPlayWavOverride = onPlayWavOverride;

  static final VoiceAudioService _fallbackInstance = VoiceAudioService(
    isTestMode: true,
  );

  static VoiceAudioService of(BuildContext context) {
    try {
      return RepositoryProvider.of<VoiceAudioService>(context, listen: false);
    } catch (_) {
      return _fallbackInstance;
    }
  }

  /// 16 kHz * 2 bytes/sample * 1 channel * 30s = 960,000 bytes (< 5 MB cap).
  static const int sampleRate = 16000;
  static const int numChannels = 1;
  static const int bitsPerSample = 16;
  static const int maxPcmBytes = sampleRate * 2 * numChannels * 30;

  final AudioRecorder? _recorder;
  final AudioPlayer? _player;
  final Future<bool> Function()? _onStartRecordOverride;
  final Future<Uint8List?> Function()? _onStopRecordOverride;
  final Future<bool> Function(List<int> wavBytes)? _onPlayWavOverride;

  StreamSubscription<Uint8List>? _pcmSub;
  final BytesBuilder _pcmBuffer = BytesBuilder(copy: false);
  bool _isRecording = false;
  bool _isDisposed = false;

  bool get isRecording => _isRecording;

  /// Wraps raw PCM16 mono 16kHz bytes with a valid 44-byte RIFF/WAVE header.
  static Uint8List buildWavPcm16Mono16k(Uint8List pcmBytes) {
    final dataSize = pcmBytes.length;
    final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
    final blockAlign = numChannels * (bitsPerSample ~/ 8);
    final fileSize = 36 + dataSize;

    final header = ByteData(44);
    // "RIFF"
    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, fileSize, Endian.little);
    // "WAVE"
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);
    // "fmt "
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6D);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little); // PCM fmt chunk size
    header.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    header.setUint16(22, numChannels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    // "data"
    header.setUint8(36, 0x64);
    header.setUint8(37, 0x61);
    header.setUint8(38, 0x74);
    header.setUint8(39, 0x61);
    header.setUint32(40, dataSize, Endian.little);

    final out = Uint8List(44 + dataSize);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataSize, pcmBytes);
    return out;
  }

  /// Starts RAM-only PCM16 16kHz mono capture. Returns `true` if microphone
  /// streaming started cleanly, or `false` if permission denied / unsupported.
  Future<bool> startRecording() async {
    if (_isDisposed) return false;
    if (_onStartRecordOverride != null) {
      final ok = await _onStartRecordOverride();
      _isRecording = ok;
      return ok;
    }
    final recorder = _recorder;
    if (recorder == null) return false;
    try {
      final hasPermission = await recorder.hasPermission();
      if (!hasPermission) return false;
      _pcmBuffer.clear();
      await _pcmSub?.cancel();
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: numChannels,
        ),
      );
      _isRecording = true;
      _pcmSub = stream.listen((chunk) {
        if (_pcmBuffer.length + chunk.length <= maxPcmBytes) {
          _pcmBuffer.add(chunk);
        }
      });
      return true;
    } on MissingPluginException {
      _isRecording = false;
      return false;
    } on PlatformException {
      _isRecording = false;
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VoiceAudioService] startRecording fallback: $e');
      }
      _isRecording = false;
      return false;
    }
  }

  /// Stops recording and returns a valid WAV (PCM16 16kHz mono) byte payload,
  /// or `null` if no usable audio was captured.
  Future<Uint8List?> stopRecording() async {
    _isRecording = false;
    if (_onStopRecordOverride != null) {
      return _onStopRecordOverride();
    }
    final recorder = _recorder;
    await _pcmSub?.cancel();
    _pcmSub = null;
    if (recorder != null) {
      try {
        await recorder.stop();
      } on MissingPluginException {
        // Safe no-op in tests.
      } catch (_) {}
    }
    final pcm = _pcmBuffer.takeBytes();
    if (pcm.isEmpty) return null;
    return buildWavPcm16Mono16k(pcm);
  }

  Future<void> cancelRecording() async {
    _isRecording = false;
    await _pcmSub?.cancel();
    _pcmSub = null;
    _pcmBuffer.clear();
    final recorder = _recorder;
    if (recorder != null) {
      try {
        await recorder.stop();
      } catch (_) {}
    }
  }

  /// Plays WAV bytes returned by `POST /api/voice/tts`. Returns `true` when
  /// playback starts, or `false` so callers can fall back to `TtsService`.
  Future<bool> playWavBytes(List<int> wavBytes) async {
    if (_isDisposed || wavBytes.isEmpty) return false;
    if (_onPlayWavOverride != null) {
      return _onPlayWavOverride(wavBytes);
    }
    final player = _player;
    if (player == null) return false;
    try {
      await player.stop();
      await player.play(BytesSource(Uint8List.fromList(wavBytes)));
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[VoiceAudioService] playWavBytes fallback: $e');
      }
      return false;
    }
  }

  Future<void> stopPlayback() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  void dispose() {
    _isDisposed = true;
    unawaited(cancelRecording());
    unawaited(stopPlayback());
    try {
      _recorder?.dispose();
    } catch (_) {}
    try {
      _player?.dispose();
    } catch (_) {}
  }
}
