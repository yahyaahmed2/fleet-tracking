import 'package:flutter/material.dart';

class HistoryPlaybackControl extends StatelessWidget {
  const HistoryPlaybackControl({
    super.key,
    required this.vehicleName,
    required this.playbackDay,
    required this.progress,
    required this.isLoading,
    required this.error,
    required this.isPlaying,
    required this.playbackSpeed,
    required this.hasPoints,
    required this.startTime,
    required this.currentTime,
    required this.endTime,
    required this.onExit,
    required this.onTogglePlayback,
    required this.onPlaybackSpeedChanged,
    required this.onSeekStart,
    required this.onSeek,
    required this.onSeekEnd,
  });

  final String vehicleName;
  final DateTime? playbackDay;
  final double progress;
  final bool isLoading;
  final String? error;
  final bool isPlaying;
  final double playbackSpeed;
  final bool hasPoints;
  final DateTime? startTime;
  final DateTime? currentTime;
  final DateTime? endTime;
  final VoidCallback onExit;
  final VoidCallback onTogglePlayback;
  final ValueChanged<double> onPlaybackSpeedChanged;
  final VoidCallback onSeekStart;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onSeekEnd;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAF7).withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x30000000),
              blurRadius: 18,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Playback · ${_formatDay(playbackDay)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        vehicleName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Exit playback',
                  onPressed: onExit,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (isLoading)
              const LinearProgressIndicator(minHeight: 2)
            else if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (!hasPoints)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No historical points available'),
              )
            else ...[
              Row(
                children: [
                  IconButton(
                    tooltip: isPlaying ? 'Pause playback' : 'Resume playback',
                    onPressed: onTogglePlayback,
                    icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                  ),
                  PopupMenuButton<double>(
                    tooltip: 'Playback speed',
                    initialValue: playbackSpeed,
                    onSelected: onPlaybackSpeedChanged,
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 0.5, child: Text('0.5×')),
                      PopupMenuItem(value: 1, child: Text('1×')),
                      PopupMenuItem(value: 2, child: Text('2×')),
                      PopupMenuItem(value: 4, child: Text('4×')),
                      PopupMenuItem(value: 8, child: Text('8×')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.speed, size: 20),
                          const SizedBox(width: 4),
                          Text('$playbackSpeed×'),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      min: 0,
                      max: 1,
                      value: progress.clamp(0.0, 1.0),
                      onChangeStart: (_) => onSeekStart(),
                      onChanged: onSeek,
                      onChangeEnd: onSeekEnd,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text(_formatTime(startTime))),
                  Expanded(
                    child: Text(
                      _formatTime(currentTime),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    child: Text(_formatTime(endTime), textAlign: TextAlign.end),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );

  static String _formatTime(DateTime? time) {
    if (time == null) return '--:--';
    final local = time.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$month/$day $hour:$minute';
  }

  static String _formatDay(DateTime? day) {
    if (day == null) return 'selected day';
    final year = day.year.toString().padLeft(4, '0');
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '$year-$month-$date';
  }
}
