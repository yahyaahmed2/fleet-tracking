import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/geofences/domain/entities/geofence_event.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/history/presentation/utils/history_playback.dart';
import 'package:client/src/features/devices/presentation/widgets/add_device_dialog.dart';
import 'package:client/src/features/fleet/presentation/controllers/geofence_actions.dart';
import 'package:client/src/features/geofences/presentation/controllers/geofence_drawing_controller.dart';
import 'package:client/src/features/fleet/presentation/controllers/map_camera_controller.dart';
import 'package:client/src/features/tracking/presentation/controllers/marker_animator.dart';

class FleetMapPageController {
  FleetMapPageController({required TickerProvider vsync})
    : markerAnimator = MarkerAnimator(vsync: vsync),
      drawingController = GeofenceDrawingController(),
      cameraController = MapCameraController(),
      geofenceActions = const GeofenceActions(),
      searchController = TextEditingController();

  final MarkerAnimator markerAnimator;
  final GeofenceDrawingController drawingController;
  final MapCameraController cameraController;
  final GeofenceActions geofenceActions;
  final TextEditingController searchController;

  String? _lastPlaybackDeviceId;
  String? _fittedPlaybackDeviceId;

  Future<void> addVehicle(BuildContext context) async {
    final cubit = context.read<FleetMapCubit>();
    final added = await showDialog<bool>(
      context: context,
      builder: (_) =>
          AddDeviceDialog(addSimulatedDevice: cubit.addSimulatedDevice),
    );
    if (added != true || !context.mounted) return;
    await cubit.loadDevices();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vehicle added. Simulation started.')),
      );
    }
  }

  void handleGeofenceAlert(BuildContext context, FleetMapState state) {
    final event = state.lastGeofenceAlert;
    if (event == null) return;
    final entered = event.transition == GeofenceTransition.enter;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          backgroundColor: entered
              ? const Color(0xFF168A5B)
              : const Color(0xFFB63D32),
          content: Text(
            '${event.deviceId} ${entered ? 'entered' : 'left'} ${event.geofenceName}',
            style: const TextStyle(color: Colors.white),
          ),
          leading: Icon(
            entered ? Icons.login : Icons.logout,
            color: Colors.white,
          ),
          actions: [
            TextButton(
              onPressed: messenger.hideCurrentMaterialBanner,
              child: const Text(
                'Dismiss',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
  }

  void handlePlayback(FleetMapState state) {
    final previousDeviceId = _lastPlaybackDeviceId;
    final deviceId = state.historyPlaybackDeviceId;
    _lastPlaybackDeviceId = deviceId;
    if (deviceId != previousDeviceId) {
      _fittedPlaybackDeviceId = null;
      markerAnimator.remove('history-playback-position');
    }

    if (deviceId != null && state.historyPoints.isNotEmpty) {
      markerAnimator.animateToPosition(
        'history-playback-position',
        HistoryPlayback.positionAt(
          points: state.historyPoints,
          progress: state.historyPlaybackProgress,
        ),
        duration: const Duration(milliseconds: 100),
      );
      if (_fittedPlaybackDeviceId != deviceId) {
        _fittedPlaybackDeviceId = deviceId;
        unawaited(cameraController.fitPlayback(state));
      } else {
        unawaited(cameraController.followPlayback(state));
      }
    } else if (previousDeviceId != null && deviceId == null) {
      _moveToFocusedVehicle(state);
    } else if (state.followDeviceId != null) {
      _moveToFocusedVehicle(state);
    }
  }

  void handleTelemetry(FleetMapState state) {
    final vehicle = state.vehicle(state.lastTelemetryDeviceId);
    if (vehicle == null) return;
    markerAnimator.animateTo(vehicle);
    if (state.historyPlaybackDeviceId == null &&
        state.followDeviceId == vehicle.deviceId) {
      unawaited(cameraController.moveTo(_toLatLng(vehicle.position)));
    }
  }

  void onMapTap(BuildContext context, LatLng location) {
    final circleDraft = drawingController.placeCircle();
    if (circleDraft != null) {
      unawaited(geofenceActions.createCircle(context, location, circleDraft));
    } else {
      drawingController.addPolygonPoint(location);
    }
  }

  void finishPolygonDrawing(BuildContext context) {
    final draft = drawingController.finishPolygon();
    if (draft != null) {
      unawaited(geofenceActions.createPolygon(context, draft));
    }
  }

  Future<void> focusVehicle(
    BuildContext context,
    VehicleTelemetry vehicle,
  ) async {
    unawaited(context.read<FleetMapCubit>().focusVehicle(vehicle));
    await cameraController.moveTo(_toLatLng(vehicle.position), zoom: 15);
  }

  void _moveToFocusedVehicle(FleetMapState state) {
    final vehicle = state.vehicle(
      state.followDeviceId ?? state.selectedDeviceId,
    );
    if (vehicle != null) {
      unawaited(cameraController.moveTo(_toLatLng(vehicle.position), zoom: 15));
    }
  }

  void onMapCreated(GoogleMapController controller, FleetMapState state) {
    cameraController.attach(controller);
    if (state.historyPlaybackDeviceId != null &&
        state.historyPoints.isNotEmpty) {
      unawaited(cameraController.fitPlayback(state));
    } else if (state.historyPlaybackDeviceId == null) {
      _moveToFocusedVehicle(state);
    }
  }

  void dispose() {
    markerAnimator.dispose();
    drawingController.dispose();
    cameraController.dispose();
    searchController.dispose();
  }

  static LatLng _toLatLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);
}
