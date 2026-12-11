import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';

class FleetGeofenceModel {
  const FleetGeofenceModel(this.geofence);

  factory FleetGeofenceModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Geofence must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final id = json['_id'];
    final name = json['name'];
    final type = json['type'];
    final active = json['active'];
    final deviceIds = json['deviceIds'];
    if (id is! String ||
        name is! String ||
        active is! bool ||
        (type != 'circle' && type != 'polygon') ||
        (deviceIds != null &&
            (deviceIds is! List || deviceIds.any((item) => item is! String)))) {
      throw const FormatException('Geofence has invalid required fields.');
    }
    if (type == 'circle') {
      final center = json['center'];
      final radiusMeters = json['radiusMeters'];
      if (center is! Map ||
          center['lat'] is! num ||
          center['lng'] is! num ||
          radiusMeters is! num) {
        throw const FormatException('Circle geofence has invalid geometry.');
      }
      return FleetGeofenceModel(
        FleetGeofence(
          id: id,
          name: name,
          shape: GeofenceShape.circle,
          center: GeoPoint(
            latitude: (center['lat'] as num).toDouble(),
            longitude: (center['lng'] as num).toDouble(),
          ),
          radiusMeters: radiusMeters.toDouble(),
          deviceIds: deviceIds == null
              ? const []
              : List<String>.from(deviceIds),
          active: active,
        ),
      );
    }

    final coordinates = json['coordinates'];
    if (coordinates is! List ||
        coordinates.any(
          (point) =>
              point is! List ||
              point.length != 2 ||
              point[0] is! num ||
              point[1] is! num,
        )) {
      throw const FormatException('Polygon geofence has invalid coordinates.');
    }
    return FleetGeofenceModel(
      FleetGeofence(
        id: id,
        name: name,
        shape: GeofenceShape.polygon,
        vertices: coordinates
            .map(
              (point) => GeoPoint(
                longitude: (point[0] as num).toDouble(),
                latitude: (point[1] as num).toDouble(),
              ),
            )
            .toList(),
        deviceIds: deviceIds == null ? const [] : List<String>.from(deviceIds),
        active: active,
      ),
    );
  }

  final FleetGeofence geofence;

  Map<String, Object?> toCreateJson() => {
    'name': geofence.name,
    'type': geofence.shape.name,
    'active': geofence.active,
    if (geofence.shape == GeofenceShape.circle)
      'center': {
        'lat': geofence.center!.latitude,
        'lng': geofence.center!.longitude,
      },
    if (geofence.shape == GeofenceShape.circle)
      'radiusMeters': geofence.radiusMeters,
    if (geofence.shape == GeofenceShape.polygon)
      'coordinates': geofence.vertices
          .map((point) => [point.longitude, point.latitude])
          .toList(),
  };
}
