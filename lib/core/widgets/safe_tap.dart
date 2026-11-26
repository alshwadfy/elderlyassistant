import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/vibration_service.dart';

/// Prevents older-adult hand-tremor double-taps, duplicate async submissions,
/// and duplicate `Navigator.push` routes across the entire mobile client.
class TapThrottle {
  TapThrottle({
    this.cooldown = const Duration(milliseconds: 500),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration cooldown;
  final DateTime Function() _clock;
  DateTime? _lastAcceptedAt;
  bool _inFlight = false;

  bool get isBusy => _inFlight;

  bool tryAcquire() {
    if (_inFlight) return false;
    final now = _clock();
    if (_lastAcceptedAt != null &&
        now.difference(_lastAcceptedAt!) < cooldown) {
      return false;
    }
    _lastAcceptedAt = now;
    return true;
  }

  bool run(VoidCallback action) {
    if (!tryAcquire()) return false;
    action();
    return true;
  }

  Future<T?> runAsync<T>(Future<T> Function() action) async {
    if (!tryAcquire()) return null;
    _inFlight = true;
    try {
      return await action();
    } finally {
      _inFlight = false;
    }
  }
}

/// Global route push guard preventing rapid double-taps from stacking duplicate
/// screens onto Flutter's `Navigator`.
class SafeNavigator {
  const SafeNavigator._();

  static DateTime? _lastPushAt;
  static Type? _lastRouteWidgetType;

  @visibleForTesting
  static void resetForTesting() {
    _lastPushAt = null;
    _lastRouteWidgetType = null;
  }

  @visibleForTesting
  static void resetForTest() => resetForTesting();

  static Future<T?> push<T>(
    BuildContext context,
    Widget page, {
    Duration guardWindow = const Duration(milliseconds: 480),
  }) {
    final now = DateTime.now();
    if (_lastPushAt != null &&
        _lastRouteWidgetType == page.runtimeType &&
        now.difference(_lastPushAt!) < guardWindow) {
      return Future<T?>.value(null);
    }
    _lastPushAt = now;
    _lastRouteWidgetType = page.runtimeType;
    return Navigator.of(
      context,
    ).push<T>(MaterialPageRoute<T>(builder: (_) => page));
  }
}

/// Accessible `InkWell` wrapper with built-in tremor double-tap protection,
/// in-flight async lock, minimum 48x48dp hit target, and optional haptic feedback.
class SafeTap extends StatefulWidget {
  const SafeTap({
    super.key,
    required this.child,
    this.onTap,
    this.onAsyncTap,
    this.borderRadius,
    this.cooldown = const Duration(milliseconds: 500),
    this.haptic = HapticPattern.tap,
    this.enableHaptic = true,
    this.semanticLabel,
    this.minHeight = 48,
    this.minWidth = 48,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Future<void> Function()? onAsyncTap;
  final BorderRadius? borderRadius;
  final Duration cooldown;
  final HapticPattern haptic;
  final bool enableHaptic;
  final String? semanticLabel;
  final double minHeight;
  final double minWidth;

  @override
  State<SafeTap> createState() => _SafeTapState();
}

class _SafeTapState extends State<SafeTap> {
  late final TapThrottle _throttle = TapThrottle(cooldown: widget.cooldown);
  bool _busy = false;

  Future<void> _handleTap() async {
    if (widget.onAsyncTap != null) {
      if (!_throttle.tryAcquire()) return;
      _fireHaptic();
      setState(() => _busy = true);
      try {
        await widget.onAsyncTap!();
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
      return;
    }

    if (widget.onTap != null) {
      if (!_throttle.tryAcquire()) return;
      _fireHaptic();
      widget.onTap!();
    }
  }

  void _fireHaptic() {
    if (!widget.enableHaptic) return;
    try {
      final svc = context.read<VibrationService>();
      unawaited(svc.trigger(widget.haptic));
    } catch (_) {
      //VibrationService provider optional in isolated widget tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled =
        !_busy && (widget.onTap != null || widget.onAsyncTap != null);
    final radius = widget.borderRadius ?? BorderRadius.circular(20);

    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.minHeight,
        minWidth: widget.minWidth,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: enabled ? _handleTap : null,
          child: Opacity(opacity: _busy ? 0.72 : 1.0, child: widget.child),
        ),
      ),
    );

    if (widget.semanticLabel != null) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: widget.semanticLabel,
        child: content,
      );
    }
    return content;
  }
}
