import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/network/tracker_failure_mapper.dart';
import '../../domain/entities/fleet_history_point.dart';
import '../../domain/repositories/history_repository.dart';
import '../data_sources/history_remote_data_source.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  const HistoryRepositoryImpl(this._remoteDataSource);

  final HistoryRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, List<DateTime>>> fetchHistoryDays(String deviceId) =>
      TrackerFailureMapper.guard(
        () => _remoteDataSource.fetchHistoryDays(deviceId),
        apiBaseUrl: _remoteDataSource.apiBaseUrl,
      );

  @override
  Future<Either<Failure, List<FleetHistoryPoint>>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) => TrackerFailureMapper.guard(
    () async => (await _remoteDataSource.fetchHistory(
      deviceId,
      from: from,
      to: to,
      limit: limit,
    )).map((model) => model.toEntity()).toList(),
    apiBaseUrl: _remoteDataSource.apiBaseUrl,
  );
}
