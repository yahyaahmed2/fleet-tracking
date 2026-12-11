import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/history/presentation/utils/history_playback.dart';
import 'package:client/src/features/history/presentation/widgets/history_playback_control.dart';

class PlaybackOverlay extends StatelessWidget {
  const PlaybackOverlay({super.key, required this.state});

  final FleetMapState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FleetMapCubit>();
    final playbackDeviceId = state.historyPlaybackDeviceId;
    return HistoryPlaybackControl(
      vehicleName:
          state.vehicle(playbackDeviceId)?.name ?? playbackDeviceId ?? '',
      playbackDay: state.selectedHistoryDay,
      progress: state.historyPlaybackProgress,
      isLoading: state.isLoadingHistory,
      error: state.historyError,
      isPlaying: state.isHistoryPlaying,
      playbackSpeed: state.historyPlaybackSpeed,
      hasPoints: state.historyPoints.isNotEmpty,
      startTime: state.historyPoints.firstOrNull?.recordedAt,
      currentTime: HistoryPlayback.timeAt(
        points: state.historyPoints,
        progress: state.historyPlaybackProgress,
      ),
      endTime: state.historyPoints.lastOrNull?.recordedAt,
      onExit: cubit.exitHistoryPlayback,
      onTogglePlayback: () {
        if (state.isHistoryPlaying) {
          cubit.pauseHistoryPlayback();
        } else {
          cubit.resumeHistoryPlayback();
        }
      },
      onPlaybackSpeedChanged: cubit.setHistoryPlaybackSpeed,
      onSeekStart: cubit.pauseHistoryPlayback,
      onSeek: cubit.seekHistoryPlayback,
      onSeekEnd: (_) => cubit.resumeHistoryPlayback(),
    );
  }
}
