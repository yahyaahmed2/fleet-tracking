import 'package:equatable/equatable.dart';

import 'package:client/src/core/domain/entities/geo_point.dart';

enum GeofenceTransition { enter, leave }

class GeofenceEvent extends Equatable {
  const GeofenceEvent({
    required this.id,
    required this.deviceId,
    required this.geofenceId,
    required this.geofenceName,
    required this.transition,
    required this.position,
    required this.occurredAt,
  });

  final String id;
  final String deviceId;
  final String geofenceId;
  final String geofenceName;
  final GeofenceTransition transition;
  final GeoPoint position;
  final DateTime occurredAt;

  @override
  List<Object?> get props => [
    id,
    deviceId,
    geofenceId,
    geofenceName,
    transition,
    position,
    occurredAt,
  ];
}
