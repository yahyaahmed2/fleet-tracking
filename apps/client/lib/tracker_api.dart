import 'package:dio/dio.dart';

abstract interface class TrackerApi {
  Future<List<FleetDevice>> fetchDevices();
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });
}

class FleetDevice {
  const FleetDevice({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.lastSeenAt,
  });

  factory FleetDevice.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Device entry must be an object.');
    }

    final json = Map<String, dynamic>.from(value);
    final id = json['_id'];
    final name = json['name'];
    final lastPosition = json['lastPosition'];
    final lastSeenAt = json['lastSeenAt'];
    if (id is! String ||
        name is! String ||
        lastPosition is! Map ||
        lastSeenAt is! String) {
      throw const FormatException('Device entry is missing required fields.');
    }

    final coordinates = lastPosition['coordinates'];
    final seenAt = DateTime.tryParse(lastSeenAt);
    if (coordinates is! List ||
        coordinates.length != 2 ||
        coordinates[0] is! num ||
        coordinates[1] is! num ||
        seenAt == null) {
      throw const FormatException('Device position or timestamp is invalid.');
    }

    return FleetDevice(
      id: id,
      name: name,
      longitude: (coordinates[0] as num).toDouble(),
      latitude: (coordinates[1] as num).toDouble(),
      lastSeenAt: seenAt,
    );
  }

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final DateTime lastSeenAt;
}

class FleetHistoryPoint {
  const FleetHistoryPoint({required this.latitude, required this.longitude});

  factory FleetHistoryPoint.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('History point must be an object.');
    }

    final json = Map<String, dynamic>.from(value);
    final latitude = json['lat'];
    final longitude = json['lng'];
    if (latitude is! num || longitude is! num) {
      throw const FormatException('History point has invalid coordinates.');
    }

    return FleetHistoryPoint(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );
  }

  final double latitude;
  final double longitude;
}

class DioTrackerApi implements TrackerApi {
  DioTrackerApi({required String baseUrl, Dio? dio})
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

  @override
  Future<List<FleetDevice>> fetchDevices() async {
    final response = await _dio.get<Object?>('/api/devices');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Device response has an invalid format.');
    }

    return (body['data'] as List).map(FleetDevice.fromJson).toList();
  }

  @override
  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  }) async {
    final points = <FleetHistoryPoint>[];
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
          .map(FleetHistoryPoint.fromJson)
          .toList();
      points.addAll(pagePoints);
      if (pagePoints.length < limit) return points;
      page++;
    }
  }
}
