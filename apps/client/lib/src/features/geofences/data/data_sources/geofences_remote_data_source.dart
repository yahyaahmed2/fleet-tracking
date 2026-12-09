import 'package:dio/dio.dart';

import '../models/fleet_geofence_model.dart';
import '../models/geofence_event_model.dart';

class GeofencesRemoteDataSource {
  const GeofencesRemoteDataSource({required this._dio});

  final Dio _dio;

  String get apiBaseUrl => _dio.options.baseUrl;

  Future<List<FleetGeofenceModel>> fetchGeofences() async {
    final response = await _dio.get<Object?>('/api/geofences');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Geofence response has an invalid format.');
    }
    return (body['data'] as List).map(FleetGeofenceModel.fromJson).toList();
  }

  Future<FleetGeofenceModel> createGeofence(FleetGeofenceModel geofence) async {
    final response = await _dio.post<Object?>(
      '/api/geofences',
      data: geofence.toCreateJson(),
    );
    return _geofenceFromResponse(response.data);
  }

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

  Future<void> deleteGeofence(String geofenceId) async {
    await _dio.delete<Object?>(
      '/api/geofences/${Uri.encodeComponent(geofenceId)}',
    );
  }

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
