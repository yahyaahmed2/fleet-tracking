import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/vehicle_telemetry.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';
import '../models/geofence_drawing_draft.dart';
import 'fleet_panel.dart';
import 'follow_control.dart';
import 'geofence_drawing_toolbar.dart';
import 'history_day_launcher.dart';
import 'map_header.dart';

class LiveOverlays extends StatelessWidget {
  const LiveOverlays({
    super.key,
    required this.state,
    required this.socketUrl,
    required this.searchController,
    required this.onManageGeofences,
    required this.onVehicleTap,
    required this.onAddVehicle,
    required this.drawingMode,
    required this.polygonPointCount,
    required this.onUndoDrawing,
    required this.onCancelDrawing,
    required this.onFinishPolygon,
  });

  final FleetMapState state;
  final String socketUrl;
  final TextEditingController searchController;
  final VoidCallback onManageGeofences;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final VoidCallback onAddVehicle;
  final GeofenceDrawingMode? drawingMode;
  final int polygonPointCount;
  final VoidCallback onUndoDrawing;
  final VoidCallback onCancelDrawing;
  final VoidCallback onFinishPolygon;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FleetMapCubit>();
    final vehicles = state.filteredVehicles;
    final followedVehicle = state.vehicle(state.followDeviceId);
    final selectedVehicle = state.vehicle(state.selectedDeviceId);

    return Stack(
      children: [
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
              vehicleCount: vehicles.length,
              socketUrl: socketUrl,
              isLoadingDevices: state.isLoadingDevices,
              deviceLoadError: state.deviceLoadError,
            ),
          ),
        ),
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
              onRetry: () => cubit.loadDevices(),
              onVehicleTap: onVehicleTap,
              onSearchChanged: cubit.setSearchQuery,
              onAddVehicle: onAddVehicle,
            ),
          ),
        ),
        if (state.followDeviceId != null)
          FollowControl(
            vehicleName: followedVehicle?.name ?? state.followDeviceId!,
            onStop: cubit.stopFollowing,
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
                  isLoadingPlayback: state.isLoadingHistory,
                  onDaySelected: cubit.selectHistoryDay,
                  onPlay: () {
                    final selectedDay = state.selectedHistoryDay;
                    if (selectedDay == null) return;
                    unawaited(
                      cubit.loadHistory(selectedVehicle, day: selectedDay),
                    );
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
