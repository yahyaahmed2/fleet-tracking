import 'package:equatable/equatable.dart';

import 'geo_point.dart';

class FleetDevice extends Equatable {
  const FleetDevice({
    required this.id,
    required this.name,
    required this.position,
    required this.lastSeenAt,
  });

  final String id;
  final String name;
  final GeoPoint position;
  final DateTime lastSeenAt;

  @override
  List<Object> get props => [id, name, position, lastSeenAt];
}
