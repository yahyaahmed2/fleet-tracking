import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/devices/domain/entities/fleet_device.dart';
import 'package:client/src/features/devices/domain/repositories/devices_repository.dart';

class FetchFleetDevices {
  const FetchFleetDevices(this._repository);

  final DevicesRepository _repository;

  Future<Either<Failure, List<FleetDevice>>> call() =>
      _repository.fetchDevices();
}
