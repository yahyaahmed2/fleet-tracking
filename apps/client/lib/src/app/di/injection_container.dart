import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/network/tracker_api_client.dart';
import '../../features/fleet/data/data_sources/tracker_remote_data_source.dart';
import '../../features/fleet/data/data_sources/tracker_socket_data_source.dart';
import '../../features/fleet/data/repositories/fleet_repository_impl.dart';
import '../../features/fleet/data/repositories/telemetry_repository_impl.dart';
import '../../features/fleet/domain/use_cases/add_simulated_device.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_devices.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_history.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_history_days.dart';
import '../../features/fleet/domain/use_cases/manage_fleet_geofences.dart';
import '../../features/fleet/domain/use_cases/observe_tracker.dart';
import '../../features/fleet/presentation/cubit/fleet_map_cubit.dart';

FleetMapCubit createFleetMapCubit(AppConfig config, String accessToken) {
  final Dio apiClient = TrackerApiClient.create(
    baseUrl: config.apiUrl,
    token: accessToken,
  );
  final fleetRepository = FleetRepositoryImpl(
    TrackerRemoteDataSource(dio: apiClient),
  );
  final telemetryRepository = TelemetryRepositoryImpl(
    TrackerSocketDataSource(socketUrl: config.socketUrl, token: accessToken),
  );
  return FleetMapCubit(
    FetchFleetDevices(fleetRepository),
    FetchFleetHistory(fleetRepository),
    FetchFleetHistoryDays(fleetRepository),
    ObserveTracker(telemetryRepository),
    ManageFleetGeofences(fleetRepository),
    AddSimulatedDevice(fleetRepository),
  );
}
