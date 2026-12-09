import 'package:google_maps_flutter/google_maps_flutter.dart';

enum GeofenceDrawingMode { circle, polygon }

class CircleGeofenceDraft {
  const CircleGeofenceDraft({required this.name, required this.radiusMeters});

  final String name;
  final double radiusMeters;
}

class PolygonGeofenceDraft {
  PolygonGeofenceDraft({required this.name, required List<LatLng> points})
    : points = List.unmodifiable(points);

  final String name;
  final List<LatLng> points;
}
