import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/network/tracker_api_client.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import 'di/injection_container.dart';
import '../features/fleet/presentation/pages/fleet_map_page.dart';

class FleetApp extends StatelessWidget {
  const FleetApp({super.key});

  static final _config = AppConfig.fromEnvironment();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fleet Live',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: BlocProvider(
      create: (_) => createFleetMapCubit(_config)..initialize(),
      child: FleetMapPage(
        socketUrl: _config.socketUrl,
        apiClient: TrackerApiClient.create(baseUrl: _config.apiUrl),
      ),
    ),
  );
}
