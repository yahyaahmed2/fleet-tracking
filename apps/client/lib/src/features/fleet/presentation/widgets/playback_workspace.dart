import 'package:flutter/material.dart';

import '../../domain/entities/vehicle_telemetry.dart';
import '../cubit/fleet_map_state.dart';
import 'history_day_launcher.dart';

class PlaybackWorkspace extends StatelessWidget {
  const PlaybackWorkspace({
    super.key,
    required this.state,
    required this.onVehicleTap,
    required this.onDaySelected,
    required this.onPlayHistory,
  });

  final FleetMapState state;
  final ValueChanged<VehicleTelemetry> onVehicleTap;
  final ValueChanged<DateTime> onDaySelected;
  final Future<void> Function(VehicleTelemetry vehicle) onPlayHistory;

  @override
  Widget build(BuildContext context) {
    final vehicles = state.filteredVehicles;
    final selectedVehicle = state.vehicle(state.selectedDeviceId);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final panelWidth = (screenWidth - 32).clamp(0.0, 400.0).toDouble();

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Container(
          width: panelWidth,
          constraints: const BoxConstraints(maxHeight: 420),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFFCFDFC).withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE6ECE8)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x220F2821),
                blurRadius: 28,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F3EF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      color: Color(0xFF167D72),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Playback',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Review a vehicle route history',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF66716E)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F4F1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${vehicles.length} vehicles',
                      style: const TextStyle(
                        color: Color(0xFF596560),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (vehicles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    state.isLoadingDevices
                        ? 'Loading vehicles...'
                        : state.deviceLoadError ?? 'No vehicles available.',
                    style: const TextStyle(color: Color(0xFF66716E)),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: vehicles.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final vehicle = vehicles[index];
                      final isSelected =
                          vehicle.deviceId == state.selectedDeviceId;
                      return Material(
                        color: isSelected
                            ? const Color(0xFFEAF4F0)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          onTap: () => onVehicleTap(vehicle),
                          borderRadius: BorderRadius.circular(13),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.local_shipping_outlined,
                                  size: 19,
                                  color: isSelected
                                      ? const Color(0xFF167D72)
                                      : const Color(0xFF77837F),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        vehicle.name ?? vehicle.deviceId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        vehicle.deviceId,
                                        style: const TextStyle(
                                          color: Color(0xFF73807B),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF167D72),
                                    size: 18,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (selectedVehicle != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFE6ECE8)),
                ),
                Text(
                  'Choose a day',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF46534E),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                HistoryDayLauncher(
                  days: state.historyDays,
                  selectedDay: state.selectedHistoryDay,
                  isLoadingDays: state.isLoadingHistoryDays,
                  error: state.historyDaysError,
                  isLoadingPlayback: state.isLoadingHistory,
                  onDaySelected: onDaySelected,
                  onPlay: () {
                    if (state.selectedHistoryDay != null) {
                      onPlayHistory(selectedVehicle);
                    }
                  },
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Select a vehicle to see available history.',
                    style: TextStyle(color: Color(0xFF66716E), fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
