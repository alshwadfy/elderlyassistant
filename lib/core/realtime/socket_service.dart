import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../utils/json_map.dart';
import 'socket_event_models.dart';

enum SocketConnectionState {
  idle,
  connecting,
  connected,
  disconnected,
  reconnecting,
  error,
}

/// Shared Socket.io connection manager for real-time Elder <-> Family events.
class SocketService {
  SocketService({this.serverUrl = ''});

  final String serverUrl;
  io.Socket? _socket;
  bool _isDisposed = false;

  final StreamController<SocketConnectionState> _connectionStateController =
      StreamController<SocketConnectionState>.broadcast();
  final StreamController<ElderStatusUpdate> _elderStatusController =
      StreamController<ElderStatusUpdate>.broadcast();
  final StreamController<AlertTriggered> _alertTriggeredController =
      StreamController<AlertTriggered>.broadcast();
  final StreamController<EmergencyAckEvent> _emergencyAckController =
      StreamController<EmergencyAckEvent>.broadcast();
  final StreamController<ConnectionAck> _connectionAckController =
      StreamController<ConnectionAck>.broadcast();
  final StreamController<ReminderSyncedEvent> _reminderSyncedController =
      StreamController<ReminderSyncedEvent>.broadcast();
  final StreamController<VisitPlanSyncedEvent> _visitPlanSyncedController =
      StreamController<VisitPlanSyncedEvent>.broadcast();

  Stream<SocketConnectionState> get connectionStateStream =>
      _connectionStateController.stream;
  Stream<ElderStatusUpdate> get elderStatusStream =>
      _elderStatusController.stream;
  Stream<AlertTriggered> get alertTriggeredStream =>
      _alertTriggeredController.stream;
  Stream<EmergencyAckEvent> get emergencyAckStream =>
      _emergencyAckController.stream;
  Stream<ConnectionAck> get connectionAckStream =>
      _connectionAckController.stream;
  Stream<ReminderSyncedEvent> get reminderSyncedStream =>
      _reminderSyncedController.stream;
  Stream<VisitPlanSyncedEvent> get visitPlanSyncedStream =>
      _visitPlanSyncedController.stream;

  SocketConnectionState _currentState = SocketConnectionState.idle;
  SocketConnectionState get currentState => _currentState;
  bool get isConfigured => serverUrl.isNotEmpty;

  void connect() {
    if (_isDisposed) return;
    if (!isConfigured) {
      _updateState(SocketConnectionState.idle);
      return;
    }
    if (_socket != null && _socket!.connected) return;

    // Dispose any stale disconnected/connecting socket before re-instantiating.
    _teardownSocket();

    _updateState(SocketConnectionState.connecting);

    final socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(5)
          .setReconnectionDelay(2000)
          .build(),
    );
    _socket = socket;

    socket.onConnect((_) => _updateState(SocketConnectionState.connected));
    socket.onDisconnect(
      (_) => _updateState(SocketConnectionState.disconnected),
    );
    socket.onReconnectAttempt(
      (_) => _updateState(SocketConnectionState.reconnecting),
    );
    socket.onConnectError((_) => _updateState(SocketConnectionState.error));
    socket.onError((_) => _updateState(SocketConnectionState.error));

    socket.on('connection_ack', (data) {
      _safeAdd(_connectionAckController, data, ConnectionAck.fromJson);
    });

    socket.on('elder_status_update', (data) {
      _safeAdd(_elderStatusController, data, ElderStatusUpdate.fromJson);
    });

    socket.on('alert_triggered', (data) {
      _safeAdd(_alertTriggeredController, data, AlertTriggered.fromJson);
    });

    socket.on('emergency_acknowledged', (data) {
      _safeAdd(_emergencyAckController, data, EmergencyAckEvent.fromJson);
    });

    socket.on('reminder_synced', (data) {
      _safeAdd(_reminderSyncedController, data, ReminderSyncedEvent.fromJson);
    });

    socket.on('visit_plan_synced', (data) {
      _safeAdd(_visitPlanSyncedController, data, VisitPlanSyncedEvent.fromJson);
    });

    socket.connect();
  }

  /// Dispatches a strongly typed incoming event locally (used by tests & offline simulation).
  void simulateIncomingEvent(String eventName, Map<String, dynamic> payload) {
    switch (eventName) {
      case 'connection_ack':
        _safeAdd(_connectionAckController, payload, ConnectionAck.fromJson);
      case 'elder_status_update':
        _safeAdd(_elderStatusController, payload, ElderStatusUpdate.fromJson);
      case 'alert_triggered':
        _safeAdd(_alertTriggeredController, payload, AlertTriggered.fromJson);
      case 'emergency_acknowledged':
        _safeAdd(_emergencyAckController, payload, EmergencyAckEvent.fromJson);
      case 'reminder_synced':
        _safeAdd(
          _reminderSyncedController,
          payload,
          ReminderSyncedEvent.fromJson,
        );
      case 'visit_plan_synced':
        _safeAdd(
          _visitPlanSyncedController,
          payload,
          VisitPlanSyncedEvent.fromJson,
        );
    }
  }

  void _safeAdd<T>(
    StreamController<T> controller,
    dynamic rawData,
    T Function(Map<String, dynamic>) parser,
  ) {
    if (_isDisposed || controller.isClosed) return;
    final json = JsonMap.asStringKeyMap(rawData);
    if (json == null) return;
    try {
      controller.add(parser(json));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SocketService] Ignored malformed payload for $T: $e');
      }
    }
  }

  void disconnect() {
    _teardownSocket();
    _updateState(SocketConnectionState.idle);
  }

  void retryConnect() {
    disconnect();
    connect();
  }

  void _teardownSocket() {
    _socket?.clearListeners();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void _updateState(SocketConnectionState state) {
    _currentState = state;
    if (!_isDisposed && !_connectionStateController.isClosed) {
      _connectionStateController.add(state);
    }
  }

  void dispose() {
    _isDisposed = true;
    _teardownSocket();
    _connectionStateController.close();
    _elderStatusController.close();
    _alertTriggeredController.close();
    _emergencyAckController.close();
    _connectionAckController.close();
    _reminderSyncedController.close();
    _visitPlanSyncedController.close();
  }
}
