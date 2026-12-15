import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/network/socket/socket_service.dart';
import '../../core/network/tracker_api_client.dart';
import '../../features/devices/data/data_sources/devices_remote_data_source.dart';
import '../../features/devices/data/repositories/devices_repository_impl.dart';
import '../../features/geofences/data/data_sources/geofences_remote_data_source.dart';
import '../../features/geofences/data/repositories/geofences_repository_impl.dart';
import '../../features/history/data/data_sources/history_remote_data_source.dart';
import '../../features/history/data/repositories/history_repository_impl.dart';
import '../../features/tracking/data/data_sources/tracker_socket_data_source.dart';
import '../../features/tracking/data/repositories/telemetry_repository_impl.dart';
import '../../features/devices/domain/use_cases/add_simulated_device.dart';
import '../../features/devices/domain/use_cases/fetch_fleet_devices.dart';
import '../../features/history/domain/use_cases/fetch_fleet_history.dart';
import '../../features/history/domain/use_cases/fetch_fleet_history_days.dart';
import '../../features/geofences/domain/use_cases/manage_fleet_geofences.dart';
import '../../features/tracking/domain/use_cases/observe_tracker.dart';
import '../../features/fleet/presentation/cubit/fleet_map_cubit.dart';

FleetMapCubit createFleetMapCubit(
  AppConfig config,
  String accessToken,
  SocketService socketService,
) {
  final Dio apiClient = TrackerApiClient.create(
    baseUrl: config.apiUrl,
    token: accessToken,
  );
  final devicesRepository = DevicesRepositoryImpl(
    DevicesRemoteDataSource(dio: apiClient),
  );
  final historyRepository = HistoryRepositoryImpl(
    HistoryRemoteDataSource(dio: apiClient),
  );
  final geofencesRepository = GeofencesRepositoryImpl(
    GeofencesRemoteDataSource(dio: apiClient),
  );
  final telemetryRepository = TelemetryRepositoryImpl(
    TrackerSocketDataSource(socketService: socketService),
  );
  return FleetMapCubit(
    FetchFleetDevices(devicesRepository),
    FetchFleetHistory(historyRepository),
    FetchFleetHistoryDays(historyRepository),
    ObserveTracker(telemetryRepository),
    ManageFleetGeofences(geofencesRepository),
    AddSimulatedDevice(devicesRepository),
  );
}
