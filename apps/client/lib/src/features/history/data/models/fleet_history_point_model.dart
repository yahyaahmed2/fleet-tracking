import 'package:client/src/features/history/domain/entities/fleet_history_point.dart';

class FleetHistoryPointModel {
  const FleetHistoryPointModel({
    required this.latitude,
    required this.longitude,
    this.recordedAt,
  });

  factory FleetHistoryPointModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('History point must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final latitude = json['lat'];
    final longitude = json['lng'];
    final recordedAtValue = json['recordedAt'];
    if (latitude is! num || longitude is! num) {
      throw const FormatException('History point has invalid coordinates.');
    }
    return FleetHistoryPointModel(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      recordedAt: recordedAtValue is String
          ? DateTime.tryParse(recordedAtValue)
          : null,
    );
  }

  final double latitude;
  final double longitude;
  final DateTime? recordedAt;

  FleetHistoryPoint toEntity() => FleetHistoryPoint(
    latitude: latitude,
    longitude: longitude,
    recordedAt: recordedAt,
  );
}
