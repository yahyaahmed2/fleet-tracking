import '../entities/telemetry_update.dart';
import '../entities/tracker_connection_status.dart';
import '../entities/geofence_event.dart';

abstract interface class TelemetryRepository {
  Stream<TelemetryUpdate> get telemetryUpdates;
  Stream<GeofenceEvent> get geofenceAlerts;
  Stream<TrackerConnectionStatus> get connectionStatuses;

  void connect();
  Future<void> dispose();
}
