import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_device.dart';

abstract interface class DevicesRepository {
  Future<Either<Failure, List<FleetDevice>>> fetchDevices();

  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  });
}
