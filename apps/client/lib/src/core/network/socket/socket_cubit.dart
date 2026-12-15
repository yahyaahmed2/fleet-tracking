import 'dart:async';

import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketCubit extends Cubit<SocketState> implements SocketService {
  SocketCubit({required String socketUrl, required String token})
    : super(const SocketState()) {
    _initializeSocket(socketUrl, token);
  }

  io.Socket? _socket;
  final Set<_SocketEventSubscription> _eventSubscriptions = {};

  bool get isConnected => _socket?.connected ?? false;

  void _initializeSocket(String socketUrl, String token) {
    emit(state.copyWith(status: SocketStatus.connecting));

    _socket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(5000)
          .setAuth({'token': token})
          .build(),
    );

    _registerConnectionEvents();

    _socket!.connect();
  }

  void _registerConnectionEvents() {
    _socket?.onConnect((_) {
      emit(state.copyWith(status: SocketStatus.connected, clearError: true));
      _rejoinRooms();
    });

    _socket?.onDisconnect((reason) {
      final status = reason == 'io server disconnect'
          ? SocketStatus.disconnected
          : SocketStatus.reconnecting;
      emit(state.copyWith(status: status));
    });

    _socket?.onReconnectAttempt((_) {
      emit(state.copyWith(status: SocketStatus.reconnecting));
    });

    _socket?.onConnectError((error) {
      emit(
        state.copyWith(
          status: SocketStatus.reconnecting,
          error: error.toString(),
        ),
      );
    });

    _socket?.onError((error) {
      emit(state.copyWith(status: SocketStatus.error, error: error.toString()));
    });
  }

  @override
  void emitEvent(String event, [dynamic data]) {
    if (!isConnected) return;
    _socket?.emit(event, data);
  }

  void joinRoom({required String roomId, String event = 'join_room'}) {
    if (!isConnected) return;

    emitEvent(event, {'roomId': roomId});
    emit(state.copyWith(joinedRooms: {...state.joinedRooms, roomId}));
  }

  void leaveRoom({required String roomId, String event = 'leave_room'}) {
    if (!isConnected) return;

    emitEvent(event, {'roomId': roomId});
    final rooms = Set<String>.from(state.joinedRooms);
    rooms.remove(roomId);
    emit(state.copyWith(joinedRooms: rooms));
  }

  void _rejoinRooms() {
    for (final roomId in state.joinedRooms) {
      emitEvent('join_room', {'roomId': roomId});
    }
  }

  @override
  SocketEventSubscription onEvent(
    String event,
    void Function(dynamic data) handler,
  ) {
    final socket = _socket;
    if (socket == null || isClosed) {
      throw StateError('Cannot listen to events on a closed socket.');
    }
    late final _SocketEventSubscription subscription;
    subscription = _SocketEventSubscription(() {
      socket.off(event, handler);
      _eventSubscriptions.remove(subscription);
    });
    socket.on(event, handler);
    _eventSubscriptions.add(subscription);
    return subscription;
  }

  void leaveAllRooms() {
    for (final roomId in state.joinedRooms.toList()) {
      leaveRoom(roomId: roomId);
    }
  }

  void disconnect() {
    _socket?.disconnect();
    emit(state.copyWith(status: SocketStatus.disconnected, joinedRooms: {}));
  }

  @override
  Future<void> close() async {
    for (final subscription in _eventSubscriptions.toList()) {
      subscription.cancel();
    }
    _socket?.dispose();
    _socket = null;
    await super.close();
  }
}

class _SocketEventSubscription implements SocketEventSubscription {
  _SocketEventSubscription(this._onCancel);

  final void Function() _onCancel;
  bool _isCancelled = false;

  @override
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    _onCancel();
  }
}
