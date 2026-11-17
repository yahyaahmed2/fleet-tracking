import '../../../../core/errors/failure.dart';
import '../entities/telemetry_update.dart';
import '../entities/tracker_connection_status.dart';
import '../entities/geofence_event.dart';

abstract interface class TelemetryRepository {
  void connect({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  });
  Future<void> dispose();
}
