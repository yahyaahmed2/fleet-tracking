import 'package:google_maps_flutter/google_maps_flutter.dart';

class VehicleTelemetry {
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
  final LatLng position;
  final double? speed;
  final double? heading;
  final bool? ignition;
  final int? battery;
  final DateTime? lastSeenAt;
}
