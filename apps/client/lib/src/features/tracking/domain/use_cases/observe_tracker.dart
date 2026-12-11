import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';
import 'package:client/src/features/tracking/domain/entities/tracker_connection_status.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/repositories/telemetry_repository.dart';

class ObserveTracker {
  const ObserveTracker(this._repository);

  final TelemetryRepository _repository;

  void call({
    required void Function(TelemetryUpdate update) onTelemetry,
    required void Function(GeofenceEvent event) onGeofenceAlert,
    required void Function(TrackerConnectionStatus status) onConnectionStatus,
    required void Function(Failure failure) onFailure,
  }) => _repository.connect(
    onTelemetry: onTelemetry,
    onGeofenceAlert: onGeofenceAlert,
    onConnectionStatus: onConnectionStatus,
    onFailure: onFailure,
  );

  Future<void> dispose() => _repository.dispose();
}
