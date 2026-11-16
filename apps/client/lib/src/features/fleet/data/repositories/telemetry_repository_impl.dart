import '../../domain/entities/telemetry_update.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/repositories/telemetry_repository.dart';
import '../data_sources/tracker_socket_data_source.dart';

class TelemetryRepositoryImpl implements TelemetryRepository {
  const TelemetryRepositoryImpl(this._socketDataSource);

  final TrackerSocketDataSource _socketDataSource;

  @override
  Stream<TelemetryUpdate> get telemetryUpdates =>
      _socketDataSource.telemetryUpdates.map((model) => model.toEntity());

  @override
  Stream<GeofenceEvent> get geofenceAlerts =>
      _socketDataSource.geofenceAlerts.map((model) => model.event);

  @override
  Stream<TrackerConnectionStatus> get connectionStatuses =>
      _socketDataSource.connectionStatuses;

  @override
  void connect() => _socketDataSource.connect();

  @override
  Future<void> dispose() => _socketDataSource.dispose();
}
