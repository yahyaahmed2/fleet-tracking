import '../repositories/fleet_repository.dart';

class FetchFleetHistoryDays {
  const FetchFleetHistoryDays(this._repository);

  final FleetRepository _repository;

  Future<List<DateTime>> call(String deviceId) =>
      _repository.fetchHistoryDays(deviceId);
}
