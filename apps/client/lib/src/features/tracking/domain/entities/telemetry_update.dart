import 'package:equatable/equatable.dart';

import 'package:client/src/core/domain/entities/geo_point.dart';

class TelemetryUpdate extends Equatable {
  const TelemetryUpdate({
    required this.deviceId,
    required this.position,
    required this.speed,
    required this.heading,
    required this.ignition,
    required this.battery,
    required this.recordedAt,
  });

  final String deviceId;
  final GeoPoint position;
  final double speed;
  final double heading;
  final bool ignition;
  final int battery;
  final DateTime? recordedAt;

  @override
  List<Object?> get props => [
    deviceId,
    position,
    speed,
    heading,
    ignition,
    battery,
    recordedAt,
  ];
}
