import 'package:client/src/features/geofences/data/models/fleet_geofence_model.dart';
import 'package:client/src/features/geofences/data/models/geofence_event_model.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads and serializes circle geofence data', () {
    final model = FleetGeofenceModel.fromJson({
      '_id': 'zone-1',
      'name': 'Depot',
      'type': 'circle',
      'center': {'lat': 30, 'lng': 31},
      'radiusMeters': 500,
      'deviceIds': ['TRK-1'],
      'active': true,
    });

    expect(model.geofence.shape, GeofenceShape.circle);
    expect(model.geofence.center?.latitude, 30);
    expect(model.toCreateJson(), {
      'name': 'Depot',
      'type': 'circle',
      'active': true,
      'center': {'lat': 30, 'lng': 31},
      'radiusMeters': 500,
    });
  });

  test('reads polygon coordinates in longitude-latitude order', () {
    final model = FleetGeofenceModel.fromJson({
      '_id': 'zone-2',
      'name': 'Yard',
      'type': 'polygon',
      'coordinates': [
        [31, 30],
        [32, 30],
        [32, 31],
      ],
      'deviceIds': [],
      'active': false,
    });

    expect(model.geofence.shape, GeofenceShape.polygon);
    expect(model.geofence.vertices.first.latitude, 30);
    expect(model.geofence.vertices.first.longitude, 31);
    expect(model.toCreateJson()['coordinates'], [
      [31, 30],
      [32, 30],
      [32, 31],
    ]);
  });

  test('parses persisted geofence event and socket alert payloads', () {
    final event = GeofenceEventModel.fromJson({
      'messageId': 'message-1',
      'deviceId': 'TRK-1',
      'geofenceId': 'zone-1',
      'geofenceName': 'Depot',
      'type': 'leave',
      'lat': 30,
      'lng': 31,
      'occurredAt': '2026-11-10T09:00:00.000Z',
    }).event;

    expect(event.id, 'message-1:zone-1');
    expect(event.transition, GeofenceTransition.leave);
    expect(event.occurredAt, DateTime.utc(2026, 11, 10, 9));
  });
}
