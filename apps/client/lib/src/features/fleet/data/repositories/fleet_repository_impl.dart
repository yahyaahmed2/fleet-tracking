import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/repositories/fleet_repository.dart';
import '../models/fleet_geofence_model.dart';
import '../data_sources/tracker_remote_data_source.dart';

class FleetRepositoryImpl implements FleetRepository {
  const FleetRepositoryImpl(this._remoteDataSource);

  final TrackerRemoteDataSource _remoteDataSource;

  @override
  Future<List<FleetDevice>> fetchDevices() async =>
      (await _remoteDataSource.fetchDevices())
          .map((model) => model.toEntity())
          .toList();

  @override
  Future<List<DateTime>> fetchHistoryDays(String deviceId) =>
      _remoteDataSource.fetchHistoryDays(deviceId);

  @override
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async => (await _remoteDataSource.fetchHistory(
    deviceId,
    from: from,
    to: to,
    limit: limit,
  )).map((model) => model.toEntity()).toList();

  @override
  Future<List<FleetGeofence>> fetchGeofences() async =>
      (await _remoteDataSource.fetchGeofences())
          .map((model) => model.geofence)
          .toList();

  @override
  Future<FleetGeofence> createGeofence(FleetGeofence geofence) async =>
      (await _remoteDataSource.createGeofence(FleetGeofenceModel(geofence)))
          .geofence;

  @override
  Future<FleetGeofence> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) async => (await _remoteDataSource.updateGeofence(
    geofenceId,
    name: name,
    active: active,
  )).geofence;

  @override
  Future<FleetGeofence> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) async => (await _remoteDataSource.assignGeofenceDevices(
    geofenceId,
    deviceIds,
  )).geofence;

  @override
  Future<void> deleteGeofence(String geofenceId) =>
      _remoteDataSource.deleteGeofence(geofenceId);

  @override
  Future<List<GeofenceEvent>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) async => (await _remoteDataSource.fetchGeofenceEvents(
    deviceId: deviceId,
    from: from,
    to: to,
  )).map((model) => model.event).toList();
}
