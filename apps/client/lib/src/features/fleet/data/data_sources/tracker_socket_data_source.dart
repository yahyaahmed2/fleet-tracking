import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../../../core/errors/failure.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../models/geofence_event_model.dart';
import '../models/telemetry_update_model.dart';

class TrackerSocketDataSource {
  TrackerSocketDataSource({required this._socketUrl});

  final String _socketUrl;
  socket_io.Socket? _socket;

  void connect({
    required void Function(TelemetryUpdateModel update) onTelemetry,
    required void Function(GeofenceEventModel event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) {
    if (_socket != null) return;
    final socket = socket_io.io(_socketUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
    });
    _socket = socket;
    socket.onConnect(
      (_) => onConnectionStatus(TrackerConnectionStatus.connected),
    );
    socket.onConnectError(
      (_) => onConnectionStatus(TrackerConnectionStatus.connectionError),
    );
    socket.onDisconnect(
      (_) => onConnectionStatus(TrackerConnectionStatus.reconnecting),
    );
    socket.on(
      'telemetry:update',
      (payload) => _parseAndReport<TelemetryUpdateModel>(
        () {
          final update = TelemetryUpdateModel.fromSocketPayload(payload);
          if (update == null) {
            throw const FormatException(
              'Telemetry update has an invalid format.',
            );
          }
          return update;
        },
        onTelemetry,
        onFailure,
      ),
    );
    socket.on(
      'geofence:alert',
      (payload) => _parseAndReport<GeofenceEventModel>(
        () => GeofenceEventModel.fromJson(payload),
        onGeofenceAlert,
        onFailure,
      ),
    );
    socket.connect();
  }

  void _parseAndReport<T>(
    T Function() parse,
    void Function(T value) onData,
    void Function(Failure failure) onFailure,
  ) {
    late final T value;
    try {
      value = parse();
    } catch (error, stackTrace) {
      onFailure(Failure.fromException(error, stackTrace));
      return;
    }
    onData(value);
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  Future<void> dispose() async => disconnect();
}
