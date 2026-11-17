import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';

abstract interface class TrackerRepository {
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
