import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/tracker_failure_mapper.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/repositories/geofences_repository.dart';
import '../data_sources/geofences_remote_data_source.dart';
import '../models/fleet_geofence_model.dart';

class GeofencesRepositoryImpl implements GeofencesRepository {
  const GeofencesRepositoryImpl(this._remoteDataSource);

  final GeofencesRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences() =>
      TrackerFailureMapper.guard(
        () async => (await _remoteDataSource.fetchGeofences())
            .map((model) => model.geofence)
            .toList(),
        apiBaseUrl: _remoteDataSource.apiBaseUrl,
      );

  @override
  Future<Either<Failure, FleetGeofence>> createGeofence(
    FleetGeofence geofence,
  ) => TrackerFailureMapper.guard(
    () async =>
        (await _remoteDataSource.createGeofence(FleetGeofenceModel(geofence)))
            .geofence,
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );

  @override
  Future<Either<Failure, FleetGeofence>> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) => TrackerFailureMapper.guard(
    () async => (await _remoteDataSource.updateGeofence(
      geofenceId,
      name: name,
      active: active,
    )).geofence,
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );

  @override
  Future<Either<Failure, FleetGeofence>> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) => TrackerFailureMapper.guard(
    () async => (await _remoteDataSource.assignGeofenceDevices(
      geofenceId,
      deviceIds,
    )).geofence,
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );

  @override
  Future<Either<Failure, void>> deleteGeofence(String geofenceId) =>
      TrackerFailureMapper.guard(
        () => _remoteDataSource.deleteGeofence(geofenceId),
        apiBaseUrl: _remoteDataSource.apiBaseUrl,
      );

  @override
  Future<Either<Failure, List<GeofenceEvent>>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) => TrackerFailureMapper.guard(
    () async => (await _remoteDataSource.fetchGeofenceEvents(
      deviceId: deviceId,
      from: from,
      to: to,
    )).map((model) => model.event).toList(),
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );
}
