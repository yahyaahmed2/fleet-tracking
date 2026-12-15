import 'package:client/src/core/network/socket/socket_state.dart';

abstract interface class SocketService {
  SocketState get state;
  Stream<SocketState> get stream;

  SocketEventSubscription onEvent(
    String event,
    void Function(dynamic data) handler,
  );
  void emitEvent(String event, [dynamic data]);
}

abstract interface class SocketEventSubscription {
  void cancel();
}
