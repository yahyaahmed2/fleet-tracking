import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_device.dart';
import '../repositories/fleet_repository.dart';

class FetchFleetDevices {
  const FetchFleetDevices(this._repository);

  final FleetRepository _repository;

  Future<Either<Failure, List<FleetDevice>>> call() =>
      _repository.fetchDevices();
}
