import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';
import '../widgets/fleet_panel.dart';
import '../widgets/follow_control.dart';
import '../widgets/map_header.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, required this.socketUrl});

  final String socketUrl;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage> {
  static const LatLng _cairo = LatLng(30.0444, 31.2357);
  static const Duration _markerAnimationDuration = Duration(milliseconds: 800);

  final Map<String, LatLng> _markerPositions = {};
  final Map<String, LatLng> _observedPositions = {};
  final Map<String, _MarkerTransition> _markerTransitions = {};
  final TextEditingController _searchController = TextEditingController();
  GoogleMapController? _mapController;
  Timer? _markerAnimationTimer;
  int _handledTelemetryRevision = 0;

  void _onStateChanged(BuildContext context, FleetMapState state) {
    if (state.telemetryRevision != _handledTelemetryRevision) {
      _handledTelemetryRevision = state.telemetryRevision;
      final vehicle = state.vehicle(state.lastTelemetryDeviceId);
      if (vehicle != null) {
        final deviceId = vehicle.deviceId;
        final nextPosition = _toLatLng(vehicle.position);
        final currentPosition =
            _markerPositions[deviceId] ?? _observedPositions[deviceId];
        _observedPositions[deviceId] = nextPosition;
        if (currentPosition == null) {
          _markerPositions[deviceId] = nextPosition;
        } else {
          _markerTransitions[deviceId] = _MarkerTransition(
            from: currentPosition,
            to: nextPosition,
            startedAt: DateTime.now(),
          );
          _startMarkerAnimation();
        }
        if (state.followDeviceId == deviceId) {
          unawaited(_moveCameraTo(nextPosition));
        }
      }
    }
    for (final vehicle in state.filteredVehicles) {
      _observedPositions.putIfAbsent(
        vehicle.deviceId,
        () => _toLatLng(vehicle.position),
      );
    }
  }

  void _startMarkerAnimation() {
    _markerAnimationTimer ??= Timer.periodic(const Duration(milliseconds: 16), (
      _,
    ) {
      final now = DateTime.now();
      final completedTransitions = <String>[];
      for (final entry in _markerTransitions.entries) {
        final transition = entry.value;
        final progress =
            (now.difference(transition.startedAt).inMicroseconds /
                    _markerAnimationDuration.inMicroseconds)
                .clamp(0.0, 1.0);
        _markerPositions[entry.key] = LatLng(
          transition.from.latitude +
              (transition.to.latitude - transition.from.latitude) * progress,
          transition.from.longitude +
              (transition.to.longitude - transition.from.longitude) * progress,
        );
        if (progress == 1) completedTransitions.add(entry.key);
      }
      for (final deviceId in completedTransitions) {
        _markerTransitions.remove(deviceId);
      }
      if (!mounted) return;
      setState(() {});
      if (_markerTransitions.isEmpty) {
        _markerAnimationTimer?.cancel();
        _markerAnimationTimer = null;
      }
    });
  }

  Set<Marker> _markers(BuildContext context, FleetMapState state) => {
    ...state.filteredVehicles.map((vehicle) {
      return Marker(
        markerId: MarkerId(vehicle.deviceId),
        position:
            _markerPositions[vehicle.deviceId] ?? _toLatLng(vehicle.position),
        icon: BitmapDescriptor.defaultMarker,
        infoWindow: InfoWindow(
          title: vehicle.name ?? vehicle.deviceId,
          snippet: vehicle.speed == null
              ? vehicle.deviceId
              : '${vehicle.speed!.toStringAsFixed(0)} km/h | Heading: ${vehicle.heading!.toInt()}°',
        ),
        onTap: () =>
            unawaited(context.read<FleetMapCubit>().loadHistory(vehicle)),
      );
    }),
    ..._historyMarkers(state),
  };

  Set<Marker> _historyMarkers(FleetMapState state) {
    final points = state.historyPoints;
    if (points.isEmpty) return {};
    final first = points.first;
    final last = points.last;
    return {
      Marker(
        markerId: const MarkerId('history-start'),
        position: _historyToLatLng(first),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: const InfoWindow(title: 'Route start'),
      ),
      Marker(
        markerId: const MarkerId('history-end'),
        position: _historyToLatLng(last),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(title: 'Route end'),
      ),
    };
  }

  Set<Polyline> _polylines(FleetMapState state) {
    final points = state.historyPoints;
    if (points.length < 2) return {};
    return {
      Polyline(
        polylineId: const PolylineId('vehicle-history'),
        points: points.map(_historyToLatLng).toList(),
        color: const Color(0xFF167D72),
        width: 5,
      ),
    };
  }

  Future<void> _focusVehicle(
    BuildContext context,
    VehicleTelemetry vehicle,
  ) async {
    unawaited(context.read<FleetMapCubit>().focusVehicle(vehicle));
    await _moveCameraTo(_toLatLng(vehicle.position), zoom: 15);
  }

  Future<void> _moveCameraTo(LatLng position, {double? zoom}) async {
    final mapController = _mapController;
    if (mapController == null) return;
    final update = zoom == null
        ? CameraUpdate.newLatLng(position)
        : CameraUpdate.newLatLngZoom(position, zoom);
    await mapController.animateCamera(update);
  }

  @override
  void dispose() {
    _markerAnimationTimer?.cancel();
    _mapController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<FleetMapCubit, FleetMapState>(
        listener: _onStateChanged,
        builder: (context, state) {
          final vehicles = state.filteredVehicles;
          final followedVehicle = state.vehicle(state.followDeviceId);
          return Scaffold(
            body: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: const CameraPosition(
                    target: _cairo,
                    zoom: 12.5,
                  ),
                  markers: _markers(context, state),
                  polylines: _polylines(state),
                  mapToolbarEnabled: false,
                  myLocationButtonEnabled: false,
                  onMapCreated: (controller) {
                    _mapController = controller;
                    final vehicle = state.vehicle(state.followDeviceId);
                    if (vehicle != null) {
                      unawaited(
                        _moveCameraTo(_toLatLng(vehicle.position), zoom: 15),
                      );
                    }
                  },
                ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: MapHeader(
                      connectionStatus: state.connectionStatusLabel,
                      vehicleCount: vehicles.length,
                      socketUrl: widget.socketUrl,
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
                      searchController: _searchController,
                      selectedDeviceId: state.selectedDeviceId,
                      lastUpdate: state.lastUpdate,
                      isLoadingDevices: state.isLoadingDevices,
                      deviceLoadError: state.deviceLoadError,
                      onRetry: () =>
                          context.read<FleetMapCubit>().loadDevices(),
                      onVehicleTap: (vehicle) =>
                          _focusVehicle(context, vehicle),
                      onSearchChanged: context
                          .read<FleetMapCubit>()
                          .setSearchQuery,
                    ),
                  ),
                ),
                if (state.followDeviceId != null)
                  FollowControl(
                    vehicleName: followedVehicle?.name ?? state.followDeviceId!,
                    onStop: context.read<FleetMapCubit>().stopFollowing,
                  ),
              ],
            ),
          );
        },
      );

  static LatLng _toLatLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);

  static LatLng _historyToLatLng(FleetHistoryPoint point) =>
      LatLng(point.latitude, point.longitude);
}

class _MarkerTransition {
  const _MarkerTransition({
    required this.from,
    required this.to,
    required this.startedAt,
  });

  final LatLng from;
  final LatLng to;
  final DateTime startedAt;
}
