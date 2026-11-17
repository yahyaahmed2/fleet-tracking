import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_history_point.dart';
import '../repositories/fleet_repository.dart';

class FetchFleetHistory {
  const FetchFleetHistory(this._repository);

  final FleetRepository _repository;

  Future<Either<Failure, List<FleetHistoryPoint>>> call(
    String deviceId, {
    required DateTime from,
    required DateTime to,
  }) => _repository.fetchHistory(deviceId, from: from, to: to);
}
