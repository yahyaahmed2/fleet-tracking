import '../entities/telemetry_update.dart';
import '../entities/tracker_connection_status.dart';

abstract interface class TelemetryRepository {
  Stream<TelemetryUpdate> get telemetryUpdates;
  Stream<TrackerConnectionStatus> get connectionStatuses;

  void connect();
  Future<void> dispose();
}
