import 'package:equatable/equatable.dart';

import '../../domain/entities/fleet_history_point.dart';
import '../../domain/entities/tracker_connection_status.dart';
import '../../domain/entities/vehicle_telemetry.dart';

class FleetMapState extends Equatable {
  FleetMapState({
    Map<String, VehicleTelemetry> vehicles = const {},
    List<FleetHistoryPoint> historyPoints = const [],
    List<DateTime> historyDays = const [],
    this.connectionStatus = TrackerConnectionStatus.connecting,
    this.lastUpdate,
    this.selectedDeviceId,
    this.followDeviceId,
    this.historyPlaybackDeviceId,
    this.isLoadingHistory = false,
    this.isHistoryPlaying = false,
    this.historyPlaybackProgress = 0,
    this.historyPlaybackSpeed = 1,
    this.selectedHistoryDay,
    this.isLoadingHistoryDays = false,
    this.searchQuery = '',
    this.isLoadingDevices = true,
    this.deviceLoadError,
    this.telemetryRevision = 0,
    this.lastTelemetryDeviceId,
  }) : vehicles = Map.unmodifiable(vehicles),
       historyPoints = List.unmodifiable(historyPoints),
       historyDays = List.unmodifiable(historyDays);

  final Map<String, VehicleTelemetry> vehicles;
  final List<FleetHistoryPoint> historyPoints;
  final List<DateTime> historyDays;
  final TrackerConnectionStatus connectionStatus;
  final DateTime? lastUpdate;
  final String? selectedDeviceId;
  final String? followDeviceId;
  final String? historyPlaybackDeviceId;
  final bool isLoadingHistory;
  final bool isHistoryPlaying;
  final double historyPlaybackProgress;
  final double historyPlaybackSpeed;
  final DateTime? selectedHistoryDay;
  final bool isLoadingHistoryDays;
  final String searchQuery;
  final bool isLoadingDevices;
  final String? deviceLoadError;
  final int telemetryRevision;
  final String? lastTelemetryDeviceId;

  List<VehicleTelemetry> get filteredVehicles {
    final query = searchQuery.trim().toLowerCase();
    final result = vehicles.values.toList()
      ..removeWhere((vehicle) {
        if (query.isEmpty) return false;
        return !vehicle.deviceId.toLowerCase().contains(query) &&
            !(vehicle.name?.toLowerCase().contains(query) ?? false);
      })
      ..sort((a, b) => a.deviceId.compareTo(b.deviceId));
    return result;
  }

  VehicleTelemetry? vehicle(String? deviceId) =>
      deviceId == null ? null : vehicles[deviceId];

  String get connectionStatusLabel => switch (connectionStatus) {
    TrackerConnectionStatus.connecting => 'Connecting',
    TrackerConnectionStatus.connected => 'Connected',
    TrackerConnectionStatus.connectionError => 'Connection error',
    TrackerConnectionStatus.reconnecting => 'Reconnecting',
  };

  FleetMapState copyWith({
    Map<String, VehicleTelemetry>? vehicles,
    List<FleetHistoryPoint>? historyPoints,
    List<DateTime>? historyDays,
    TrackerConnectionStatus? connectionStatus,
    DateTime? lastUpdate,
    String? selectedDeviceId,
    String? followDeviceId,
    bool clearFollowDeviceId = false,
    String? historyPlaybackDeviceId,
    bool clearHistoryPlayback = false,
    bool? isLoadingHistory,
    bool? isHistoryPlaying,
    double? historyPlaybackProgress,
    double? historyPlaybackSpeed,
    DateTime? selectedHistoryDay,
    bool clearSelectedHistoryDay = false,
    bool? isLoadingHistoryDays,
    String? searchQuery,
    bool? isLoadingDevices,
    String? deviceLoadError,
    bool clearDeviceLoadError = false,
    int? telemetryRevision,
    String? lastTelemetryDeviceId,
    bool clearLastTelemetryDeviceId = false,
  }) => FleetMapState(
    vehicles: vehicles ?? this.vehicles,
    historyPoints: historyPoints ?? this.historyPoints,
    historyDays: historyDays ?? this.historyDays,
    connectionStatus: connectionStatus ?? this.connectionStatus,
    lastUpdate: lastUpdate ?? this.lastUpdate,
    selectedDeviceId: selectedDeviceId ?? this.selectedDeviceId,
    followDeviceId: clearFollowDeviceId
        ? null
        : followDeviceId ?? this.followDeviceId,
    historyPlaybackDeviceId: clearHistoryPlayback
        ? null
        : historyPlaybackDeviceId ?? this.historyPlaybackDeviceId,
    isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
    isHistoryPlaying: isHistoryPlaying ?? this.isHistoryPlaying,
    historyPlaybackProgress:
        historyPlaybackProgress ?? this.historyPlaybackProgress,
    historyPlaybackSpeed: historyPlaybackSpeed ?? this.historyPlaybackSpeed,
    selectedHistoryDay: clearSelectedHistoryDay
        ? null
        : selectedHistoryDay ?? this.selectedHistoryDay,
    isLoadingHistoryDays: isLoadingHistoryDays ?? this.isLoadingHistoryDays,
    searchQuery: searchQuery ?? this.searchQuery,
    isLoadingDevices: isLoadingDevices ?? this.isLoadingDevices,
    deviceLoadError: clearDeviceLoadError
        ? null
        : deviceLoadError ?? this.deviceLoadError,
    telemetryRevision: telemetryRevision ?? this.telemetryRevision,
    lastTelemetryDeviceId: clearLastTelemetryDeviceId
        ? null
        : lastTelemetryDeviceId ?? this.lastTelemetryDeviceId,
  );

  @override
  List<Object?> get props => [
    vehicles,
    historyPoints,
    historyDays,
    connectionStatus,
    lastUpdate,
    selectedDeviceId,
    followDeviceId,
    historyPlaybackDeviceId,
    isLoadingHistory,
    isHistoryPlaying,
    historyPlaybackProgress,
    historyPlaybackSpeed,
    selectedHistoryDay,
    isLoadingHistoryDays,
    searchQuery,
    isLoadingDevices,
    deviceLoadError,
    telemetryRevision,
    lastTelemetryDeviceId,
  ];
}
