import 'dart:async';

import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:client/src/core/network/socket/socket_state.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/geofences/data/models/geofence_event_model.dart';
import 'package:client/src/features/tracking/data/models/telemetry_update_model.dart';

abstract class TrackerSocketDataSource {
  factory TrackerSocketDataSource({
    required SocketService socketService,
  }) = TrackerSocketDataSourceImpl;

  void connect({
    required void Function(TelemetryUpdateModel update) onTelemetry,
    required void Function(GeofenceEventModel event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  });

  void disconnect();
  Future<void> dispose();
}

class TrackerSocketDataSourceImpl implements TrackerSocketDataSource {
  TrackerSocketDataSourceImpl({required this._socketService});

  final SocketService _socketService;
  final List<SocketEventSubscription> _eventSubscriptions = [];
  StreamSubscription<SocketState>? _connectionSubscription;

  @override
  void connect({
    required void Function(TelemetryUpdateModel update) onTelemetry,
    required void Function(GeofenceEventModel event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) {
    if (_connectionSubscription != null) return;
    _eventSubscriptions.add(
      _socketService.onEvent(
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
      ),
    );
    _eventSubscriptions.add(
      _socketService.onEvent(
        'geofence:alert',
        (payload) => _parseAndReport<GeofenceEventModel>(
          () => GeofenceEventModel.fromJson(payload),
          onGeofenceAlert,
          onFailure,
        ),
      ),
    );
    _connectionSubscription = _socketService.stream.listen(
      (state) => onConnectionStatus(_mapConnectionStatus(state.status)),
    );
    onConnectionStatus(_mapConnectionStatus(_socketService.state.status));
  }

  TrackerConnectionStatus _mapConnectionStatus(SocketStatus status) =>
      switch (status) {
        SocketStatus.connected => TrackerConnectionStatus.connected,
        SocketStatus.error => TrackerConnectionStatus.connectionError,
        SocketStatus.connecting ||
        SocketStatus.reconnecting ||
        SocketStatus.disconnected ||
        SocketStatus.initial => TrackerConnectionStatus.reconnecting,
      };

  void _cancelEventSubscriptions() {
    for (final subscription in _eventSubscriptions) {
      subscription.cancel();
    }
    _eventSubscriptions.clear();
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

  @override
  void disconnect() {
    _cancelEventSubscriptions();
    final connectionSubscription = _connectionSubscription;
    _connectionSubscription = null;
    if (connectionSubscription != null) {
      unawaited(connectionSubscription.cancel());
    }
  }

  @override
  Future<void> dispose() async {
    _cancelEventSubscriptions();
    final connectionSubscription = _connectionSubscription;
    _connectionSubscription = null;
    await connectionSubscription?.cancel();
  }
}
