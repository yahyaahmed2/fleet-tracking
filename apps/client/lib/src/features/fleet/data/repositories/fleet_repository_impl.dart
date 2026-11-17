import 'package:dio/dio.dart';

import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/repositories/fleet_repository.dart';
import '../../domain/repositories/tracker_repository.dart';
import '../models/fleet_geofence_model.dart';
import '../data_sources/tracker_remote_data_source.dart';

class FleetRepositoryImpl implements FleetRepository, TrackerRepository {
  const FleetRepositoryImpl(this._remoteDataSource);

  final TrackerRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, void>> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => _guard(() async {
    await _remoteDataSource.createSimulatedDevice(
      deviceId: deviceId,
      name: name,
      imei: imei,
      startLat: startLat,
      startLng: startLng,
      endLat: endLat,
      endLng: endLng,
    );
  });

  @override
  Future<Either<Failure, List<FleetDevice>>> fetchDevices() => _guard(
    () async => (await _remoteDataSource.fetchDevices())
        .map((model) => model.toEntity())
        .toList(),
  );

  @override
  Future<Either<Failure, List<DateTime>>> fetchHistoryDays(String deviceId) =>
      _guard(() => _remoteDataSource.fetchHistoryDays(deviceId));

  @override
  Future<Either<Failure, List<FleetHistoryPoint>>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) => _guard(
    () async => (await _remoteDataSource.fetchHistory(
      deviceId,
      from: from,
      to: to,
      limit: limit,
    )).map((model) => model.toEntity()).toList(),
  );

  @override
  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences() => _guard(
    () async => (await _remoteDataSource.fetchGeofences())
        .map((model) => model.geofence)
        .toList(),
  );

  @override
  Future<Either<Failure, FleetGeofence>> createGeofence(
    FleetGeofence geofence,
  ) => _guard(
    () async =>
        (await _remoteDataSource.createGeofence(FleetGeofenceModel(geofence)))
            .geofence,
  );

  @override
  Future<Either<Failure, FleetGeofence>> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) => _guard(
    () async => (await _remoteDataSource.updateGeofence(
      geofenceId,
      name: name,
      active: active,
    )).geofence,
  );

  @override
  Future<Either<Failure, FleetGeofence>> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) => _guard(
    () async => (await _remoteDataSource.assignGeofenceDevices(
      geofenceId,
      deviceIds,
    )).geofence,
  );

  @override
  Future<Either<Failure, void>> deleteGeofence(String geofenceId) =>
      _guard(() => _remoteDataSource.deleteGeofence(geofenceId));

  @override
  Future<Either<Failure, List<GeofenceEvent>>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) => _guard(
    () async => (await _remoteDataSource.fetchGeofenceEvents(
      deviceId: deviceId,
      from: from,
      to: to,
    )).map((model) => model.event).toList(),
  );

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      final value = await action();
      return Right(value);
    } catch (error, stackTrace) {
      final failure = error is DioException
          ? _fromDioException(error, stackTrace)
          : Failure.fromException(error, stackTrace);
      return Left(failure);
    }
  }

  Failure _fromDioException(DioException error, StackTrace stackTrace) {
    final response = error.response;
    final body = response?.data;
    final bodyMessage = switch (body) {
      Map() => body['error'] ?? body['message'],
      String() => body.trim(),
      _ => null,
    };
    final message = bodyMessage is String && bodyMessage.isNotEmpty
        ? bodyMessage
        : response == null
        ? 'Cannot reach the tracker service at ${_remoteDataSource.apiBaseUrl}. Check that it is running and that TRACKER_API_URL points to the correct host.'
        : 'Tracker request failed (${response.statusCode ?? 'unknown status'}): ${error.message ?? 'No error details returned.'}';

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return TimeoutFailure(message, cause: error, stackTrace: stackTrace);
    }
    if (error.type == DioExceptionType.cancel) {
      return CancelledFailure(message, cause: error, stackTrace: stackTrace);
    }
    if (response == null) {
      return NetworkFailure(message, cause: error, stackTrace: stackTrace);
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      return AuthorizationFailure(
        message,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (response.statusCode == 404) {
      return NotFoundFailure(message, cause: error, stackTrace: stackTrace);
    }
    if (response.statusCode != null &&
        response.statusCode! >= 400 &&
        response.statusCode! < 500) {
      return ValidationFailure(message, cause: error, stackTrace: stackTrace);
    }
    return ServerFailure(
      message,
      statusCode: response.statusCode,
      cause: error,
      stackTrace: stackTrace,
    );
  }
}
