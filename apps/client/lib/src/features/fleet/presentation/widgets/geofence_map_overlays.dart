import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/geofence_event.dart';

abstract final class GeofenceMapOverlays {
  static LatLng toLatLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);

  static Set<Marker> eventMarkers(List<GeofenceEvent> events) => events
      .map(
        (event) => Marker(
          markerId: MarkerId('geofence-event-${event.id}'),
          position: toLatLng(event.position),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            event.transition == GeofenceTransition.enter
                ? BitmapDescriptor.hueGreen
                : BitmapDescriptor.hueRed,
          ),
          infoWindow: InfoWindow(
            title:
                '${event.transition == GeofenceTransition.enter ? 'Entered' : 'Left'} ${event.geofenceName}',
            snippet:
                '${event.deviceId} · ${_formatEventTime(event.occurredAt)}',
          ),
        ),
      )
      .toSet();

  static Set<Circle> circles(List<FleetGeofence> geofences) => geofences
      .where(
        (geofence) =>
            geofence.shape == GeofenceShape.circle &&
            geofence.center != null &&
            geofence.radiusMeters != null,
      )
      .map(
        (geofence) => Circle(
          circleId: CircleId('geofence-${geofence.id}'),
          center: toLatLng(geofence.center!),
          radius: geofence.radiusMeters!,
          fillColor:
              (geofence.active
                      ? const Color(0xFF167D72)
                      : const Color(0xFF66716E))
                  .withValues(alpha: 0.14),
          strokeColor: geofence.active
              ? const Color(0xFF167D72)
              : const Color(0xFF66716E),
          strokeWidth: 2,
        ),
      )
      .toSet();

  static Set<Polygon> polygons(List<FleetGeofence> geofences) => geofences
      .where(
        (geofence) =>
            geofence.shape == GeofenceShape.polygon &&
            geofence.vertices.length >= 3,
      )
      .map(
        (geofence) => Polygon(
          polygonId: PolygonId('geofence-${geofence.id}'),
          points: geofence.vertices.map(toLatLng).toList(),
          fillColor:
              (geofence.active
                      ? const Color(0xFF167D72)
                      : const Color(0xFF66716E))
                  .withValues(alpha: 0.14),
          strokeColor: geofence.active
              ? const Color(0xFF167D72)
              : const Color(0xFF66716E),
          strokeWidth: 2,
        ),
      )
      .toSet();

  static String _formatEventTime(DateTime time) {
    final local = time.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
