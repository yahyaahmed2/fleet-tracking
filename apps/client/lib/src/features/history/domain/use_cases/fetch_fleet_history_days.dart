import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/history/domain/repositories/history_repository.dart';

class FetchFleetHistoryDays {
  const FetchFleetHistoryDays(this._repository);

  final HistoryRepository _repository;

  Future<Either<Failure, List<DateTime>>> call(String deviceId) =>
      _repository.fetchHistoryDays(deviceId);
}
