import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../domain/entities/tracker_connection_status.dart';
import '../models/geofence_event_model.dart';
import '../models/telemetry_update_model.dart';

class TrackerSocketDataSource {
  TrackerSocketDataSource({required this._socketUrl});

  final String _socketUrl;
  final _telemetryController =
      StreamController<TelemetryUpdateModel>.broadcast();
  final _geofenceAlertController =
      StreamController<GeofenceEventModel>.broadcast();
  final _statusController =
      StreamController<TrackerConnectionStatus>.broadcast();
  socket_io.Socket? _socket;

  Stream<TelemetryUpdateModel> get telemetryUpdates =>
      _telemetryController.stream;
  Stream<GeofenceEventModel> get geofenceAlerts =>
      _geofenceAlertController.stream;
  Stream<TrackerConnectionStatus> get connectionStatuses =>
      _statusController.stream;

  void connect() {
    if (_socket != null) return;
    final socket = socket_io.io(_socketUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
    });
    _socket = socket;
    socket.onConnect(
      (_) => _statusController.add(TrackerConnectionStatus.connected),
    );
    socket.onConnectError(
      (_) => _statusController.add(TrackerConnectionStatus.connectionError),
    );
    socket.onDisconnect(
      (_) => _statusController.add(TrackerConnectionStatus.reconnecting),
    );
    socket.on('telemetry:update', _onTelemetry);
    socket.on('geofence:alert', _onGeofenceAlert);
    socket.connect();
  }

  void _onTelemetry(dynamic payload) {
    final update = TelemetryUpdateModel.fromSocketPayload(payload);
    if (update != null) _telemetryController.add(update);
  }

  void _onGeofenceAlert(dynamic payload) {
    try {
      _geofenceAlertController.add(GeofenceEventModel.fromJson(payload));
    } on FormatException {
      return;
    }
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  Future<void> dispose() async {
    disconnect();
    await _telemetryController.close();
    await _geofenceAlertController.close();
    await _statusController.close();
  }
}
