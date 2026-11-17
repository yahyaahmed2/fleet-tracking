import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../repositories/fleet_repository.dart';

class FetchFleetHistoryDays {
  const FetchFleetHistoryDays(this._repository);

  final FleetRepository _repository;

  Future<Either<Failure, List<DateTime>>> call(String deviceId) =>
      _repository.fetchHistoryDays(deviceId);
}
