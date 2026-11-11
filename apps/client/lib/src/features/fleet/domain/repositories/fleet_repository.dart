import '../entities/fleet_device.dart';
import '../entities/fleet_history_point.dart';

abstract interface class FleetRepository {
  Future<List<FleetDevice>> fetchDevices();

  Future<List<DateTime>> fetchHistoryDays(String deviceId);

  Future<List<FleetHistoryPoint>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
    int limit = 1000,
  });
}
