import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../controllers/fleet_map_page_controller.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';
import '../widgets/fleet_map_canvas.dart';
import '../widgets/fleet_map_state_listeners.dart';
import '../widgets/live_overlays.dart';
import '../widgets/playback_overlay.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, required this.socketUrl, this.onSignOut});

  final String socketUrl;
  final VoidCallback? onSignOut;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage>
    with SingleTickerProviderStateMixin {
  late final FleetMapPageController _controller;
  Future<BitmapDescriptor>? _vehicleIconFuture;
  BitmapDescriptor? _vehicleIcon;
  double? _vehicleIconPixelRatio;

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pixelRatio = MediaQuery.of(context).devicePixelRatio;
    if (_vehicleIconPixelRatio == pixelRatio) return;
    _vehicleIconPixelRatio = pixelRatio;
    _vehicleIcon = null;
    _vehicleIconFuture = _createVehicleIcon(pixelRatio).then((icon) {
      _vehicleIcon = icon;
      return icon;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BitmapDescriptor>(
    future: _vehicleIconFuture,
    builder: (context, snapshot) {
      if (snapshot.hasError) return ErrorWidget(snapshot.error!);
      return _buildPage(context, _vehicleIcon ?? snapshot.data);
    },
  );

  Widget _buildPage(BuildContext context, BitmapDescriptor? vehicleIcon) =>
      FleetMapStateListeners(
        onVehiclesChanged: (state) =>
            _controller.markerAnimator.seed(state.filteredVehicles),
        onGeofenceAlert: (state) =>
            _controller.handleGeofenceAlert(context, state),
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
                      markerRotations: _controller.markerAnimator.rotations,
                      vehicleIcon: vehicleIcon,
                      drawingMode: _controller.drawingController.mode,
                      polygonDraft: _controller.drawingController.polygonPoints,
                      onTap: (location) =>
                          _controller.onMapTap(context, location),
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
                      onSignOut: widget.onSignOut,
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
                      onRetry: () => unawaited(
                        context.read<FleetMapCubit>().loadDevices(),
                      ),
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

  static Future<BitmapDescriptor> _createVehicleIcon(
    double devicePixelRatio,
  ) async {
    const logicalSize = 44.0;
    final pictureInfo = await vg.loadPicture(
      const SvgAssetLoader('assets/car.svg'),
      null,
    );
    try {
      final scale = math.min(
        logicalSize / pictureInfo.size.width,
        logicalSize / pictureInfo.size.height,
      );
      final renderedWidth = pictureInfo.size.width * scale;
      final renderedHeight = pictureInfo.size.height * scale;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..scale(devicePixelRatio)
        ..translate(
          (logicalSize - renderedWidth) / 2,
          (logicalSize - renderedHeight) / 2,
        )
        ..scale(scale)
        ..drawPicture(pictureInfo.picture);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(
          (logicalSize * devicePixelRatio).round(),
          (logicalSize * devicePixelRatio).round(),
        );
        try {
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (byteData == null) {
            throw StateError('Unable to encode the vehicle SVG as PNG.');
          }
          return BitmapDescriptor.bytes(
            byteData.buffer.asUint8List(
              byteData.offsetInBytes,
              byteData.lengthInBytes,
            ),
            imagePixelRatio: devicePixelRatio,
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      pictureInfo.picture.dispose();
    }
  }
}
