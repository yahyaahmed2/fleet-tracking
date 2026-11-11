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
import '../widgets/history_day_launcher.dart';
import '../widgets/history_playback_control.dart';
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
  String? _lastPlaybackDeviceId;
  String? _fittedPlaybackDeviceId;

  void _onStateChanged(BuildContext context, FleetMapState state) {
    final previousPlaybackDeviceId = _lastPlaybackDeviceId;
    final playbackDeviceId = state.historyPlaybackDeviceId;
    _lastPlaybackDeviceId = playbackDeviceId;
    if (playbackDeviceId != previousPlaybackDeviceId) {
      _fittedPlaybackDeviceId = null;
    }
    if (playbackDeviceId != null &&
        state.historyPoints.isNotEmpty &&
        _fittedPlaybackDeviceId != playbackDeviceId) {
      _fittedPlaybackDeviceId = playbackDeviceId;
      unawaited(_fitHistoryRoute(state.historyPoints));
    }
    if (previousPlaybackDeviceId != null && playbackDeviceId == null) {
      final vehicle = state.vehicle(
        state.followDeviceId ?? state.selectedDeviceId,
      );
      if (vehicle != null) {
        unawaited(_moveCameraTo(_toLatLng(vehicle.position), zoom: 15));
      }
    }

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
        if (state.historyPlaybackDeviceId == null &&
            state.followDeviceId == deviceId) {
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

  Set<Marker> _markers(BuildContext context, FleetMapState state) {
    final playbackDeviceId = state.historyPlaybackDeviceId;
    if (playbackDeviceId != null) {
      if (state.historyPoints.isEmpty) return {};
      final position = _playbackPosition(
        state.historyPoints,
        state.historyPlaybackProgress,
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
              _playbackTimeAt(
                state.historyPoints,
                state.historyPlaybackProgress,
              ),
            ),
          ),
        ),
      };
    }
    return {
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
          onTap: () => unawaited(_focusVehicle(context, vehicle)),
        );
      }),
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

  Future<void> _fitHistoryRoute(List<FleetHistoryPoint> points) async {
    final mapController = _mapController;
    if (mapController == null || points.isEmpty) return;
    var minLatitude = points.first.latitude;
    var maxLatitude = minLatitude;
    var minLongitude = points.first.longitude;
    var maxLongitude = minLongitude;
    for (final point in points.skip(1)) {
      minLatitude = minLatitude < point.latitude ? minLatitude : point.latitude;
      maxLatitude = maxLatitude > point.latitude ? maxLatitude : point.latitude;
      minLongitude = minLongitude < point.longitude
          ? minLongitude
          : point.longitude;
      maxLongitude = maxLongitude > point.longitude
          ? maxLongitude
          : point.longitude;
    }
    if (minLatitude == maxLatitude && minLongitude == maxLongitude) {
      await _moveCameraTo(LatLng(minLatitude, minLongitude), zoom: 15);
      return;
    }
    await mapController.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLatitude, minLongitude),
          northeast: LatLng(maxLatitude, maxLongitude),
        ),
        72,
      ),
    );
  }

  @override
  void dispose() {
    _markerAnimationTimer?.cancel();
    _mapController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<FleetMapCubit, FleetMapState>(
    listener: _onStateChanged,
    builder: (context, state) {
      final vehicles = state.filteredVehicles;
      final followedVehicle = state.vehicle(state.followDeviceId);
      final selectedVehicle = state.vehicle(state.selectedDeviceId);
      final playbackDeviceId = state.historyPlaybackDeviceId;
      final isHistoryPlayback = playbackDeviceId != null;
      final playbackVehicle = state.vehicle(playbackDeviceId);
      return Scaffold(
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: _cairo,
                zoom: 12.5,
              ),
              markers: _markers(context, state),
              polylines: isHistoryPlayback ? _polylines(state) : {},
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              onMapCreated: (controller) {
                _mapController = controller;
                if (isHistoryPlayback && state.historyPoints.isNotEmpty) {
                  unawaited(_fitHistoryRoute(state.historyPoints));
                } else if (!isHistoryPlayback) {
                  final vehicle = state.vehicle(
                    state.followDeviceId ?? state.selectedDeviceId,
                  );
                  if (vehicle == null) return;
                  unawaited(
                    _moveCameraTo(_toLatLng(vehicle.position), zoom: 15),
                  );
                }
              },
            ),
            if (!isHistoryPlayback) ...[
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
                    onRetry: () => context.read<FleetMapCubit>().loadDevices(),
                    onVehicleTap: (vehicle) => _focusVehicle(context, vehicle),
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
                        onDaySelected: context
                            .read<FleetMapCubit>()
                            .selectHistoryDay,
                        onPlay: () {
                          final selectedDay = state.selectedHistoryDay;
                          if (selectedDay == null) return;
                          unawaited(
                            context.read<FleetMapCubit>().loadHistory(
                              selectedVehicle,
                              day: selectedDay,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ] else
              HistoryPlaybackControl(
                vehicleName: playbackVehicle?.name ?? playbackDeviceId,
                playbackDay: state.selectedHistoryDay,
                progress: state.historyPlaybackProgress,
                isLoading: state.isLoadingHistory,
                isPlaying: state.isHistoryPlaying,
                hasPoints: state.historyPoints.isNotEmpty,
                startTime: state.historyPoints.firstOrNull?.recordedAt,
                currentTime: _playbackTimeAt(
                  state.historyPoints,
                  state.historyPlaybackProgress,
                ),
                endTime: state.historyPoints.lastOrNull?.recordedAt,
                onExit: context.read<FleetMapCubit>().exitHistoryPlayback,
                onTogglePlayback: () {
                  final cubit = context.read<FleetMapCubit>();
                  if (state.isHistoryPlaying) {
                    cubit.pauseHistoryPlayback();
                  } else {
                    cubit.resumeHistoryPlayback();
                  }
                },
                onSeekStart: context.read<FleetMapCubit>().pauseHistoryPlayback,
                onSeek: context.read<FleetMapCubit>().seekHistoryPlayback,
                onSeekEnd: (_) =>
                    context.read<FleetMapCubit>().resumeHistoryPlayback(),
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

  static LatLng _playbackPosition(
    List<FleetHistoryPoint> points,
    double progress,
  ) {
    if (points.length == 1) return _historyToLatLng(points.first);
    final pointOffset = _playbackPointOffset(points, progress);
    final index = pointOffset.floor().clamp(0, points.length - 2);
    final segmentProgress = pointOffset - index;
    final from = points[index];
    final to = points[index + 1];
    return LatLng(
      from.latitude + (to.latitude - from.latitude) * segmentProgress,
      from.longitude + (to.longitude - from.longitude) * segmentProgress,
    );
  }

  static DateTime? _playbackTimeAt(
    List<FleetHistoryPoint> points,
    double progress,
  ) {
    if (points.isEmpty) return null;
    final start = points.first.recordedAt;
    final end = points.last.recordedAt;
    if (start != null && end != null && end.isAfter(start)) {
      return start.add(
        Duration(
          microseconds: (end.difference(start).inMicroseconds * progress)
              .round(),
        ),
      );
    }
    final index = (_playbackPointOffset(
      points,
      progress,
    ).round()).clamp(0, points.length - 1);
    return points[index].recordedAt;
  }

  static double _playbackPointOffset(
    List<FleetHistoryPoint> points,
    double progress,
  ) {
    final start = points.first.recordedAt;
    final end = points.last.recordedAt;
    if (start != null && end != null && end.isAfter(start)) {
      final target = start.add(
        Duration(
          microseconds: (end.difference(start).inMicroseconds * progress)
              .round(),
        ),
      );
      for (var index = 1; index < points.length; index++) {
        final nextTime = points[index].recordedAt;
        final previousTime = points[index - 1].recordedAt;
        if (nextTime == null ||
            previousTime == null ||
            target.isAfter(nextTime)) {
          continue;
        }
        final segmentDuration = nextTime.difference(previousTime);
        final segmentProgress = segmentDuration.inMicroseconds == 0
            ? 1.0
            : target.difference(previousTime).inMicroseconds /
                  segmentDuration.inMicroseconds;
        return index - 1 + segmentProgress.clamp(0.0, 1.0);
      }
      return (points.length - 1).toDouble();
    }
    return (points.length - 1) * progress;
  }

  static String _formatTime(DateTime? time) {
    if (time == null) return '';
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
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
