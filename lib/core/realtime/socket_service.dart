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
  SocketService({
    this.serverUrl = '',
    String? Function()? authTokenProvider,
  }) : _authTokenProvider = authTokenProvider;

  final String serverUrl;
  String? Function()? _authTokenProvider;
  io.Socket? _socket;
  bool _isDisposed = false;

  void bindAuthTokenProvider(String? Function() provider) {
    _authTokenProvider = provider;
  }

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
  final StreamController<ReminderRemovedEvent> _reminderRemovedController =
      StreamController<ReminderRemovedEvent>.broadcast();
  final StreamController<LowStockAlertEvent> _lowStockAlertController =
      StreamController<LowStockAlertEvent>.broadcast();
  final StreamController<SavedHospitalsSyncedEvent>
  _savedHospitalsSyncedController =
      StreamController<SavedHospitalsSyncedEvent>.broadcast();
  final StreamController<EmergencyLifecycleEvent>
  _emergencyLifecycleController =
      StreamController<EmergencyLifecycleEvent>.broadcast();
  final StreamController<LinkRequestSocketEvent> _linkRequestController =
      StreamController<LinkRequestSocketEvent>.broadcast();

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
  Stream<ReminderRemovedEvent> get reminderRemovedStream =>
      _reminderRemovedController.stream;
  Stream<LowStockAlertEvent> get lowStockAlertStream =>
      _lowStockAlertController.stream;
  Stream<SavedHospitalsSyncedEvent> get savedHospitalsSyncedStream =>
      _savedHospitalsSyncedController.stream;
  Stream<EmergencyLifecycleEvent> get emergencyLifecycleStream =>
      _emergencyLifecycleController.stream;
  Stream<LinkRequestSocketEvent> get linkRequestStream =>
      _linkRequestController.stream;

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

    final token = _authTokenProvider?.call();
    final builder = io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .enableAutoConnect()
        .enableReconnection()
        .setReconnectionDelay(2000)
        .setReconnectionDelayMax(15000);
    if (token != null && token.isNotEmpty) {
      builder
        ..setAuth({'token': token})
        ..setExtraHeaders({'Authorization': 'Bearer $token'});
    }

    final socket = io.io(serverUrl, builder.build());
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
    socket.on('reminder_removed', (data) {
      _safeAdd(_reminderRemovedController, data, ReminderRemovedEvent.fromJson);
    });
    socket.on('low_stock_alert', (data) {
      _safeAdd(_lowStockAlertController, data, LowStockAlertEvent.fromJson);
    });
    socket.on('saved_hospitals_synced', (data) {
      _safeAdd(
        _savedHospitalsSyncedController,
        data,
        SavedHospitalsSyncedEvent.fromJson,
      );
    });
    socket.on('emergency_escalated', (data) {
      _safeAdd(
        _emergencyLifecycleController,
        data,
        (j) => EmergencyLifecycleEvent.fromJson(
          EmergencyLifecycleKind.escalated,
          j,
        ),
      );
    });
    socket.on('emergency_cancelled', (data) {
      _safeAdd(
        _emergencyLifecycleController,
        data,
        (j) => EmergencyLifecycleEvent.fromJson(
          EmergencyLifecycleKind.cancelled,
          j,
        ),
      );
    });
    socket.on('emergency_resolved', (data) {
      _safeAdd(
        _emergencyLifecycleController,
        data,
        (j) => EmergencyLifecycleEvent.fromJson(
          EmergencyLifecycleKind.resolved,
          j,
        ),
      );
    });
    socket.on('all_contacts_exhausted', (data) {
      _safeAdd(
        _emergencyLifecycleController,
        data,
        (j) => EmergencyLifecycleEvent.fromJson(
          EmergencyLifecycleKind.allContactsExhausted,
          j,
        ),
      );
    });
    socket.on('link_request_created', (data) {
      _safeAdd(_linkRequestController, data, LinkRequestSocketEvent.fromJson);
    });
    socket.on('link_request_updated', (data) {
      _safeAdd(_linkRequestController, data, LinkRequestSocketEvent.fromJson);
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
      case 'reminder_removed':
        _safeAdd(
          _reminderRemovedController,
          payload,
          ReminderRemovedEvent.fromJson,
        );
      case 'low_stock_alert':
        _safeAdd(
          _lowStockAlertController,
          payload,
          LowStockAlertEvent.fromJson,
        );
      case 'saved_hospitals_synced':
        _safeAdd(
          _savedHospitalsSyncedController,
          payload,
          SavedHospitalsSyncedEvent.fromJson,
        );
      case 'emergency_escalated':
        _safeAdd(
          _emergencyLifecycleController,
          payload,
          (j) => EmergencyLifecycleEvent.fromJson(
            EmergencyLifecycleKind.escalated,
            j,
          ),
        );
      case 'emergency_cancelled':
        _safeAdd(
          _emergencyLifecycleController,
          payload,
          (j) => EmergencyLifecycleEvent.fromJson(
            EmergencyLifecycleKind.cancelled,
            j,
          ),
        );
      case 'emergency_resolved':
        _safeAdd(
          _emergencyLifecycleController,
          payload,
          (j) => EmergencyLifecycleEvent.fromJson(
            EmergencyLifecycleKind.resolved,
            j,
          ),
        );
      case 'all_contacts_exhausted':
        _safeAdd(
          _emergencyLifecycleController,
          payload,
          (j) => EmergencyLifecycleEvent.fromJson(
            EmergencyLifecycleKind.allContactsExhausted,
            j,
          ),
        );
      case 'link_request_created':
      case 'link_request_updated':
        _safeAdd(
          _linkRequestController,
          payload,
          LinkRequestSocketEvent.fromJson,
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

  /// Reconnects with the latest JWT after login, token refresh, or role switch.
  void reconnectWithToken() {
    if (_isDisposed || !isConfigured) return;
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
    _reminderRemovedController.close();
    _lowStockAlertController.close();
    _savedHospitalsSyncedController.close();
    _emergencyLifecycleController.close();
    _linkRequestController.close();
  }
}
