import 'dart:async';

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
import '../cubit/fleet_map_state.dart';

class FleetMapCoordinator {
  static const Duration _playbackDuration = Duration(seconds: 1000);
  static const Duration _playbackTick = Duration(milliseconds: 100);

  FleetMapCoordinator(
    this._readState,
    this._emitState,
    this._isClosed,
    this._fetchDevices,
    this._fetchHistory,
    this._fetchHistoryDays,
    this._observeTracker,
    this._manageGeofences,
    this._addSimulatedDevice,
  );

  final FleetMapState Function() _readState;
  final void Function(FleetMapState) _emitState;
  final bool Function() _isClosed;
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
    if (_initialized || _isClosed()) return;
    _initialized = true;
    _statusSubscription = _observeTracker.connectionStatuses.listen((status) {
      if (!_isClosed()) {
        _emitState(_readState().copyWith(connectionStatus: status));
      }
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
    if (_isClosed()) return;
    if (!initial) {
      _emitState(
        _readState().copyWith(
          isLoadingDevices: true,
          clearDeviceLoadError: true,
        ),
      );
    }
    try {
      final devices = await _fetchDevices();
      if (_isClosed()) return;
      final vehicles = Map<String, VehicleTelemetry>.of(_readState().vehicles);
      for (final device in devices) {
        vehicles.putIfAbsent(device.id, () => _fromDevice(device));
      }
      _emitState(
        _readState().copyWith(
          vehicles: vehicles,
          isLoadingDevices: false,
          clearDeviceLoadError: true,
        ),
      );
    } catch (_) {
      if (_isClosed()) return;
      _emitState(
        _readState().copyWith(
          isLoadingDevices: false,
          deviceLoadError:
              'Unable to load devices. Check the tracker service and retry.',
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(searchQuery: query));
  }

  Future<void> loadGeofences() async {
    if (_isClosed()) return;
    _emitState(
      _readState().copyWith(isLoadingGeofences: true, clearGeofenceError: true),
    );
    try {
      final geofences = await _manageGeofences.fetch();
      if (_isClosed()) return;
      _emitState(
        _readState().copyWith(
          geofences: geofences,
          isLoadingGeofences: false,
          clearGeofenceError: true,
        ),
      );
    } catch (_) {
      if (_isClosed()) return;
      _emitState(
        _readState().copyWith(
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

  Future<bool> createGeofence(FleetGeofence geofence) => _runGeofenceMutation(
    () async {
      final created = await _manageGeofences.create(geofence);
      _emitState(
        _readState().copyWith(geofences: [created, ..._readState().geofences]),
      );
    },
  );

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
    _emitState(_readState().copyWith(geofences: _replaceGeofence(updated)));
  });

  Future<bool> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _runGeofenceMutation(() async {
    final id = geofence.id;
    if (id == null) throw StateError('Cannot assign an unsaved geofence.');
    final updated = await _manageGeofences.assignDevices(id, deviceIds);
    _emitState(_readState().copyWith(geofences: _replaceGeofence(updated)));
  });

  Future<bool> deleteGeofence(FleetGeofence geofence) =>
      _runGeofenceMutation(() async {
        final id = geofence.id;
        if (id == null) throw StateError('Cannot delete an unsaved geofence.');
        await _manageGeofences.delete(id);
        _emitState(
          _readState().copyWith(
            geofences: _readState().geofences
                .where((item) => item.id != id)
                .toList(),
          ),
        );
      });

  List<FleetGeofence> _replaceGeofence(FleetGeofence replacement) => [
    for (final geofence in _readState().geofences)
      if (geofence.id == replacement.id) replacement else geofence,
  ];

  Future<bool> _runGeofenceMutation(Future<void> Function() action) async {
    if (_isClosed()) return false;
    _emitState(
      _readState().copyWith(isSavingGeofence: true, clearGeofenceError: true),
    );
    try {
      await action();
      if (_isClosed()) return false;
      _emitState(
        _readState().copyWith(
          isSavingGeofence: false,
          clearGeofenceError: true,
        ),
      );
      return true;
    } catch (_) {
      if (_isClosed()) return false;
      _emitState(
        _readState().copyWith(
          isSavingGeofence: false,
          geofenceError: 'Unable to save geofence changes. Please retry.',
        ),
      );
      return false;
    }
  }

  Future<void> focusVehicle(VehicleTelemetry vehicle) async {
    if (_isClosed()) return;
    _historyRequestId++;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _emitState(
      _readState().copyWith(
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
    if (_isClosed()) return;
    final requestId = ++_historyDaysRequestId;
    try {
      final days = await _fetchHistoryDays(deviceId);
      if (_isClosed() ||
          requestId != _historyDaysRequestId ||
          _readState().selectedDeviceId != deviceId) {
        return;
      }
      _emitState(
        _readState().copyWith(
          historyDays: days,
          selectedHistoryDay: days.isNotEmpty ? days.first : null,
          clearSelectedHistoryDay: days.isEmpty,
          isLoadingHistoryDays: false,
        ),
      );
    } catch (_) {
      if (_isClosed() ||
          requestId != _historyDaysRequestId ||
          _readState().selectedDeviceId != deviceId) {
        return;
      }
      _emitState(
        _readState().copyWith(
          historyDays: const [],
          clearSelectedHistoryDay: true,
          isLoadingHistoryDays: false,
        ),
      );
    }
  }

  void selectHistoryDay(DateTime day) {
    if (_isClosed()) return;
    final availableDay = _readState().historyDays
        .where((available) => available.isAtSameMomentAs(day))
        .firstOrNull;
    if (availableDay == null) return;
    _emitState(_readState().copyWith(selectedHistoryDay: availableDay));
  }

  Future<void> loadHistory(
    VehicleTelemetry vehicle, {
    required DateTime day,
  }) async {
    if (_isClosed()) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    final deviceId = vehicle.deviceId;
    final from = DateTime.utc(day.year, day.month, day.day);
    final to = from
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));
    final requestId = ++_historyRequestId;
    _emitState(
      _readState().copyWith(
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
      if (_isClosed() ||
          requestId != _historyRequestId ||
          _readState().historyPlaybackDeviceId != deviceId) {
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
      if (_isClosed() ||
          requestId != _historyRequestId ||
          _readState().historyPlaybackDeviceId != deviceId) {
        return;
      }
      _emitState(
        _readState().copyWith(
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
      if (_isClosed() ||
          requestId != _historyRequestId ||
          _readState().historyPlaybackDeviceId != deviceId) {
        return;
      }
      _emitState(
        _readState().copyWith(
          historyPoints: const [],
          geofenceEvents: const [],
          isLoadingHistory: false,
          isHistoryPlaying: false,
        ),
      );
    }
  }

  void pauseHistoryPlayback() {
    if (_isClosed() || !_readState().isHistoryPlaying) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _emitState(_readState().copyWith(isHistoryPlaying: false));
  }

  void resumeHistoryPlayback() {
    final state = _readState();
    if (_isClosed() ||
        state.historyPlaybackDeviceId == null ||
        state.historyPoints.isEmpty ||
        state.isHistoryPlaying) {
      return;
    }
    _emitState(state.copyWith(isHistoryPlaying: true));
    _startHistoryPlayback();
  }

  void seekHistoryPlayback(double progress) {
    if (_isClosed() || _readState().historyPlaybackDeviceId == null) return;
    final nextProgress = progress.clamp(0.0, 1.0);
    if (nextProgress >= 1) {
      exitHistoryPlayback();
      return;
    }
    _emitState(_readState().copyWith(historyPlaybackProgress: nextProgress));
  }

  void setHistoryPlaybackSpeed(double speed) {
    if (_isClosed() || !const [0.5, 1, 2, 4, 8].contains(speed)) return;
    _emitState(_readState().copyWith(historyPlaybackSpeed: speed));
  }

  void exitHistoryPlayback() {
    if (_isClosed()) return;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    _historyRequestId++;
    _emitState(
      _readState().copyWith(
        historyPoints: const [],
        clearHistoryPlayback: true,
        isLoadingHistory: false,
        isHistoryPlaying: false,
        historyPlaybackProgress: 0,
      ),
    );
  }

  void stopFollowing() {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(clearFollowDeviceId: true));
  }

  void _startHistoryPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(_playbackTick, (_) {
      final state = _readState();
      if (_isClosed() || !state.isHistoryPlaying) {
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
      _emitState(state.copyWith(historyPlaybackProgress: nextProgress));
    });
  }

  void _onTelemetry(TelemetryUpdate update) {
    if (_isClosed()) return;
    final currentState = _readState();
    final vehicles = Map<String, VehicleTelemetry>.of(currentState.vehicles);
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
    _emitState(
      currentState.copyWith(
        vehicles: vehicles,
        lastUpdate: DateTime.now(),
        lastTelemetryDeviceId: update.deviceId,
      ),
    );
  }

  void _onGeofenceAlert(GeofenceEvent event) {
    if (_isClosed()) return;
    final recentAlerts = [
      event,
      ..._readState().recentGeofenceAlerts,
    ].take(20).toList();
    _emitState(
      _readState().copyWith(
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

  Future<void> dispose() async {
    _playbackTimer?.cancel();
    await _telemetrySubscription?.cancel();
    await _geofenceAlertSubscription?.cancel();
    await _statusSubscription?.cancel();
    await _observeTracker.dispose();
  }
}
