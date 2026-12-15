import 'package:dio/dio.dart';

import '../models/fleet_device_model.dart';

class DevicesRemoteDataSource {
  const DevicesRemoteDataSource({required this._dio});

  final Dio _dio;

  String get apiBaseUrl => _dio.options.baseUrl;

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

  Future<List<FleetDeviceModel>> fetchDevices() async {
    final response = await _dio.get<Object?>('/api/devices');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Device response has an invalid format.');
    }
    return (body['data'] as List).map(FleetDeviceModel.fromJson).toList();
  }
}
