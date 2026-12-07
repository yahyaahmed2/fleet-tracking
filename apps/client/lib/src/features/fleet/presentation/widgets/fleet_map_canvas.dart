import 'package:flutter/foundation.dart';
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
    required this.markerRotations,
    required this.vehicleIcon,
    required this.drawingMode,
    required this.polygonDraft,
    required this.onTap,
    required this.onVehicleTap,
    required this.onMapCreated,
  });

  static const LatLng _cairo = LatLng(30.0444, 31.2357);

  final FleetMapState state;
  final Map<String, LatLng> markerPositions;
  final Map<String, double> markerRotations;
  final BitmapDescriptor? vehicleIcon;
  final GeofenceDrawingMode? drawingMode;
  final List<LatLng> polygonDraft;
  final ValueChanged<LatLng> onTap;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final ValueChanged<GoogleMapController> onMapCreated;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return const ColoredBox(
        color: Color(0xFFE9EFEB),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map_outlined, size: 40, color: Color(0xFF66716E)),
              SizedBox(height: 10),
              Text(
                'Map view is disabled on web.',
                style: TextStyle(color: Color(0xFF66716E)),
              ),
            ],
          ),
        ),
      );
    }

    return GoogleMap(
      initialCameraPosition: const CameraPosition(target: _cairo, zoom: 12.5),
      markerType: GoogleMapMarkerType.marker,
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
  }

  Set<Marker> _markers() {
    final playbackDeviceId = state.historyPlaybackDeviceId;
    if (playbackDeviceId != null) {
      if (state.historyPoints.isEmpty) return {};
      final position = HistoryPlayback.positionAt(
        points: state.historyPoints,
        progress: state.historyPlaybackProgress,
      );
      return {
        _vehicleMarker(
          markerId: const MarkerId('history-playback-position'),
          position: markerPositions['history-playback-position'] ?? position,
          rotation: markerRotations['history-playback-position'] ?? 0,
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
        return _vehicleMarker(
          markerId: MarkerId(vehicle.deviceId),
          position:
              markerPositions[vehicle.deviceId] ?? _toLatLng(vehicle.position),
          rotation: markerRotations[vehicle.deviceId] ?? vehicle.heading ?? 0,
          onTap: () => onVehicleTap(vehicle),
          infoWindow: InfoWindow(
            title: vehicle.name ?? vehicle.deviceId,
            snippet: vehicle.speed == null
                ? vehicle.deviceId
                : '${vehicle.speed!.toStringAsFixed(0)} km/h | Heading: ${vehicle.heading!.toInt()}°',
          ),
        );
      }),
      ...GeofenceMapOverlays.eventMarkers(state.geofenceEvents),
    };
  }

  Marker _vehicleMarker({
    required MarkerId markerId,
    required LatLng position,
    required double rotation,
    required InfoWindow infoWindow,
    VoidCallback? onTap,
  }) {
    final icon = vehicleIcon ?? BitmapDescriptor.defaultMarker;
    if (kIsWeb) {
      return AdvancedMarker(
        markerId: markerId,
        position: position,
        rotation: rotation,
        icon: icon,
        flat: true,
        anchor: const Offset(0.5, 0.5),
        infoWindow: infoWindow,
        onTap: onTap,
      );
    }
    return Marker(
      markerId: markerId,
      position: position,
      rotation: rotation,
      icon: icon,
      flat: true,
      anchor: const Offset(0.5, 0.5),
      infoWindow: infoWindow,
      onTap: onTap,
    );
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
