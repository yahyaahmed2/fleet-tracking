import 'package:dio/dio.dart';

import '../models/fleet_device_model.dart';
import '../models/fleet_history_point_model.dart';

class TrackerRemoteDataSource {
  TrackerRemoteDataSource({required String baseUrl, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  final Dio _dio;

  Future<List<FleetDeviceModel>> fetchDevices() async {
    final response = await _dio.get<Object?>('/api/devices');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Device response has an invalid format.');
    }
    return (body['data'] as List).map(FleetDeviceModel.fromJson).toList();
  }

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
}
