import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/fleet_history_point.dart';
import '../../domain/repositories/fleet_repository.dart';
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
}
