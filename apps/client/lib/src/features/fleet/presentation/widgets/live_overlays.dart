import 'dart:async';

import 'package:flutter/material.dart';

import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/geofences/presentation/models/geofence_drawing_draft.dart';

import 'package:client/src/features/devices/presentation/widgets/fleet_panel.dart';
import 'package:client/src/features/tracking/presentation/widgets/follow_control.dart';
import 'package:client/src/features/geofences/presentation/widgets/geofence_drawing_toolbar.dart';
import 'package:client/src/features/history/presentation/widgets/history_day_launcher.dart';

import 'map_header.dart';

class LiveOverlays extends StatelessWidget {
  const LiveOverlays({
    super.key,
    required this.state,
    required this.socketUrl,
    this.showGeofenceButton = true,
    this.showFleetPanel = true,
    this.onSignOut,
    required this.searchController,
    required this.onManageGeofences,
    required this.onVehicleTap,
    required this.onAddVehicle,
    required this.onRetry,
    required this.onSearchChanged,
    required this.onStopFollowing,
    required this.onHistoryDaySelected,
    required this.onPlayHistory,
    required this.drawingMode,
    required this.polygonPointCount,
    required this.onUndoDrawing,
    required this.onCancelDrawing,
    required this.onFinishPolygon,
  });

  final FleetMapState state;
  final String socketUrl;
  final bool showGeofenceButton;
  final bool showFleetPanel;
  final VoidCallback? onSignOut;
  final TextEditingController searchController;
  final VoidCallback onManageGeofences;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final VoidCallback onAddVehicle;
  final VoidCallback onRetry;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onStopFollowing;
  final ValueChanged<DateTime> onHistoryDaySelected;
  final Future<void> Function(VehicleTelemetry selectedVehicle) onPlayHistory;
  final GeofenceDrawingMode? drawingMode;
  final int polygonPointCount;
  final VoidCallback onUndoDrawing;
  final VoidCallback onCancelDrawing;
  final VoidCallback onFinishPolygon;

  @override
  Widget build(BuildContext context) {
    final vehicles = state.filteredVehicles;
    final followedVehicle = state.vehicle(state.followDeviceId);
    final selectedVehicle = state.vehicle(state.selectedDeviceId);

    return Stack(
      children: [
        if (showGeofenceButton)
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 78, right: 16),
                child: FloatingActionButton.small(
                  heroTag: 'manage-geofences',
                  tooltip: 'Manage geofences',
                  onPressed: onManageGeofences,
                  child: const Icon(Icons.fence),
                ),
              ),
            ),
          ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: MapHeader(
              connectionStatus: state.connectionStatusLabel,
              socketError: state.socketError,
              vehicleCount: vehicles.length,
              socketUrl: socketUrl,
              onSignOut: onSignOut,
              isLoadingDevices: state.isLoadingDevices,
              deviceLoadError: state.deviceLoadError,
            ),
          ),
        ),
        if (showFleetPanel)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FleetPanel(
                vehicles: vehicles,
                searchQuery: state.searchQuery,
                searchController: searchController,
                selectedDeviceId: state.selectedDeviceId,
                lastUpdate: state.lastUpdate,
                isLoadingDevices: state.isLoadingDevices,
                deviceLoadError: state.deviceLoadError,
                onRetry: onRetry,
                onVehicleTap: onVehicleTap,
                onSearchChanged: onSearchChanged,
                onAddVehicle: onAddVehicle,
              ),
            ),
          ),
        if (state.followDeviceId != null)
          FollowControl(
            vehicleName: followedVehicle?.name ?? state.followDeviceId!,
            onStop: onStopFollowing,
          ),
        if (selectedVehicle != null)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: EdgeInsets.only(
                  right: 16,
                  bottom: state.followDeviceId == null ? 252 : 312,
                ),
                child: HistoryDayLauncher(
                  days: state.historyDays,
                  selectedDay: state.selectedHistoryDay,
                  isLoadingDays: state.isLoadingHistoryDays,
                  error: state.historyDaysError,
                  isLoadingPlayback: state.isLoadingHistory,
                  onDaySelected: onHistoryDaySelected,
                  onPlay: () {
                    final selectedDay = state.selectedHistoryDay;
                    if (selectedDay == null) return;
                    unawaited(onPlayHistory(selectedVehicle));
                  },
                ),
              ),
            ),
          ),
        if (drawingMode != null)
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 78),
                child: GeofenceDrawingToolbar(
                  mode: drawingMode!,
                  polygonPointCount: polygonPointCount,
                  onUndo: polygonPointCount == 0 ? null : onUndoDrawing,
                  onCancel: onCancelDrawing,
                  onFinish: onFinishPolygon,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
