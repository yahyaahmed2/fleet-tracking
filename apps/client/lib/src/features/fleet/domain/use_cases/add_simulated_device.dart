import '../repositories/tracker_repository.dart';

class AddSimulatedDevice {
  const AddSimulatedDevice(this._repository);

  final TrackerRepository _repository;

  Future<void> call({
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
