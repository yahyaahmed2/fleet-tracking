import '../../domain/entities/fleet_history_point.dart';

class FleetHistoryPointModel {
  const FleetHistoryPointModel({
    required this.latitude,
    required this.longitude,
  });

  factory FleetHistoryPointModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('History point must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final latitude = json['lat'];
    final longitude = json['lng'];
    if (latitude is! num || longitude is! num) {
      throw const FormatException('History point has invalid coordinates.');
    }
    return FleetHistoryPointModel(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );
  }

  final double latitude;
  final double longitude;

  FleetHistoryPoint toEntity() =>
      FleetHistoryPoint(latitude: latitude, longitude: longitude);
}
