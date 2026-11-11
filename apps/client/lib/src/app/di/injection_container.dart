import '../../core/config/tracker_config.dart';
import '../../features/fleet/data/data_sources/tracker_remote_data_source.dart';
import '../../features/fleet/data/data_sources/tracker_socket_data_source.dart';
import '../../features/fleet/data/repositories/fleet_repository_impl.dart';
import '../../features/fleet/data/repositories/telemetry_repository_impl.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_devices.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_history.dart';
import '../../features/fleet/domain/use_cases/fetch_fleet_history_days.dart';
import '../../features/fleet/domain/use_cases/observe_tracker.dart';
import '../../features/fleet/presentation/cubit/fleet_map_cubit.dart';

FleetMapCubit createFleetMapCubit() {
  final fleetRepository = FleetRepositoryImpl(
    TrackerRemoteDataSource(baseUrl: trackerApiUrl),
  );
  final telemetryRepository = TelemetryRepositoryImpl(
    TrackerSocketDataSource(socketUrl: trackerSocketUrl),
  );
  return FleetMapCubit(
    FetchFleetDevices(fleetRepository),
    FetchFleetHistory(fleetRepository),
    FetchFleetHistoryDays(fleetRepository),
    ObserveTracker(telemetryRepository),
  );
}
