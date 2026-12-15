import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';
import 'package:client/src/features/history/domain/repositories/history_repository.dart';

class FetchFleetHistory {
  const FetchFleetHistory(this._repository);

  final HistoryRepository _repository;

  Future<Either<Failure, List<FleetHistoryPoint>>> call(
    String deviceId, {
    required DateTime from,
    required DateTime to,
  }) => _repository.fetchHistory(deviceId, from: from, to: to);
}
