import '../entities/fleet_device.dart';
import '../entities/fleet_geofence.dart';
import '../entities/fleet_history_point.dart';
import '../entities/geofence_event.dart';

abstract interface class FleetRepository {
  Future<List<FleetDevice>> fetchDevices();

  Future<List<DateTime>> fetchHistoryDays(String deviceId);

  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });

  Future<List<FleetGeofence>> fetchGeofences();

  Future<FleetGeofence> createGeofence(FleetGeofence geofence);

  Future<FleetGeofence> updateGeofence(
    String geofenceId, {
    String? name,
    bool? active,
  });

  Future<FleetGeofence> assignGeofenceDevices(
    String geofenceId,
    List<String> deviceIds,
  );

  Future<void> deleteGeofence(String geofenceId);

  Future<List<GeofenceEvent>> fetchGeofenceEvents({
    required String deviceId,
    required DateTime from,
    required DateTime to,
  });
}
