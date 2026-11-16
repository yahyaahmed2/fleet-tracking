import '../entities/fleet_geofence.dart';
import '../entities/geofence_event.dart';
import '../repositories/fleet_repository.dart';

class ManageFleetGeofences {
  const ManageFleetGeofences(this._repository);

  final FleetRepository _repository;

  Future<List<FleetGeofence>> fetch() => _repository.fetchGeofences();

  Future<FleetGeofence> create(FleetGeofence geofence) =>
      _repository.createGeofence(geofence);

  Future<FleetGeofence> update(
    String geofenceId, {
    String? name,
    bool? active,
  }) => _repository.updateGeofence(geofenceId, name: name, active: active);

  Future<FleetGeofence> assignDevices(
    String geofenceId,
    List<String> deviceIds,
  ) => _repository.assignGeofenceDevices(geofenceId, deviceIds);

  Future<void> delete(String geofenceId) =>
      _repository.deleteGeofence(geofenceId);

  Future<List<GeofenceEvent>> fetchEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) => _repository.fetchGeofenceEvents(deviceId: deviceId, from: from, to: to);
}
