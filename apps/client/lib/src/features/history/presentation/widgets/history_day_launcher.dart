import 'package:flutter/material.dart';

class HistoryDayLauncher extends StatelessWidget {
  const HistoryDayLauncher({
    super.key,
    required this.days,
    required this.selectedDay,
    required this.isLoadingDays,
    required this.error,
    required this.isLoadingPlayback,
    required this.onDaySelected,
    required this.onPlay,
  });

  final List<DateTime> days;
  final DateTime? selectedDay;
  final bool isLoadingDays;
  final String? error;
  final bool isLoadingPlayback;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFF9FAF7),
    elevation: 4,
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 252,
      height: 56,
      child: Row(
        children: [
          const SizedBox(width: 12),
          const Icon(Icons.calendar_month, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<DateTime>(
                value: selectedDay,
                isExpanded: true,
                hint: Text(
                  isLoadingDays
                      ? 'Loading days...'
                      : error == null
                      ? 'No history days'
                      : 'Unable to load days',
                ),
                items: days
                    .map(
                      (day) => DropdownMenuItem(
                        value: day,
                        child: Text(_formatDay(day)),
                      ),
                    )
                    .toList(),
                onChanged: isLoadingDays
                    ? null
                    : (day) {
                        if (day != null) onDaySelected(day);
                      },
              ),
            ),
          ),
          if (error != null)
            Tooltip(
              message: error!,
              child: const Icon(Icons.error_outline, color: Color(0xFF9B3027)),
            ),
          IconButton(
            tooltip: 'Play selected day',
            onPressed: selectedDay == null || isLoadingPlayback || isLoadingDays
                ? null
                : onPlay,
            icon: isLoadingPlayback
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
          ),
          const SizedBox(width: 4),
        ],
      ),
    ),
  );

  static String _formatDay(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
}
