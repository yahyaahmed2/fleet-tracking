import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';

class FleetMapStateListeners extends StatelessWidget {
  const FleetMapStateListeners({
    super.key,
    required this.onVehiclesChanged,
    required this.onGeofenceAlert,
    required this.onPlaybackChanged,
    required this.onTelemetryChanged,
    required this.child,
  });

  final ValueChanged<FleetMapState> onVehiclesChanged;
  final ValueChanged<FleetMapState> onGeofenceAlert;
  final ValueChanged<FleetMapState> onPlaybackChanged;
  final ValueChanged<FleetMapState> onTelemetryChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<FleetMapCubit, FleetMapState>(
        listenWhen: (previous, current) =>
            previous.vehicles != current.vehicles,
        listener: (context, state) => onVehiclesChanged(state),
      ),
      BlocListener<FleetMapCubit, FleetMapState>(
        listenWhen: (previous, current) =>
            previous.lastGeofenceAlert != current.lastGeofenceAlert,
        listener: (context, state) => onGeofenceAlert(state),
      ),
      BlocListener<FleetMapCubit, FleetMapState>(
        listenWhen: _playbackChanged,
        listener: (context, state) => onPlaybackChanged(state),
      ),
      BlocListener<FleetMapCubit, FleetMapState>(
        listenWhen: (previous, current) =>
            previous.lastUpdate != current.lastUpdate &&
            current.lastTelemetryDeviceId != null,
        listener: (context, state) => onTelemetryChanged(state),
      ),
    ],
    child: child,
  );

  static bool _playbackChanged(FleetMapState previous, FleetMapState current) =>
      previous.historyPlaybackDeviceId != current.historyPlaybackDeviceId ||
      previous.historyPoints != current.historyPoints ||
      previous.historyPlaybackProgress != current.historyPlaybackProgress ||
      previous.followDeviceId != current.followDeviceId ||
      previous.selectedDeviceId != current.selectedDeviceId;
}
