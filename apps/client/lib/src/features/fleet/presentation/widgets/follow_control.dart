import 'package:flutter/material.dart';

class FollowControl extends StatelessWidget {
  const FollowControl({
    super.key,
    required this.vehicleName,
    required this.onStop,
  });

  final String vehicleName;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 252),
          child: Tooltip(
            message: 'Following $vehicleName',
            child: FloatingActionButton.extended(
              heroTag: 'stop-following',
              onPressed: onStop,
              icon: const Icon(Icons.pause),
              label: const Text('Stop following'),
            ),
          ),
        ),
      ),
    );
  }
}
