import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/config/app_config.dart';
import '../core/network/socket/socket_cubit.dart';
import '../core/network/tracker_api_client.dart';
import '../core/theme/app_theme.dart';
import 'di/injection_container.dart';
import '../features/auth/data/data_sources/auth_remote_data_source.dart';
import '../features/auth/data/data_sources/auth_session_storage.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/pages/auth_page.dart';
import '../features/admin_users/data/data_sources/admin_users_remote_data_source.dart';
import '../features/roles/data/data_sources/admin_roles_remote_data_source.dart';
import '../features/fleet/presentation/pages/fleet_map_page.dart';
import '../features/chat/data/chat_remote_data_source.dart';
import '../features/roles/presentation/widgets/roles_workspace.dart';

class FleetApp extends StatefulWidget {
  const FleetApp({super.key, this.sessionStorage});

  final AuthSessionStorage? sessionStorage;

  @override
  State<FleetApp> createState() => _FleetAppState();
}

class _FleetAppState extends State<FleetApp> {
  static final _config = AppConfig.fromEnvironment();
  late final AuthSessionStorage _sessionStorage;
  final ValueNotifier<int> _routeRevision = ValueNotifier(0);
  AuthSession? _session;
  bool _isRestoringSession = true;
  Object? _sessionRestoreError;

  @override
  void initState() {
    super.initState();
    _sessionStorage =
        widget.sessionStorage ?? SharedPreferencesAuthSessionStorage();
    unawaited(_restoreSession());
  }

  Future<void> _restoreSession() async {
    try {
      final session = await _sessionStorage.read();
      if (!mounted) return;
      setState(() {
        _session = session;
        _sessionRestoreError = null;
        _isRestoringSession = false;
      });
      _routeRevision.value++;
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sessionRestoreError = error;
        _isRestoringSession = false;
      });
      _routeRevision.value++;
    }
  }

  Future<void> _onAuthenticated(AuthSession session) async {
    await _sessionStorage.write(session);
    if (!mounted) return;
    setState(() => _session = session);
    _routeRevision.value++;
  }

  Future<void> _signOut() async {
    await _sessionStorage.clear();
    if (!mounted) return;
    setState(() => _session = null);
    _routeRevision.value++;
  }

  Widget _buildFleetMap(AuthSession session) {
    final socketCubit = SocketCubit(
      socketUrl: _config.socketUrl,
      token: session.token,
    );
    final dio = TrackerApiClient.create(
      baseUrl: _config.apiUrl,
      token: session.token,
    );
    final adminUsers = AdminUsersRemoteDataSource(dio: dio);
    final adminRoles = AdminRolesRemoteDataSource(dio: dio);
    final roleActions = RolesWorkspaceActions(
      loadRoles: adminRoles.fetchRoles,
      createRole: adminRoles.createRole,
      loadUsers: adminUsers.fetchUsers,
      loadDevices: adminRoles.fetchDevices,
      assignUsers: adminRoles.assignUsersToRole,
      assignDevices: adminRoles.assignDevicesToRole,
      deleteRole: adminRoles.deleteRole,
    );
    return MultiBlocProvider(
      key: ValueKey(session.token),
      providers: [
        BlocProvider<SocketCubit>(create: (_) => socketCubit),
        BlocProvider(
          create: (_) =>
              createFleetMapCubit(_config, session.token, socketCubit)
                ..initialize(),
        ),
      ],
      child: FleetMapPage(
        socketUrl: _config.socketUrl,
        socketCubit: socketCubit,
        chatDataSource: ChatRemoteDataSource(dio: dio),
        loadUsers: adminUsers.fetchUsers,
        createUser: adminUsers.createUser,
        roleActions: roleActions,
        onSignOut: _signOut,
      ),
    );
  }

  Route<void> _buildRoute(RouteSettings settings) => MaterialPageRoute<void>(
    settings: settings,
    builder: (_) => ValueListenableBuilder<int>(
      valueListenable: _routeRevision,
      builder: (context, _, _) => _buildCurrentPage(),
    ),
  );

  Widget _buildCurrentPage() {
    final session = _session;
    if (_isRestoringSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_sessionRestoreError != null) return _buildSessionRestoreError();
    if (session == null) return _buildAuthPage();
    return _buildFleetMap(session);
  }

  Widget _buildAuthPage() => AuthPage(
    repository: AuthRepositoryImpl(
      AuthRemoteDataSource(
        dio: TrackerApiClient.create(baseUrl: _config.apiUrl),
      ),
    ),
    onAuthenticated: _onAuthenticated,
  );

  Widget _buildSessionRestoreError() => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Could not restore your saved session.'),
          const SizedBox(height: 12),
          Text('Details: $_sessionRestoreError'),
          TextButton(
            onPressed: () {
              setState(() => _isRestoringSession = true);
              _routeRevision.value++;
              unawaited(_restoreSession());
            },
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  @override
  void dispose() {
    _routeRevision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fleet Live',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      onGenerateRoute: _buildRoute,
    );
  }
}
