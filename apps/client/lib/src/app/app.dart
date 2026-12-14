import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/config/app_config.dart';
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
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sessionRestoreError = error;
        _isRestoringSession = false;
      });
    }
  }

  Future<void> _onAuthenticated(AuthSession session) async {
    await _sessionStorage.write(session);
    if (mounted) setState(() => _session = session);
  }

  Future<void> _signOut() async {
    await _sessionStorage.clear();
    if (mounted) setState(() => _session = null);
  }

  Widget _buildFleetMap(AuthSession session) {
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
    return BlocProvider(
      key: ValueKey(session.token),
      create: (_) => createFleetMapCubit(_config, session.token)..initialize(),
      child: FleetMapPage(
        socketUrl: _config.socketUrl,
        accessToken: session.token,
        chatDataSource: ChatRemoteDataSource(dio: dio),
        loadUsers: adminUsers.fetchUsers,
        createUser: adminUsers.createUser,
        roleActions: roleActions,
        onSignOut: _signOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return MaterialApp(
      title: 'Fleet Live',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _isRestoringSession
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _sessionRestoreError != null
          ? Scaffold(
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
                        unawaited(_restoreSession());
                      },
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : session == null
          ? AuthPage(
              repository: AuthRepositoryImpl(
                AuthRemoteDataSource(
                  dio: TrackerApiClient.create(baseUrl: _config.apiUrl),
                ),
              ),
              onAuthenticated: _onAuthenticated,
            )
          : _buildFleetMap(session),
    );
  }
}
