import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../entities/fleet_device.dart';
import '../entities/fleet_geofence.dart';
import '../entities/fleet_history_point.dart';
import '../entities/geofence_event.dart';

abstract interface class FleetRepository {
  Future<Either<Failure, List<FleetDevice>>> fetchDevices();

  Future<Either<Failure, List<DateTime>>> fetchHistoryDays(String deviceId);

  Future<Either<Failure, List<FleetHistoryPoint>>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });

  Future<Either<Failure, List<FleetGeofence>>> fetchGeofences();

  Future<Either<Failure, FleetGeofence>> createGeofence(FleetGeofence geofence);

  Future<Either<Failure, FleetGeofence>> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  });

  Future<Either<Failure, FleetGeofence>> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  );

  Future<Either<Failure, void>> deleteGeofence(String geofenceId);

  Future<Either<Failure, List<GeofenceEvent>>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  });
}
