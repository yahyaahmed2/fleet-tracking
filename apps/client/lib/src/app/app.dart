import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/config/tracker_config.dart';
import 'di/injection_container.dart';
import '../features/fleet/presentation/pages/fleet_map_page.dart';

class FleetApp extends StatelessWidget {
  const FleetApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fleet Live',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF167D72),
        surface: const Color(0xFFF7F8F5),
      ),
      useMaterial3: true,
    ),
    home: BlocProvider(
      create: (_) => createFleetMapCubit()..initialize(),
      child: FleetMapPage(socketUrl: trackerSocketUrl),
    ),
  );
}
