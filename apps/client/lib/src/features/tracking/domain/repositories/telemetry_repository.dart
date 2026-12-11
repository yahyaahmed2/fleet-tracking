import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';

abstract interface class TelemetryRepository {
  void connect({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  });
  Future<void> dispose();
}
