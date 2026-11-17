import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../cubit/fleet_map_state.dart';
import '../models/geofence_drawing_draft.dart';
import '../utils/history_playback.dart';
import 'geofence_map_overlays.dart';

class FleetMapCanvas extends StatelessWidget {
  const FleetMapCanvas({
    super.key,
    required this.state,
    required this.markerPositions,
    required this.drawingMode,
    required this.polygonDraft,
    required this.onTap,
    required this.onVehicleTap,
    required this.onMapCreated,
  });

  static const LatLng _cairo = LatLng(30.0444, 31.2357);

  final FleetMapState state;
  final Map<String, LatLng> markerPositions;
  final GeofenceDrawingMode? drawingMode;
  final List<LatLng> polygonDraft;
  final ValueChanged<LatLng> onTap;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final ValueChanged<GoogleMapController> onMapCreated;

  @override
  Widget build(BuildContext context) => GoogleMap(
    initialCameraPosition: const CameraPosition(target: _cairo, zoom: 12.5),
    markers: _markers(),
    circles: GeofenceMapOverlays.circles(state.geofences),
    polygons: {
      ...GeofenceMapOverlays.polygons(state.geofences),
      if (drawingMode == GeofenceDrawingMode.polygon &&
          polygonDraft.length >= 3)
        Polygon(
          polygonId: const PolygonId('geofence-draft-fill'),
          points: polygonDraft,
          fillColor: const Color(0xFFB9742D).withValues(alpha: 0.12),
          strokeColor: const Color(0xFFB9742D),
          strokeWidth: 3,
        ),
    },
    polylines: _polylines(),
    onTap: onTap,
    mapToolbarEnabled: false,
    myLocationButtonEnabled: false,
    onMapCreated: onMapCreated,
  );

  Set<Marker> _markers() {
    final playbackDeviceId = state.historyPlaybackDeviceId;
    if (playbackDeviceId != null) {
      if (state.historyPoints.isEmpty) return {};
      final position = HistoryPlayback.positionAt(
        points: state.historyPoints,
        progress: state.historyPlaybackProgress,
      );
      return {
        Marker(
          markerId: const MarkerId('history-playback-position'),
          position: position,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(
            title: state.vehicle(playbackDeviceId)?.name ?? playbackDeviceId,
            snippet: _formatTime(
              HistoryPlayback.timeAt(
                points: state.historyPoints,
                progress: state.historyPlaybackProgress,
              ),
            ),
          ),
        ),
        ...GeofenceMapOverlays.eventMarkers(state.geofenceEvents),
      };
    }

    return {
      ...state.filteredVehicles.map((vehicle) {
        return Marker(
          markerId: MarkerId(vehicle.deviceId),
          position:
              markerPositions[vehicle.deviceId] ?? _toLatLng(vehicle.position),
          icon: BitmapDescriptor.defaultMarker,
          infoWindow: InfoWindow(
            title: vehicle.name ?? vehicle.deviceId,
            snippet: vehicle.speed == null
                ? vehicle.deviceId
                : '${vehicle.speed!.toStringAsFixed(0)} km/h | Heading: ${vehicle.heading!.toInt()}°',
          ),
          onTap: () => onVehicleTap(vehicle),
        );
      }),
      ...GeofenceMapOverlays.eventMarkers(state.geofenceEvents),
    };
  }

  Set<Polyline> _polylines() {
    final lines = <Polyline>{};
    final points = state.historyPoints;
    if (points.length >= 2) {
      lines.add(
        Polyline(
          polylineId: const PolylineId('vehicle-history'),
          points: points.map(_historyToLatLng).toList(),
          color: const Color(0xFF167D72),
          width: 5,
        ),
      );
    }
    if (drawingMode == GeofenceDrawingMode.polygon &&
        polygonDraft.length >= 2) {
      lines.add(
        Polyline(
          polylineId: const PolylineId('geofence-draft-line'),
          points: polygonDraft,
          color: const Color(0xFFB9742D),
          width: 3,
        ),
      );
    }
    return lines;
  }

  static LatLng _toLatLng(GeoPoint point) =>
      GeofenceMapOverlays.toLatLng(point);

  static LatLng _historyToLatLng(FleetHistoryPoint point) =>
      LatLng(point.latitude, point.longitude);

  static String _formatTime(DateTime? time) {
    if (time == null) return '';
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
