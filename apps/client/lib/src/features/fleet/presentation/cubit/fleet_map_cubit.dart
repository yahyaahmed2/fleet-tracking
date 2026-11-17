import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/fleet_device.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/entities/geofence_event.dart';
import '../../domain/entities/telemetry_update.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../../domain/entities/vehicle_telemetry.dart';
import '../../domain/use_cases/add_simulated_device.dart';
import '../../domain/use_cases/fetch_fleet_devices.dart';
import '../../domain/use_cases/fetch_fleet_history.dart';
import '../../domain/use_cases/fetch_fleet_history_days.dart';
import '../../domain/use_cases/manage_fleet_geofences.dart';
import '../../domain/use_cases/observe_tracker.dart';
import 'fleet_map_state.dart';

class FleetMapCubit extends Cubit<FleetMapState> {
  static const Duration _playbackDuration = Duration(seconds: 1000);
  static const Duration _playbackTick = Duration(milliseconds: 100);

  FleetMapCubit(
    this._fetchDevices,
    this._fetchHistory,
    this._fetchHistoryDays,
    this._observeTracker,
    this._manageGeofences,
    this._addSimulatedDevice,
  ) : super(FleetMapState());

  final FetchFleetDevices _fetchDevices;
  final FetchFleetHistory _fetchHistory;
  final FetchFleetHistoryDays _fetchHistoryDays;
  final ObserveTracker _observeTracker;
  final ManageFleetGeofences _manageGeofences;
  final AddSimulatedDevice _addSimulatedDevice;
  StreamSubscription<TelemetryUpdate>? _telemetrySubscription;
  StreamSubscription<GeofenceEvent>? _geofenceAlertSubscription;
  StreamSubscription<TrackerConnectionStatus>? _statusSubscription;
  Timer? _playbackTimer;
  int _historyRequestId = 0;
  int _historyDaysRequestId = 0;
  bool _initialized = false;

