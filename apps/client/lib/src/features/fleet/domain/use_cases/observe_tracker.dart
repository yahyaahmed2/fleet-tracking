import '../entities/telemetry_update.dart';
import '../entities/tracker_connection_status.dart';
import '../repositories/telemetry_repository.dart';

class ObserveTracker {
  const ObserveTracker(this._repository);

  final TelemetryRepository _repository;

  Stream<TelemetryUpdate> get telemetryUpdates => _repository.telemetryUpdates;

  Stream<TrackerConnectionStatus> get connectionStatuses =>
      _repository.connectionStatuses;

  void connect() => _repository.connect();

  Future<void> dispose() => _repository.dispose();
}
