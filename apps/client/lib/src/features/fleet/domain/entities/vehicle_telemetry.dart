import 'package:equatable/equatable.dart';

import 'geo_point.dart';

class VehicleTelemetry extends Equatable {
  const VehicleTelemetry({
    required this.deviceId,
    required this.position,
    this.name,
    this.speed,
    this.heading,
    this.ignition,
    this.battery,
    this.lastSeenAt,
  });

  final String deviceId;
  final String? name;
  final GeoPoint position;
  final double? speed;
  final double? heading;
  final bool? ignition;
  final int? battery;
  final DateTime? lastSeenAt;

  @override
  List<Object?> get props => [
    deviceId,
    name,
    position,
    speed,
    heading,
    ignition,
    battery,
    lastSeenAt,
  ];
}
