import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../controllers/fleet_map_page_controller.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';
import '../widgets/fleet_map_canvas.dart';
import '../widgets/fleet_map_state_listeners.dart';
import '../widgets/live_overlays.dart';
import '../widgets/playback_overlay.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, required this.socketUrl});

  final String socketUrl;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage>
    with SingleTickerProviderStateMixin {
  late final FleetMapPageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FleetMapPageController(vsync: this);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FleetMapStateListeners(
    onVehiclesChanged: (state) =>
        _controller.markerAnimator.seed(state.filteredVehicles),
    onGeofenceAlert: (state) => _controller.handleGeofenceAlert(context, state),
    onPlaybackChanged: _controller.handlePlayback,
    onTelemetryChanged: _controller.handleTelemetry,
    child: BlocBuilder<FleetMapCubit, FleetMapState>(
      builder: (context, state) => AnimatedBuilder(
        animation: _controller.drawingController,
        builder: (context, _) => Scaffold(
          body: Stack(
            children: [
              AnimatedBuilder(
                animation: _controller.markerAnimator,
                builder: (context, _) => FleetMapCanvas(
                  state: state,
                  markerPositions: _controller.markerAnimator.positions,
                  drawingMode: _controller.drawingController.mode,
                  polygonDraft: _controller.drawingController.polygonPoints,
                  onTap: (location) => _controller.onMapTap(context, location),
                  onVehicleTap: (vehicle) =>
                      unawaited(_controller.focusVehicle(context, vehicle)),
                  onMapCreated: (controller) =>
                      _controller.onMapCreated(controller, state),
                ),
              ),
              if (state.historyPlaybackDeviceId != null)
                PlaybackOverlay(state: state)
              else
                LiveOverlays(
                  state: state,
                  socketUrl: widget.socketUrl,
                  searchController: _controller.searchController,
                  onManageGeofences: () => unawaited(
                    _controller.geofenceActions.openManager(
                      context,
                      _controller.drawingController,
                    ),
                  ),
                  onVehicleTap: (vehicle) =>
                      unawaited(_controller.focusVehicle(context, vehicle)),
                  onAddVehicle: () =>
                      unawaited(_controller.addVehicle(context)),
                  onRetry: () =>
                      unawaited(context.read<FleetMapCubit>().loadDevices()),
                  onSearchChanged: (query) =>
                      context.read<FleetMapCubit>().setSearchQuery(query),
                  onStopFollowing: () =>
                      context.read<FleetMapCubit>().stopFollowing(),
                  onHistoryDaySelected: (day) =>
                      context.read<FleetMapCubit>().selectHistoryDay(day),
                  onPlayHistory: (selectedVehicle) async {
                    final selectedDay = state.selectedHistoryDay;
                    if (selectedDay == null) return;
                    await context.read<FleetMapCubit>().loadHistory(
                      selectedVehicle,
                      day: selectedDay,
                    );
                  },
                  drawingMode: _controller.drawingController.mode,
                  polygonPointCount:
                      _controller.drawingController.polygonPointCount,
                  onUndoDrawing: _controller.drawingController.undo,
                  onCancelDrawing: _controller.drawingController.cancel,
                  onFinishPolygon: () =>
                      _controller.finishPolygonDrawing(context),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
