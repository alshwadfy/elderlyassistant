import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../config/app_config.dart';
import 'socket_service.dart';

/// Reactive Cubit managing the Socket.io lifecycle cleanly across login/logout.
class SocketCubit extends Cubit<SocketConnectionState> {
  SocketCubit({SocketService? service})
    : _service = service ?? SocketService(serverUrl: AppConfig.socketUrl),
      _ownsService = service == null,
      super(SocketConnectionState.idle) {
    _sub = _service.connectionStateStream.listen((nextState) {
      if (!isClosed) emit(nextState);
    });
  }

  final SocketService _service;
  final bool _ownsService;
  StreamSubscription<SocketConnectionState>? _sub;

  SocketService get service => _service;

  void connect() => _service.connect();

  void disconnect() => _service.disconnect();

  void retryConnect() => _service.retryConnect();

  void reconnectWithToken() => _service.reconnectWithToken();

  @override
  Future<void> close() async {
    await _sub?.cancel();
    if (_ownsService) {
      _service.dispose();
    }
    return super.close();
  }
}
