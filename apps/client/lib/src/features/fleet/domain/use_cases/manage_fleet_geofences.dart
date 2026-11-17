import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_geofence.dart';
import '../entities/geofence_event.dart';
import '../repositories/fleet_repository.dart';

class ManageFleetGeofences {
  const ManageFleetGeofences(this._repository);

  final FleetRepository _repository;

  Future<Either<Failure, List<FleetGeofence>>> fetch() =>
      _repository.fetchGeofences();

  Future<Either<Failure, FleetGeofence>> create(FleetGeofence geofence) =>
      _repository.createGeofence(geofence);

  Future<Either<Failure, FleetGeofence>> update(
    String geofenceId, {
    String? name,
    bool? active,
  }) => _repository.updateGeofence(geofenceId, name: name, active: active);

  Future<Either<Failure, FleetGeofence>> assignDevices(
    String geofenceId,
    List<String> deviceIds,
  ) => _repository.assignGeofenceDevices(geofenceId, deviceIds);

  Future<Either<Failure, void>> delete(String geofenceId) =>
      _repository.deleteGeofence(geofenceId);

  Future<Either<Failure, List<GeofenceEvent>>> fetchEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) => _repository.fetchGeofenceEvents(deviceId: deviceId, from: from, to: to);
}
