import 'package:equatable/equatable.dart';

import 'package:client/src/core/domain/entities/geo_point.dart';

enum GeofenceShape { circle, polygon }

class FleetGeofence extends Equatable {
  FleetGeofence({
    this.id,
    required this.name,
    required this.shape,
    this.center,
    this.radiusMeters,
    List<GeoPoint> vertices = const [],
    List<String> deviceIds = const [],
    this.active = true,
  }) : vertices = List.unmodifiable(vertices),
       deviceIds = List.unmodifiable(deviceIds);

  final String? id;
  final String name;
  final GeofenceShape shape;
  final GeoPoint? center;
  final double? radiusMeters;
  final List<GeoPoint> vertices;
  final List<String> deviceIds;
  final bool active;

  @override
  List<Object?> get props => [
    id,
    name,
    shape,
    center,
    radiusMeters,
    vertices,
    deviceIds,
    active,
  ];
}