  Future<void> addSimulatedDevice({
    required String deviceId,
    required String name,
    required String imei,
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => _addSimulatedDevice(
    deviceId: deviceId,
    name: name,
    imei: imei,
    startLat: startLat,
    startLng: startLng,
    endLat: endLat,
    endLng: endLng,
  );

  void initialize() {
    if (_initialized || isClosed) return;
    _initialized = true;
    _statusSubscription = _observeTracker.connectionStatuses.listen((status) {
      if (!isClosed) emit(state.copyWith(connectionStatus: status));
    });
    _telemetrySubscription = _observeTracker.telemetryUpdates.listen(
      _onTelemetry,
    );
    _geofenceAlertSubscription = _observeTracker.geofenceAlerts.listen(
      _onGeofenceAlert,
    );
    _observeTracker.connect();
    unawaited(loadDevices(initial: true));
    unawaited(loadGeofences());
  }

  Future<void> loadDevices({bool initial = false}) async {
    if (isClosed) return;
    if (!initial) {
      emit(state.copyWith(isLoadingDevices: true, clearDeviceLoadError: true));
    }
    try {
      final devices = await _fetchDevices();
      if (isClosed) return;
      final vehicles = Map<String, VehicleTelemetry>.of(state.vehicles);
      for (final device in devices) {
        vehicles.putIfAbsent(device.id, () => _fromDevice(device));
      }
      emit(
        state.copyWith(
          vehicles: vehicles,
          isLoadingDevices: false,
          clearDeviceLoadError: true,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoadingDevices: false,
          deviceLoadError:
              'Unable to load devices. Check the tracker service and retry.',
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    if (isClosed) return;
    emit(state.copyWith(searchQuery: query));
  }

  Future<void> loadGeofences() async {
    if (isClosed) return;
    emit(state.copyWith(isLoadingGeofences: true, clearGeofenceError: true));
    try {
      final geofences = await _manageGeofences.fetch();
      if (isClosed) return;
      emit(
        state.copyWith(
          geofences: geofences,
          isLoadingGeofences: false,
          clearGeofenceError: true,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoadingGeofences: false,
          geofenceError:
              'Unable to load geofences. Check the tracker service and retry.',
        ),
      );
    }
  }

  Future<bool> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => createGeofence(
    FleetGeofence(
      name: name,
      shape: GeofenceShape.circle,
      center: center,
      radiusMeters: radiusMeters,
    ),
  );

  Future<bool> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => createGeofence(
    FleetGeofence(name: name, shape: GeofenceShape.polygon, vertices: vertices),
  );

  Future<bool> createGeofence(FleetGeofence geofence) =>
      _runGeofenceMutation(() async {
        final created = await _manageGeofences.create(geofence);
        emit(state.copyWith(geofences: [created, ...state.geofences]));
      });

  Future<bool> updateGeofence(
    FleetGeofence geofence, {
    String? name,
    bool? active,
  }) => _runGeofenceMutation(() async {
    final id = geofence.id;
    if (id == null) throw StateError('Cannot update an unsaved geofence.');
    final updated = await _manageGeofences.update(
      id,
      name: name,
      active: active,
    );
    emit(state.copyWith(geofences: _replaceGeofence(updated)));
  });

  Future<bool> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _runGeofenceMutation(() async {
    final id = geofence.id;
    if (id == null) throw StateError('Cannot assign an unsaved geofence.');
    final updated = await _manageGeofences.assignDevices(id, deviceIds);
    emit(state.copyWith(geofences: _replaceGeofence(updated)));
  });

  Future<bool> deleteGeofence(FleetGeofence geofence) =>
      _runGeofenceMutation(() async {
        final id = geofence.id;
        if (id == null) throw StateError('Cannot delete an unsaved geofence.');
        await _manageGeofences.delete(id);
        emit(
          state.copyWith(
            geofences: state.geofences.where((item) => item.id != id).toList(),
          ),
        );
      });

  List<FleetGeofence> _replaceGeofence(FleetGeofence replacement) => [
    for (final geofence in state.geofences)
      if (geofence.id == replacement.id) replacement else geofence,
  ];

  Future<bool> _runGeofenceMutation(Future<void> Function() action) async {
    if (isClosed) return false;
    emit(state.copyWith(isSavingGeofence: true, clearGeofenceError: true));
    try {
      await action();
      if (isClosed) return false;
      emit(state.copyWith(isSavingGeofence: false, clearGeofenceError: true));
      return true;
    } catch (_) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          isSavingGeofence: false,
          geofenceError: 'Unable to save geofence changes. Please retry.',
        ),
      );
      return false;
    }
  }

  Future<void> focusVehicle(VehicleTelemetry vehicle) async {
    if (isClosed) return;
    _historyRequestId++;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    emit(
      state.copyWith(
        selectedDeviceId: vehicle.deviceId,
        followDeviceId: vehicle.deviceId,
        historyPoints: const [],
        geofenceEvents: const [],
        historyDays: const [],
        clearHistoryPlayback: true,
        isLoadingHistory: false,
        isLoadingHistoryDays: true,
        clearSelectedHistoryDay: true,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
    await loadHistoryDays(vehicle.deviceId);
  }

  Future<void> loadHistoryDays(String deviceId) async {
    if (isClosed) return;
    final requestId = ++_historyDaysRequestId;
    try {
      final days = await _fetchHistoryDays(deviceId);
      if (isClosed ||
          requestId != _historyDaysRequestId ||
          state.selectedDeviceId != deviceId) {
        return;
      }
      emit(
        state.copyWith(
          historyDays: days,
          selectedHistoryDay: days.isNotEmpty ? days.first : null,
          clearSelectedHistoryDay: days.isEmpty,
          isLoadingHistoryDays: false,
        ),
      );
    } catch (_) {
      if (isClosed ||
          requestId != _historyDaysRequestId ||
          state.selectedDeviceId != deviceId) {
        return;
      }
      emit(
        state.copyWith(
          historyDays: const [],
          clearSelectedHistoryDay: true,
          isLoadingHistoryDays: false,
        ),
      );
    }
  }

  void selectHistoryDay(DateTime day) {
    if (isClosed) return;
    final availableDay = state.historyDays
        .where((available) => available.isAtSameMomentAs(day))
        .firstOrNull;
    if (availableDay == null) return;
    emit(state.copyWith(selectedHistoryDay: availableDay));
  }

  Future<void> loadHistory(
    VehicleTelemetry vehicle, {
    required DateTime day,
  }) async {
    if (isClosed) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    final deviceId = vehicle.deviceId;
    final from = DateTime.utc(day.year, day.month, day.day);
    final to = from
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));
    final requestId = ++_historyRequestId;
    emit(
      state.copyWith(
        selectedDeviceId: deviceId,
        selectedHistoryDay: from,
        historyPlaybackDeviceId: deviceId,
        historyPoints: const [],
        geofenceEvents: const [],
        isLoadingHistory: true,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
    try {
      final points = await _fetchHistory(deviceId, from: from, to: to);
      if (isClosed ||
          requestId != _historyRequestId ||
          state.historyPlaybackDeviceId != deviceId) {
        return;
      }
      List<GeofenceEvent> geofenceEvents = [];
      String? eventLoadError;
      try {
        geofenceEvents = await _manageGeofences.fetchEvents(
          deviceId: deviceId,
          from: from,
          to: to,
        );
      } catch (_) {
        eventLoadError = 'Unable to load geofence events for this playback.';
      }
      if (isClosed ||
          requestId != _historyRequestId ||
          state.historyPlaybackDeviceId != deviceId) {
        return;
      }
      emit(
        state.copyWith(
          historyPoints: points,
          geofenceEvents: geofenceEvents,
          isLoadingHistory: false,
          isHistoryPlaying: points.isNotEmpty,
          geofenceError: eventLoadError,
          clearGeofenceError: eventLoadError == null,
        ),
      );
      if (points.isNotEmpty) _startHistoryPlayback();
    } catch (_) {
      if (isClosed ||
          requestId != _historyRequestId ||
          state.historyPlaybackDeviceId != deviceId) {
        return;
      }
      emit(
        state.copyWith(
          historyPoints: const [],
          geofenceEvents: const [],
          isLoadingHistory: false,
          isHistoryPlaying: false,
        ),
      );
    }
  }

  void pauseHistoryPlayback() {
    if (isClosed || !state.isHistoryPlaying) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    emit(state.copyWith(isHistoryPlaying: false));
  }

  void resumeHistoryPlayback() {
    if (isClosed ||
        state.historyPlaybackDeviceId == null ||
        state.historyPoints.isEmpty ||
        state.isHistoryPlaying) {
      return;
    }
    emit(state.copyWith(isHistoryPlaying: true));
    _startHistoryPlayback();
  }

  void seekHistoryPlayback(double progress) {
    if (isClosed || state.historyPlaybackDeviceId == null) return;
    final nextProgress = progress.clamp(0.0, 1.0);
    if (nextProgress >= 1) {
      exitHistoryPlayback();
      return;
    }
    emit(state.copyWith(historyPlaybackProgress: nextProgress));
  }

  void setHistoryPlaybackSpeed(double speed) {
    if (isClosed || !const [0.5, 1, 2, 4, 8].contains(speed)) return;
    emit(state.copyWith(historyPlaybackSpeed: speed));
  }

  void exitHistoryPlayback() {
    if (isClosed) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _historyRequestId++;
    emit(
      state.copyWith(
        historyPoints: const [],
        clearHistoryPlayback: true,
        isLoadingHistory: false,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
  }

  void _startHistoryPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(_playbackTick, (_) {
      if (isClosed || !state.isHistoryPlaying) {
        _playbackTimer?.cancel();
        _playbackTimer = null;
        return;
      }
      final nextProgress =
          state.historyPlaybackProgress +
          _playbackTick.inMicroseconds /
              _playbackDuration.inMicroseconds *
              state.historyPlaybackSpeed;
      if (nextProgress >= 1) {
        exitHistoryPlayback();
        return;
      }
      emit(state.copyWith(historyPlaybackProgress: nextProgress));
    });
  }

  void stopFollowing() {
    if (isClosed) return;
    emit(state.copyWith(clearFollowDeviceId: true));
  }

  void _onTelemetry(TelemetryUpdate update) {
    if (isClosed) return;
    final vehicles = Map<String, VehicleTelemetry>.of(state.vehicles);
    vehicles[update.deviceId] = VehicleTelemetry(
      deviceId: update.deviceId,
      name: vehicles[update.deviceId]?.name,
      position: update.position,
      speed: update.speed,
      heading: update.heading,
      ignition: update.ignition,
      battery: update.battery,
      lastSeenAt: update.recordedAt,
    );
    emit(
      state.copyWith(
        vehicles: vehicles,
        lastUpdate: DateTime.now(),
        lastTelemetryDeviceId: update.deviceId,
      ),
    );
  }

  void _onGeofenceAlert(GeofenceEvent event) {
    if (isClosed) return;
    final recentAlerts = [
      event,
      ...state.recentGeofenceAlerts,
    ].take(20).toList();
    emit(
      state.copyWith(
        recentGeofenceAlerts: recentAlerts,
        lastGeofenceAlert: event,
      ),
    );
  }

  VehicleTelemetry _fromDevice(FleetDevice device) => VehicleTelemetry(
    deviceId: device.id,
    name: device.name,
    position: device.position,
    lastSeenAt: device.lastSeenAt,
  );

  @override
  Future<void> close() async {
    _playbackTimer?.cancel();
    await _telemetrySubscription?.cancel();
    await _geofenceAlertSubscription?.cancel();
    await _statusSubscription?.cancel();
    await _observeTracker.dispose();
    await super.close();
  }
}
