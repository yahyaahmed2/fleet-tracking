import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../../data/data_sources/tracker_remote_data_source.dart';
import '../cubit/fleet_map_cubit.dart';
import '../cubit/fleet_map_state.dart';
import '../widgets/fleet_panel.dart';
import '../widgets/follow_control.dart';
import '../widgets/geofence_dialogs.dart';
import '../widgets/geofence_drawing_toolbar.dart';
import '../widgets/geofence_map_overlays.dart';
import '../widgets/geofence_manager_sheet.dart';
import '../widgets/history_day_launcher.dart';
import '../widgets/history_playback_control.dart';
import '../widgets/map_header.dart';
import '../widgets/add_device_dialog.dart';
import '../utils/history_playback.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, required this.socketUrl, required this.apiClient});

  final String socketUrl;
  final Dio apiClient;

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
  int _handledGeofenceAlertRevision = 0;
  String? _lastPlaybackDeviceId;
  String? _fittedPlaybackDeviceId;
  GeofenceDrawingMode? _drawingMode;
  CircleGeofenceDraft? _circleDraft;
  String? _polygonDraftName;
  final List<LatLng> _polygonDraft = [];

  Future<void> _addVehicle() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => AddDeviceDialog(
        dataSource: TrackerRemoteDataSource(dio: widget.apiClient),
      ),
    );
    if (added == true && mounted) {
      await context.read<FleetMapCubit>().loadDevices();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vehicle added. Simulation started.')),
        );
      }
    }
  }
  void _onStateChanged(BuildContext context, FleetMapState state) {
    if (state.geofenceAlertRevision != _handledGeofenceAlertRevision) {
      _handledGeofenceAlertRevision = state.geofenceAlertRevision;
      final event = state.lastGeofenceAlert;
      if (event != null) {
        final entered = event.transition == GeofenceTransition.enter;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: entered
                  ? const Color(0xFF168A5B)
                  : const Color(0xFFB63D32),
              content: Text(
                '${event.deviceId} ${entered ? 'entered' : 'left'} ${event.geofenceName}',
              ),
            ),
          );
      }
    }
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
      unawaited(
        _moveCameraTo(
          HistoryPlayback.positionAt(
            points: state.historyPoints,
            progress: state.historyPlaybackProgress,
          ),
          zoom: 15,
        ),
      );
    } else if (playbackDeviceId != null &&
        state.historyPoints.isNotEmpty &&
        _fittedPlaybackDeviceId == playbackDeviceId) {
      unawaited(_followHistoryPlayback(state));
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
      final position = HistoryPlayback.positionAt(
        points: state.historyPoints,
        progress: state.historyPlaybackProgress,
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
      ...GeofenceMapOverlays.eventMarkers(state.geofenceEvents),
    };
  }

  Set<Polyline> _polylines(FleetMapState state) {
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
    if (_drawingMode == GeofenceDrawingMode.polygon &&
        _polygonDraft.length >= 2) {
      lines.add(
        Polyline(
          polylineId: const PolylineId('geofence-draft-line'),
          points: _polygonDraft,
          color: const Color(0xFFB9742D),
          width: 3,
        ),
      );
    }
    return lines;
  }

  Future<void> _openGeofenceManager() async {
    final cubit = context.read<FleetMapCubit>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => BlocProvider.value(
        value: cubit,
        child: GeofenceManagerSheet(
          onDrawCircle: () => unawaited(_startCircleDrawing()),
          onDrawPolygon: () => unawaited(_startPolygonDrawing()),
          onEdit: (geofence) => unawaited(_renameGeofence(geofence)),
          onAssignDevices: (geofence) =>
              unawaited(_assignGeofenceDevices(geofence)),
          onDelete: (geofence) => unawaited(_confirmDeleteGeofence(geofence)),
          onRefresh: () => unawaited(cubit.loadGeofences()),
        ),
      ),
    );
  }

  Future<void> _startCircleDrawing() async {
    Navigator.of(context).pop();
    final draft = await GeofenceDialogs.showCircleDetails(context);
    if (!mounted || draft == null) return;
    setState(() {
      _drawingMode = GeofenceDrawingMode.circle;
      _circleDraft = draft;
      _polygonDraftName = null;
      _polygonDraft.clear();
    });
  }

  Future<void> _startPolygonDrawing() async {
    Navigator.of(context).pop();
    final name = await GeofenceDialogs.showName(
      context,
      title: 'New polygon geofence',
    );
    if (!mounted || name == null) return;
    setState(() {
      _drawingMode = GeofenceDrawingMode.polygon;
      _circleDraft = null;
      _polygonDraftName = name;
      _polygonDraft.clear();
    });
  }

  void _onMapTap(LatLng location) {
    switch (_drawingMode) {
      case GeofenceDrawingMode.circle:
        final draft = _circleDraft;
        if (draft == null) return;
        setState(() {
          _drawingMode = null;
          _circleDraft = null;
        });
        unawaited(_saveCircleGeofence(location, draft));
        break;
      case GeofenceDrawingMode.polygon:
        setState(() => _polygonDraft.add(location));
        break;
      case null:
        break;
    }
  }

  Future<void> _saveCircleGeofence(
    LatLng center,
    CircleGeofenceDraft draft,
  ) async {
    final saved = await context.read<FleetMapCubit>().createGeofence(
      FleetGeofence(
        name: draft.name,
        shape: GeofenceShape.circle,
        center: GeoPoint(
          latitude: center.latitude,
          longitude: center.longitude,
        ),
        radiusMeters: draft.radiusMeters,
      ),
    );
    if (mounted) {
      _showGeofenceResult(saved, successMessage: 'Geofence created.');
    }
  }

  Future<void> _finishPolygonDrawing() async {
    if (_polygonDraft.length < 3) return;
    final points = List<LatLng>.of(_polygonDraft);
    final name = _polygonDraftName;
    setState(() {
      _drawingMode = null;
      _polygonDraftName = null;
      _polygonDraft.clear();
    });
    if (name == null) return;
    final saved = await context.read<FleetMapCubit>().createGeofence(
      FleetGeofence(
        name: name,
        shape: GeofenceShape.polygon,
        vertices: points
            .map(
              (point) => GeoPoint(
                latitude: point.latitude,
                longitude: point.longitude,
              ),
            )
            .toList(),
      ),
    );
    if (mounted) {
      _showGeofenceResult(saved, successMessage: 'Geofence created.');
    }
  }

  void _cancelDrawing() {
    setState(() {
      _drawingMode = null;
      _circleDraft = null;
      _polygonDraftName = null;
      _polygonDraft.clear();
    });
  }

  Future<void> _renameGeofence(FleetGeofence geofence) async {
    final name = await GeofenceDialogs.showName(
      context,
      title: 'Rename geofence',
      initialValue: geofence.name,
    );
    if (!mounted || name == null) return;
    final saved = await context.read<FleetMapCubit>().updateGeofence(
      geofence,
      name: name,
    );
    if (mounted) {
      _showGeofenceResult(saved, successMessage: 'Geofence renamed.');
    }
  }

  Future<void> _assignGeofenceDevices(FleetGeofence geofence) async {
    final cubit = context.read<FleetMapCubit>();
    final deviceIds = cubit.state.vehicles.keys.toList()..sort();
    final assignments = await GeofenceDialogs.assignDevices(
      context,
      geofenceName: geofence.name,
      initialDeviceIds: geofence.deviceIds.toSet(),
      availableDeviceIds: deviceIds,
    );
    if (!mounted || assignments == null) return;
    final saved = await cubit.assignGeofenceDevices(
      geofence,
      assignments.toList(),
    );
    if (mounted) {
      _showGeofenceResult(saved, successMessage: 'Device assignments updated.');
    }
  }

  Future<void> _confirmDeleteGeofence(FleetGeofence geofence) async {
    if (!await GeofenceDialogs.confirmDelete(context, geofence) || !mounted) {
      return;
    }
    final deleted = await context.read<FleetMapCubit>().deleteGeofence(
      geofence,
    );
    if (mounted) {
      _showGeofenceResult(deleted, successMessage: 'Geofence deleted.');
    }
  }

  void _showGeofenceResult(bool successful, {required String successMessage}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            successful
                ? successMessage
                : 'Unable to save geofence changes. Please retry.',
          ),
        ),
      );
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

  Future<void> _followHistoryPlayback(FleetMapState state) async {
    final mapController = _mapController;
    if (mapController == null || state.historyPoints.isEmpty) return;
    await mapController.moveCamera(
      CameraUpdate.newLatLng(
        HistoryPlayback.positionAt(
          points: state.historyPoints,
          progress: state.historyPlaybackProgress,
        ),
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
              circles: GeofenceMapOverlays.circles(state.geofences),
              polygons: {
                ...GeofenceMapOverlays.polygons(state.geofences),
                if (_drawingMode == GeofenceDrawingMode.polygon &&
                    _polygonDraft.length >= 3)
                  Polygon(
                    polygonId: const PolygonId('geofence-draft-fill'),
                    points: _polygonDraft,
                    fillColor: const Color(0xFFB9742D).withValues(alpha: 0.12),
                    strokeColor: const Color(0xFFB9742D),
                    strokeWidth: 3,
                  ),
              },
              polylines: _polylines(state),
              onTap: _onMapTap,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              onMapCreated: (controller) {
                _mapController = controller;
                if (isHistoryPlayback && state.historyPoints.isNotEmpty) {
                  unawaited(
                    _moveCameraTo(
                      HistoryPlayback.positionAt(
                        points: state.historyPoints,
                        progress: state.historyPlaybackProgress,
                      ),
                      zoom: 15,
                    ),
                  );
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
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 78, right: 16),
                    child: FloatingActionButton.small(
                      heroTag: 'manage-geofences',
                      tooltip: 'Manage geofences',
                      onPressed: () => unawaited(_openGeofenceManager()),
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
                    onAddVehicle: () => unawaited(_addVehicle()),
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
                playbackSpeed: state.historyPlaybackSpeed,
                hasPoints: state.historyPoints.isNotEmpty,
                startTime: state.historyPoints.firstOrNull?.recordedAt,
                currentTime: HistoryPlayback.timeAt(
                  points: state.historyPoints,
                  progress: state.historyPlaybackProgress,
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
                onPlaybackSpeedChanged: context
                    .read<FleetMapCubit>()
                    .setHistoryPlaybackSpeed,
                onSeekStart: context.read<FleetMapCubit>().pauseHistoryPlayback,
                onSeek: context.read<FleetMapCubit>().seekHistoryPlayback,
                onSeekEnd: (_) =>
                    context.read<FleetMapCubit>().resumeHistoryPlayback(),
              ),
            if (_drawingMode != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 78),
                    child: GeofenceDrawingToolbar(
                      mode: _drawingMode!,
                      polygonPointCount: _polygonDraft.length,
                      onUndo: _polygonDraft.isEmpty
                          ? null
                          : () => setState(() {
                              _polygonDraft.removeLast();
                            }),
                      onCancel: _cancelDrawing,
                      onFinish: _finishPolygonDrawing,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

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
