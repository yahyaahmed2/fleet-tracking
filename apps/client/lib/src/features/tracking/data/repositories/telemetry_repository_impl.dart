import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/repositories/telemetry_repository.dart';
import 'package:client/src/features/tracking/data/data_sources/tracker_socket_data_source.dart';

class TelemetryRepositoryImpl implements TelemetryRepository {
  const TelemetryRepositoryImpl(this._socketDataSource);

  final TrackerSocketDataSource _socketDataSource;

  @override
  @override
  void connect({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) => _socketDataSource.connect(
    onTelemetry: (model) => onTelemetry(model.toEntity()),
    onGeofenceAlert: (model) => onGeofenceAlert(model.event),
    onConnectionStatus: onConnectionStatus,
    onFailure: onFailure,
  );

  @override
  Future<void> dispose() => _socketDataSource.dispose();
}
