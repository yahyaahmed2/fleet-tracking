import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/config/app_config.dart';
import '../core/network/tracker_api_client.dart';
import '../core/theme/app_theme.dart';
import 'di/injection_container.dart';
import '../features/auth/data/data_sources/auth_remote_data_source.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/pages/auth_page.dart';
import '../features/fleet/presentation/pages/fleet_map_page.dart';

class FleetApp extends StatefulWidget {
  const FleetApp({super.key});

  @override
  State<FleetApp> createState() => _FleetAppState();
}

class _FleetAppState extends State<FleetApp> {
  static final _config = AppConfig.fromEnvironment();
  AuthSession? _session;

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return MaterialApp(
      title: 'Fleet Live',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: session == null
          ? AuthPage(
              repository: AuthRepositoryImpl(
                AuthRemoteDataSource(
                  dio: TrackerApiClient.create(baseUrl: _config.apiUrl),
                ),
              ),
              onAuthenticated: (value) => setState(() => _session = value),
            )
          : BlocProvider(
              key: ValueKey(session.token),
              create: (_) =>
                  createFleetMapCubit(_config, session.token)..initialize(),
              child: FleetMapPage(
                socketUrl: _config.socketUrl,
                onSignOut: () => setState(() => _session = null),
              ),
            ),
    );
  }
}
