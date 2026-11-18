import 'package:dio/dio.dart';

import '../models/fleet_device_model.dart';
import '../models/fleet_geofence_model.dart';
import '../models/fleet_history_point_model.dart';
import '../models/geofence_event_model.dart';

abstract class TrackerRemoteDataSource {
  factory TrackerRemoteDataSource({required Dio dio}) =
      TrackerRemoteDataSourceImpl;

  String get apiBaseUrl;

  Future<void> createSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  });

  Future<List<FleetDeviceModel>> fetchDevices();
  Future<List<DateTime>> fetchHistoryDays(String deviceId);
  Future<List<FleetHistoryPointModel>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });
  Future<List<FleetGeofenceModel>> fetchGeofences();
  Future<FleetGeofenceModel> createGeofence(FleetGeofenceModel geofence);
  Future<FleetGeofenceModel> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  });
  Future<FleetGeofenceModel> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  );
  Future<void> deleteGeofence(String geofenceId);
  Future<List<GeofenceEventModel>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  });
}

class TrackerRemoteDataSourceImpl implements TrackerRemoteDataSource {
  TrackerRemoteDataSourceImpl({required this._dio});

  final Dio _dio;

  @override
  String get apiBaseUrl => _dio.options.baseUrl;

  @override
  Future<void> createSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    await _dio.post<Object?>(
      '/api/devices/simulate',
      data: {
        'deviceId': deviceId,
        'name': name,
        'imei': imei,
        'startLat': startLat,
        'startLng': startLng,
        'endLat': endLat,
        'endLng': endLng,
      },
    );
  }

  @override
  Future<List<FleetDeviceModel>> fetchDevices() async {
    final response = await _dio.get<Object?>('/api/devices');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Device response has an invalid format.');
    }
    return (body['data'] as List).map(FleetDeviceModel.fromJson).toList();
  }

  @override
  Future<List<DateTime>> fetchHistoryDays(String deviceId) async {
    final response = await _dio.get<Object?>(
      '/api/devices/${Uri.encodeComponent(deviceId)}/history/days',
    );
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException(
        'History days response has an invalid format.',
      );
    }
    return (body['data'] as List).map((value) {
      if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
        throw const FormatException('History day has an invalid format.');
      }
      final parsed = DateTime.tryParse(value);
      if (parsed == null) {
        throw const FormatException('History day has an invalid date.');
      }
      return DateTime.utc(parsed.year, parsed.month, parsed.day);
    }).toList();
  }

  @override
  Future<List<FleetHistoryPointModel>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async {
    final points = <FleetHistoryPointModel>[];
    var page = 1;
    while (true) {
      final response = await _dio.get<Object?>(
        '/api/devices/${Uri.encodeComponent(deviceId)}/history',
        queryParameters: {
          'from': from.toIso8601String(),
          'to': to.toIso8601String(),
          'page': page,
          'limit': limit,
        },
      );
      final body = response.data;
      if (body is! Map || body['data'] is! List) {
        throw const FormatException('History response has an invalid format.');
      }

      final pagePoints = (body['data'] as List)
          .map(FleetHistoryPointModel.fromJson)
          .toList();
      points.addAll(pagePoints);
      if (pagePoints.length < limit) return points;
      page++;
    }
  }

  @override
  Future<List<FleetGeofenceModel>> fetchGeofences() async {
    final response = await _dio.get<Object?>('/api/geofences');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Geofence response has an invalid format.');
    }
    return (body['data'] as List).map(FleetGeofenceModel.fromJson).toList();
  }

  @override
  Future<FleetGeofenceModel> createGeofence(FleetGeofenceModel geofence) async {
    final response = await _dio.post<Object?>(
      '/api/geofences',
      data: geofence.toCreateJson(),
    );
    return _geofenceFromResponse(response.data);
  }

  @override
  Future<FleetGeofenceModel> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  }) async {
    final response = await _dio.patch<Object?>(
      '/api/geofences/${Uri.encodeComponent(geofenceId)}',
      data: {'name': ?name, 'active': ?active},
    );
    return _geofenceFromResponse(response.data);
  }

  @override
  Future<FleetGeofenceModel> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  ) async {
    final response = await _dio.put<Object?>(
      '/api/geofences/${Uri.encodeComponent(geofenceId)}/devices',
      data: {'deviceIds': deviceIds},
    );
    return _geofenceFromResponse(response.data);
  }

  @override
  Future<void> deleteGeofence(String geofenceId) async {
    await _dio.delete<Object?>(
      '/api/geofences/${Uri.encodeComponent(geofenceId)}',
    );
  }

  @override
  Future<List<GeofenceEventModel>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  }) async {
    final events = <GeofenceEventModel>[];
    var page = 1;
    const limit = 1000;
    while (true) {
      final response = await _dio.get<Object?>(
        '/api/geofence-events',
        queryParameters: {
          'deviceId': deviceId,
          'from': from.toUtc().toIso8601String(),
          'to': to.toUtc().toIso8601String(),
          'page': page,
          'limit': limit,
        },
      );
      final body = response.data;
      if (body is! Map || body['data'] is! List) {
        throw const FormatException(
          'Geofence event response has an invalid format.',
        );
      }
      final pageEvents = (body['data'] as List)
          .map(GeofenceEventModel.fromJson)
          .toList();
      events.addAll(pageEvents);
      if (pageEvents.length < limit) return events;
      page++;
    }
  }

  FleetGeofenceModel _geofenceFromResponse(Object? value) {
    if (value is! Map || !value.containsKey('data')) {
      throw const FormatException('Geofence response has an invalid format.');
    }
    return FleetGeofenceModel.fromJson(value['data']);
  }
}
