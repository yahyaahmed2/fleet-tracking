import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_geofence.dart';
import '../entities/geofence_event.dart';

abstract interface class GeofencesRepository {
  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences();

  Future<Either<Failure, FleetGeofence>> createGeofence(FleetGeofence geofence);

  Future<Either<Failure, FleetGeofence>> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  });

  Future<Either<Failure, FleetGeofence>> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  );

  Future<Either<Failure, void>> deleteGeofence(String geofenceId);

  Future<Either<Failure, List<GeofenceEvent>>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  });
}
