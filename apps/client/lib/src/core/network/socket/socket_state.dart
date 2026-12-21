
import 'package:equatable/equatable.dart';

enum SocketStatus {
  initial,
  connecting,
  connected,
  disconnected,
  reconnecting,
  error,
}

class SocketState extends Equatable {
  final SocketStatus status;

  // Connection error
  final String? error;

  // Currently joined rooms
  final Set<String> joinedRooms;

  const SocketState({
    this.status = SocketStatus.initial,
    this.error,
    this.joinedRooms = const {},
  });

  bool get isConnected => status == SocketStatus.connected;

  bool get isConnecting => status == SocketStatus.connecting;

  bool get isDisconnected => status == SocketStatus.disconnected;

  bool get isReconnecting => status == SocketStatus.reconnecting;

  bool get hasError => status == SocketStatus.error;

  SocketState copyWith({
    SocketStatus? status,
    String? error,
    Set<String>? joinedRooms,
    bool clearError = false,
  }) {
    return SocketState(
      status: status ?? this.status,
      error: clearError ? null : error ?? this.error,
      joinedRooms: joinedRooms ?? this.joinedRooms,
    );
  }

  @override
  List<Object?> get props => [
        status,
        error,
        joinedRooms,
      ];
}
