import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/tracker_failure_mapper.dart';
import '../../domain/entities/fleet_device.dart';
import '../../domain/repositories/devices_repository.dart';
import '../data_sources/devices_remote_data_source.dart';

class DevicesRepositoryImpl implements DevicesRepository {
  const DevicesRepositoryImpl(this._remoteDataSource);

  final DevicesRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => TrackerFailureMapper.guard(
    () => _remoteDataSource.createSimulatedDevice(
      deviceId: deviceId,
      name: name,
      imei: imei,
      startLat: startLat,
      startLng: startLng,
      endLat: endLat,
      endLng: endLng,
    ),
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );

  @override
  Future<Either<Failure, List<FleetDevice>>> fetchDevices() =>
      TrackerFailureMapper.guard(
        () async => (await _remoteDataSource.fetchDevices())
            .map((model) => model.toEntity())
            .toList(),
        apiBaseUrl: _remoteDataSource.apiBaseUrl,
      );
}
