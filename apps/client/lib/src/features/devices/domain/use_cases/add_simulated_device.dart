import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/devices/domain/repositories/devices_repository.dart';

class AddSimulatedDevice {
  const AddSimulatedDevice(this._repository);

  final DevicesRepository _repository;

  Future<Either<Failure, void>> call({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => _repository.addSimulatedDevice(
    deviceId: deviceId,
    name: name,
    imei: imei,
    startLat: startLat,
    startLng: startLng,
    endLat: endLat,
    endLng: endLng,
  );
}
