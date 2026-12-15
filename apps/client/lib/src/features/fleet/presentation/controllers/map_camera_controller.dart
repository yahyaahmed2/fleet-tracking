import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/history/presentation/utils/history_playback.dart';

class MapCameraController {
  GoogleMapController? _controller;

  void attach(GoogleMapController controller) {
    if (identical(_controller, controller)) return;
    _controller?.dispose();
    _controller = controller;
  }

  Future<void> moveTo(LatLng position, {double? zoom}) async {
    final controller = _controller;
    if (controller == null) return;
    final update = zoom == null
        ? CameraUpdate.newLatLng(position)
        : CameraUpdate.newLatLngZoom(position, zoom);
    await controller.animateCamera(update);
  }

  Future<void> followPlayback(FleetMapState state) async {
    final controller = _controller;
    if (controller == null || state.historyPoints.isEmpty) return;
    await controller.moveCamera(
      CameraUpdate.newLatLng(_playbackPosition(state)),
    );
  }

  Future<void> fitPlayback(FleetMapState state) =>
      moveTo(_playbackPosition(state), zoom: 15);

  LatLng _playbackPosition(FleetMapState state) => HistoryPlayback.positionAt(
    points: state.historyPoints,
    progress: state.historyPlaybackProgress,
  );

  void dispose() {
    _controller?.dispose();
    _controller = null;
  }
}
