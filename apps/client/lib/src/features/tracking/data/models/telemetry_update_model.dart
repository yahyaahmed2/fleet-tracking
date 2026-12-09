import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/tracking/domain/entities/telemetry_update.dart';

class TelemetryUpdateModel {
  const TelemetryUpdateModel({
    required this.deviceId,
    required this.position,
    required this.speed,
    required this.heading,
    required this.ignition,
    required this.battery,
    required this.recordedAt,
  });

  static TelemetryUpdateModel? fromSocketPayload(Object? payload) {
    if (payload is! Map) return null;
    final data = Map<String, dynamic>.from(payload);
    final deviceId = data['deviceId'];
    final latitude = data['lat'];
    final longitude = data['lng'];
    if (deviceId is! String || latitude is! num || longitude is! num) {
      return null;
    }
    final speed = data['speed'];
    final heading = data['heading'];
    final ignition = data['ignition'];
    final battery = data['battery'];
    final recordedAt = data['recordedAt'];
    return TelemetryUpdateModel(
      deviceId: deviceId,
      position: GeoPoint(
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
      ),
      speed: speed is num ? speed.toDouble() : 0,
      heading: heading is num ? heading.toDouble() : 0,
      ignition: ignition is bool ? ignition : false,
      battery: battery is num ? battery.toInt() : 0,
      recordedAt: recordedAt is String ? DateTime.tryParse(recordedAt) : null,
    );
  }

  final String deviceId;
  final GeoPoint position;
  final double speed;
  final double heading;
  final bool ignition;
  final int battery;
  final DateTime? recordedAt;

  TelemetryUpdate toEntity() => TelemetryUpdate(
    deviceId: deviceId,
    position: position,
    speed: speed,
    heading: heading,
    ignition: ignition,
    battery: battery,
    recordedAt: recordedAt,
  );
}
