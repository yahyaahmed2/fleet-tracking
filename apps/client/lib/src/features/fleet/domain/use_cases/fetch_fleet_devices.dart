import '../entities/fleet_device.dart';
import '../repositories/fleet_repository.dart';

class FetchFleetDevices {
  const FetchFleetDevices(this._repository);

  final FleetRepository _repository;

  Future<List<FleetDevice>> call() => _repository.fetchDevices();
}
