import 'package:dio/dio.dart';

import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/fleet_history_point.dart';
import '../../domain/failures/tracker_request_failure.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/repositories/fleet_repository.dart';
import '../../domain/repositories/tracker_repository.dart';
import '../models/fleet_geofence_model.dart';
import '../data_sources/tracker_remote_data_source.dart';

class FleetRepositoryImpl implements FleetRepository, TrackerRepository {
  const FleetRepositoryImpl(this._remoteDataSource);

  final TrackerRemoteDataSource _remoteDataSource;

  @override
  Future<void> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    try {
      await _remoteDataSource.createSimulatedDevice(
        deviceId: deviceId,
        name: name,
        imei: imei,
        startLat: startLat,
        startLng: startLng,
        endLat: endLat,
        endLng: endLng,
      );
    } on DioException catch (error) {
      throw TrackerRequestFailure(_requestErrorMessage(error));
    }
  }

  String _requestErrorMessage(DioException error) {
    final body = error.response?.data;
    if (body is Map) {
      final message = body['error'] ?? body['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    if (body is String && body.trim().isNotEmpty) return body.trim();

    if (error.response == null) {
      final apiUrl = _remoteDataSource.apiBaseUrl;
      return 'Cannot reach the tracker service at $apiUrl. Check that it is running and that TRACKER_API_URL points to the correct host.';
    }
    return 'Tracker request failed (${error.response?.statusCode ?? 'unknown status'}): ${error.message ?? 'No error details returned.'}';
  }

  @override
  Future<List<FleetDevice>> fetchDevices() async =>
      (await _remoteDataSource.fetchDevices())
          .map((model) => model.toEntity())
          .toList();

  @override
  Future<List<DateTime>> fetchHistoryDays(String deviceId) =>
      _remoteDataSource.fetchHistoryDays(deviceId);

  @override
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async => (await _remoteDataSource.fetchHistory(
    deviceId,
    from: from,
    to: to,
    limit: limit,
  )).map((model) => model.toEntity()).toList();

  @override
  Future<List<FleetGeofence>> fetchGeofences() async =>
      (await _remoteDataSource.fetchGeofences())
          .map((model) => model.geofence)
          .toList();

  @override
  Future<FleetGeofence> createGeofence(FleetGeofence geofence) async =>
      (await _remoteDataSource.createGeofence(FleetGeofenceModel(geofence)))
          .geofence;

  @override
  Future<FleetGeofence> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) async => (await _remoteDataSource.updateGeofence(
    geofenceId,
    name: name,
    active: active,
  )).geofence;

  @override
  Future<FleetGeofence> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) async => (await _remoteDataSource.assignGeofenceDevices(
    geofenceId,
    deviceIds,
  )).geofence;

  @override
  Future<void> deleteGeofence(String geofenceId) =>
      _remoteDataSource.deleteGeofence(geofenceId);

  @override
  Future<List<GeofenceEvent>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) async => (await _remoteDataSource.fetchGeofenceEvents(
    deviceId: deviceId,
    from: from,
    to: to,
  )).map((model) => model.event).toList();
}
