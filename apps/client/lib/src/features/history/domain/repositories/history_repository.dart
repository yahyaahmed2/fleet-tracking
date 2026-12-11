import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_history_point.dart';

abstract interface class HistoryRepository {
  Future<Either<Failure, List<DateTime>>> fetchHistoryDays(String deviceId);

  Future<Either<Failure, List<FleetHistoryPoint>>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });
}
