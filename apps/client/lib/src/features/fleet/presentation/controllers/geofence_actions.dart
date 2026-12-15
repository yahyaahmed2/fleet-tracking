import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/geofences/presentation/models/geofence_drawing_draft.dart';
import 'package:client/src/features/geofences/presentation/widgets/geofence_dialogs.dart';
import 'package:client/src/features/geofences/presentation/widgets/geofence_manager_sheet.dart';
import 'package:client/src/features/geofences/presentation/controllers/geofence_drawing_controller.dart';

class GeofenceActions {
  const GeofenceActions();

  Future<void> openManager(
    BuildContext context,
    GeofenceDrawingController drawingController,
  ) async {
    final cubit = context.read<FleetMapCubit>();
    final pageContext = context;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => BlocProvider.value(
        value: cubit,
        child: BlocSelector<FleetMapCubit, FleetMapState, FleetMapState>(
          selector: (state) => state,
          builder: (context, state) => GeofenceManagerSheet(
            geofences: state.geofences,
            recentAlerts: state.recentGeofenceAlerts,
            isLoading: state.isLoadingGeofences,
            isSaving: state.isSavingGeofence,
            error: state.geofenceError,
            onDrawCircle: () =>
                unawaited(startCircleDrawing(pageContext, drawingController)),
            onDrawPolygon: () =>
                unawaited(startPolygonDrawing(pageContext, drawingController)),
            onEdit: (geofence) => unawaited(rename(pageContext, geofence)),
            onAssignDevices: (geofence) =>
                unawaited(assignDevices(pageContext, geofence)),
            onDelete: (geofence) =>
                unawaited(confirmDelete(pageContext, geofence)),
            onRefresh: () => unawaited(cubit.loadGeofences()),
            onToggleActive: (geofence, {required active}) =>
                cubit.updateGeofence(geofence, active: active),
          ),
        ),
      ),
    );
  }

  Future<void> startCircleDrawing(
    BuildContext context,
    GeofenceDrawingController drawingController,
  ) async {
    Navigator.of(context).pop();
    final draft = await GeofenceDialogs.showCircleDetails(context);
    if (!context.mounted || draft == null) return;
    drawingController.startCircle(draft);
  }

  Future<void> startPolygonDrawing(
    BuildContext context,
    GeofenceDrawingController drawingController,
  ) async {
    Navigator.of(context).pop();
    final name = await GeofenceDialogs.showName(
      context,
      title: 'New polygon geofence',
    );
    if (!context.mounted || name == null) return;
    drawingController.startPolygon(name);
  }

  Future<void> createCircle(
    BuildContext context,
    LatLng center,
    CircleGeofenceDraft draft,
  ) async {
    final saved = await context.read<FleetMapCubit>().createCircleGeofence(
      name: draft.name,
      center: GeoPoint(latitude: center.latitude, longitude: center.longitude),
      radiusMeters: draft.radiusMeters,
    );
    if (context.mounted) {
      _showResult(context, saved, successMessage: 'Geofence created.');
    }
  }

  Future<void> createPolygon(
    BuildContext context,
    PolygonGeofenceDraft draft,
  ) async {
    final saved = await context.read<FleetMapCubit>().createPolygonGeofence(
      name: draft.name,
      vertices: draft.points
          .map(
            (point) =>
                GeoPoint(latitude: point.latitude, longitude: point.longitude),
          )
          .toList(),
    );
    if (context.mounted) {
      _showResult(context, saved, successMessage: 'Geofence created.');
    }
  }

  Future<void> rename(BuildContext context, FleetGeofence geofence) async {
    final name = await GeofenceDialogs.showName(
      context,
      title: 'Rename geofence',
      initialValue: geofence.name,
    );
    if (!context.mounted || name == null) return;
    final saved = await context.read<FleetMapCubit>().updateGeofence(
      geofence,
      name: name,
    );
    if (context.mounted) {
      _showResult(context, saved, successMessage: 'Geofence renamed.');
    }
  }

  Future<void> assignDevices(
    BuildContext context,
    FleetGeofence geofence,
  ) async {
    final cubit = context.read<FleetMapCubit>();
    final deviceIds = cubit.state.vehicles.keys.toList()..sort();
    final assignments = await GeofenceDialogs.assignDevices(
      context,
      geofenceName: geofence.name,
      initialDeviceIds: geofence.deviceIds.toSet(),
      availableDeviceIds: deviceIds,
    );
    if (!context.mounted || assignments == null) return;
    final saved = await cubit.assignGeofenceDevices(
      geofence,
      assignments.toList(),
    );
    if (context.mounted) {
      _showResult(
        context,
        saved,
        successMessage: 'Device assignments updated.',
      );
    }
  }

  Future<void> confirmDelete(
    BuildContext context,
    FleetGeofence geofence,
  ) async {
    if (!await GeofenceDialogs.confirmDelete(context, geofence) ||
        !context.mounted) {
      return;
    }
    final deleted = await context.read<FleetMapCubit>().deleteGeofence(
      geofence,
    );
    if (context.mounted) {
      _showResult(context, deleted, successMessage: 'Geofence deleted.');
    }
  }

  void _showResult(
    BuildContext context,
    Either<Failure, void> result, {
    required String successMessage,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.fold((failure) => failure.message, (_) => successMessage),
          ),
        ),
      );
  }
}
