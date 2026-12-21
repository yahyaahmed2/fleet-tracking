import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';

class GeofenceEventModel {
  const GeofenceEventModel(this.event);

  factory GeofenceEventModel.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Geofence event must be an object.');
    }
    final json = Map<String, dynamic>.from(value);
    final messageId = json['messageId'];
    final eventId = json['_id'];
    final deviceId = json['deviceId'];
    final geofenceId = json['geofenceId'];
    final geofenceName = json['geofenceName'];
    final type = json['type'];
    final latitude = json['lat'];
    final longitude = json['lng'];
    final occurredAtValue = json['occurredAt'];
    final occurredAt = occurredAtValue is String
        ? DateTime.tryParse(occurredAtValue)
        : occurredAtValue is DateTime
        ? occurredAtValue
        : null;
    if (deviceId is! String ||
        geofenceId is! String ||
        geofenceName is! String ||
        (type != 'enter' && type != 'leave') ||
        latitude is! num ||
        longitude is! num ||
        occurredAt == null ||
        (eventId is! String && messageId is! String)) {
      throw const FormatException(
        'Geofence event has invalid required fields.',
      );
    }
    return GeofenceEventModel(
      GeofenceEvent(
        id: eventId is String ? eventId : '$messageId:$geofenceId',
        deviceId: deviceId,
        geofenceId: geofenceId,
        geofenceName: geofenceName,
        transition: type == 'enter'
            ? GeofenceTransition.enter
            : GeofenceTransition.leave,
        position: GeoPoint(
          latitude: latitude.toDouble(),
          longitude: longitude.toDouble(),
        ),
        occurredAt: occurredAt,
      ),
    );
  }

  final GeofenceEvent event;
}
