import 'package:client/src/features/devices/domain/entities/fleet_device.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';

class FleetDeviceModel {
  const FleetDeviceModel({
    required this.id,
    required this.name,
    required this.position,
    required this.lastSeenAt,
  });

  factory FleetDeviceModel.fromJson(Object? value) {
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
    return FleetDeviceModel(
      id: id,
      name: name,
      position: GeoPoint(
        longitude: (coordinates[0] as num).toDouble(),
        latitude: (coordinates[1] as num).toDouble(),
      ),
      lastSeenAt: seenAt,
    );
  }

  final String id;
  final String name;
  final GeoPoint position;
  final DateTime lastSeenAt;

  FleetDevice toEntity() => FleetDevice(
    id: id,
    name: name,
    position: position,
    lastSeenAt: lastSeenAt,
  );
}
