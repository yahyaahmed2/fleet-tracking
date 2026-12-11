import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/geofences/domain/repositories/geofences_repository.dart';

class ManageFleetGeofences {
  const ManageFleetGeofences(this._repository);

  final GeofencesRepository _repository;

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
