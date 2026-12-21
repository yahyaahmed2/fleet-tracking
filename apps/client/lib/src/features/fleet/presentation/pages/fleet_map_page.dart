import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/features/admin_users/data/models/admin_user_model.dart';
import 'package:client/src/features/chat/data/chat_remote_data_source.dart';
import 'package:client/src/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:client/src/features/chat/presentation/pages/chat_page.dart';
import 'package:client/src/core/network/socket/socket_service.dart';
import 'package:client/src/features/tracking/domain/entities/vehicle_telemetry.dart';
import 'package:client/src/features/fleet/presentation/controllers/fleet_map_page_controller.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_cubit.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';
import 'package:client/src/features/fleet/presentation/models/fleet_workspace.dart';
import 'package:client/src/features/tracking/presentation/utils/vehicle_marker_icon.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_desktop_navigation.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_map_canvas.dart';
import 'package:client/src/features/fleet/presentation/widgets/fleet_map_state_listeners.dart';
import 'package:client/src/features/devices/presentation/widgets/devices_workspace.dart';
import 'package:client/src/features/fleet/presentation/widgets/live_overlays.dart';
import 'package:client/src/features/fleet/presentation/widgets/playback_overlay.dart';
import 'package:client/src/features/history/presentation/widgets/playback_workspace.dart';
import 'package:client/src/features/roles/presentation/widgets/roles_workspace.dart';
import 'package:client/src/features/admin_users/presentation/widgets/users_workspace.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({
    super.key,
    required this.socketUrl,
    required this.chatDataSource,
    required this.socketCubit,
    required this.loadUsers,
    required this.createUser,
    this.roleActions,
    this.onSignOut,
  });

  final String socketUrl;
  final ChatRemoteDataSource chatDataSource;
  final SocketService socketCubit;
  final Future<List<AdminUserModel>> Function() loadUsers;
  final Future<AdminUserModel> Function({
    required String email,
    required String password,
  })
  createUser;
  final RolesWorkspaceActions? roleActions;
  final VoidCallback? onSignOut;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage>
    with SingleTickerProviderStateMixin {
  late final FleetMapPageController _controller;
  Future<BitmapDescriptor>? _vehicleIconFuture;
  BitmapDescriptor? _vehicleIcon;
  double? _vehicleIconPixelRatio;
  late final String _initialRoutePath;
  late FleetWorkspace _workspace;

  @override
  void initState() {
    super.initState();
    final path = Uri.parse(
      WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    ).path;
    _initialRoutePath = path.length > 1 && path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
    _workspace = switch (_initialRoutePath) {
      '/devices' => FleetWorkspace.devices,
      '/playback' => FleetWorkspace.playback,
      '/users' => FleetWorkspace.users,
      _ => FleetWorkspace.liveMap,
    };
    _controller = FleetMapPageController(vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (_initialRoutePath) {
        case '/chat':
          _openChat(updateRoute: false);
        case '/geofences':
          _openGeofences(context, context.read<FleetMapCubit>().state);
        case '/devices':
        case '/playback':
        case '/users':
          _logWorkspaceRoute(_workspace);
        default:
          _logNavigation('/');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pixelRatio = MediaQuery.of(context).devicePixelRatio;
    if (_vehicleIconPixelRatio == pixelRatio) return;
    _vehicleIconPixelRatio = pixelRatio;
    _vehicleIcon = null;
    _vehicleIconFuture = VehicleMarkerIcon.create(pixelRatio).then((icon) {
      _vehicleIcon = icon;
      return icon;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BitmapDescriptor>(
    future: _vehicleIconFuture,
    builder: (context, snapshot) {
      if (snapshot.hasError) return ErrorWidget(snapshot.error!);
      return _buildPage(context, _vehicleIcon ?? snapshot.data);
    },
  );

  Widget _buildPage(
    BuildContext context,
    BitmapDescriptor? vehicleIcon,
  ) => FleetMapStateListeners(
    onVehiclesChanged: (state) =>
        _controller.markerAnimator.seed(state.filteredVehicles),
    onGeofenceAlert: (state) => _controller.handleGeofenceAlert(context, state),
    onPlaybackChanged: _controller.handlePlayback,
    onTelemetryChanged: _controller.handleTelemetry,
    child: BlocBuilder<FleetMapCubit, FleetMapState>(
      builder: (context, state) => AnimatedBuilder(
        animation: _controller.drawingController,
        builder: (context, _) {
          final isWide = MediaQuery.sizeOf(context).width >= 900;
          return Scaffold(
            body: Row(
              children: [
                if (isWide)
                  FleetDesktopNavigation(
                    workspace: _workspace,
                    onSelectWorkspace: (workspace) =>
                        _selectWorkspace(context, workspace, state),
                    onManageGeofences: () => _openGeofences(context, state),
                    onOpenChat: _openChat,
                    onSignOut: widget.onSignOut,
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      AnimatedBuilder(
                        animation: _controller.markerAnimator,
                        builder: (context, _) => FleetMapCanvas(
                          state: state,
                          markerPositions: _controller.markerAnimator.positions,
                          markerRotations: _controller.markerAnimator.rotations,
                          vehicleIcon: vehicleIcon,
                          drawingMode: _controller.drawingController.mode,
                          polygonDraft:
                              _controller.drawingController.polygonPoints,
                          onTap: (location) =>
                              _controller.onMapTap(context, location),
                          onVehicleTap: (vehicle) => unawaited(
                            _controller.focusVehicle(context, vehicle),
                          ),
                          onMapCreated: (controller) =>
                              _controller.onMapCreated(controller, state),
                        ),
                      ),
                      if (_workspace == FleetWorkspace.users)
                        Positioned.fill(
                          child: UsersWorkspace(
                            loadUsers: widget.loadUsers,
                            createUser: widget.createUser,
                            roleManagementBuilder: widget.roleActions == null
                                ? null
                                : (_) => RolesWorkspace(
                                    actions: widget.roleActions!,
                                  ),
                          ),
                        )
                      else if (_workspace == FleetWorkspace.devices)
                        Positioned.fill(
                          child: DevicesWorkspace(
                            vehicles: state.filteredVehicles,
                            searchQuery: state.searchQuery,
                            searchController: _controller.searchController,
                            selectedDeviceId: state.selectedDeviceId,
                            lastUpdate: state.lastUpdate,
                            isLoadingDevices: state.isLoadingDevices,
                            deviceLoadError: state.deviceLoadError,
                            onRetry: () => unawaited(
                              context.read<FleetMapCubit>().loadDevices(),
                            ),
                            onVehicleTap: (vehicle) => unawaited(
                              _controller.focusVehicle(context, vehicle),
                            ),
                            onSearchChanged: (query) => context
                                .read<FleetMapCubit>()
                                .setSearchQuery(query),
                            onAddVehicle: () =>
                                unawaited(_controller.addVehicle(context)),
                          ),
                        )
                      else if (state.historyPlaybackDeviceId != null)
                        PlaybackOverlay(state: state)
                      else if (_workspace == FleetWorkspace.playback)
                        PlaybackWorkspace(
                          vehicles: state.filteredVehicles,
                          selectedDeviceId: state.selectedDeviceId,
                          selectedVehicle: state.vehicle(
                            state.selectedDeviceId,
                          ),
                          isLoadingDevices: state.isLoadingDevices,
                          deviceLoadError: state.deviceLoadError,
                          historyDays: state.historyDays,
                          selectedHistoryDay: state.selectedHistoryDay,
                          isLoadingHistoryDays: state.isLoadingHistoryDays,
                          historyDaysError: state.historyDaysError,
                          isLoadingHistory: state.isLoadingHistory,
                          onVehicleTap: (vehicle) => unawaited(
                            _controller.focusVehicle(context, vehicle),
                          ),
                          onDaySelected: (day) => context
                              .read<FleetMapCubit>()
                              .selectHistoryDay(day),
                          onPlayHistory: (vehicle) =>
                              _playHistory(context, vehicle, state),
                        )
                      else
                        LiveOverlays(
                          state: state,
                          socketUrl: widget.socketUrl,
                          onSignOut: isWide ? null : widget.onSignOut,
                          searchController: _controller.searchController,
                          showGeofenceButton: !isWide,
                          showFleetPanel: false,
                          onManageGeofences: () =>
                              _openGeofences(context, state),
                          onVehicleTap: (vehicle) => unawaited(
                            _controller.focusVehicle(context, vehicle),
                          ),
                          onAddVehicle: () =>
                              unawaited(_controller.addVehicle(context)),
                          onRetry: () => unawaited(
                            context.read<FleetMapCubit>().loadDevices(),
                          ),
                          onSearchChanged: (query) => context
                              .read<FleetMapCubit>()
                              .setSearchQuery(query),
                          onStopFollowing: () =>
                              context.read<FleetMapCubit>().stopFollowing(),
                          onHistoryDaySelected: (day) => context
                              .read<FleetMapCubit>()
                              .selectHistoryDay(day),
                          onPlayHistory: (vehicle) =>
                              _playHistory(context, vehicle, state),
                          drawingMode: _controller.drawingController.mode,
                          polygonPointCount:
                              _controller.drawingController.polygonPointCount,
                          onUndoDrawing: _controller.drawingController.undo,
                          onCancelDrawing: _controller.drawingController.cancel,
                          onFinishPolygon: () =>
                              _controller.finishPolygonDrawing(context),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: isWide
                ? null
                : NavigationBar(
                    selectedIndex: switch (_workspace) {
                      FleetWorkspace.liveMap => 0,
                      FleetWorkspace.playback => 1,
                      FleetWorkspace.devices => 3,
                      FleetWorkspace.users => 4,
                    },
                    onDestinationSelected: (index) {
                      if (index == 2) {
                        _openGeofences(context, state);
                      } else if (index == 5) {
                        _openChat();
                      } else {
                        _selectWorkspace(context, switch (index) {
                          0 => FleetWorkspace.liveMap,
                          1 => FleetWorkspace.playback,
                          3 => FleetWorkspace.devices,
                          _ => FleetWorkspace.users,
                        }, state);
                      }
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.map_outlined),
                        selectedIcon: Icon(Icons.map),
                        label: 'Live map',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.history),
                        label: 'Playback',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.fence_outlined),
                        label: 'Geofences',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.directions_car_outlined),
                        label: 'Devices',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.people_outline),
                        label: 'Users',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.chat_bubble_outline),
                        label: 'Chats',
                      ),
                    ],
                  ),
          );
        },
      ),
    ),
  );

  void _selectWorkspace(
    BuildContext context,
    FleetWorkspace workspace,
    FleetMapState state,
  ) {
    if (state.historyPlaybackDeviceId != null &&
        workspace == FleetWorkspace.liveMap) {
      context.read<FleetMapCubit>().exitHistoryPlayback();
    }
    final workspaceChanged = _workspace != workspace;
    setState(() => _workspace = workspace);
    if (workspaceChanged) _logWorkspaceRoute(workspace);
  }

  void _openGeofences(BuildContext context, FleetMapState state) {
    if (state.historyPlaybackDeviceId != null) {
      context.read<FleetMapCubit>().exitHistoryPlayback();
    }
    setState(() => _workspace = FleetWorkspace.liveMap);
    _logNavigation('/geofences');
    unawaited(
      _controller.geofenceActions.openManager(
        context,
        _controller.drawingController,
      ),
    );
  }

  void _openChat({bool updateRoute = true}) {
    if (updateRoute) _logNavigation('/chat');
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => BlocProvider(
                create: (_) => ChatCubit(
                  dataSource: widget.chatDataSource,
                  socketService: widget.socketCubit,
                ),
                child: const ChatPage(),
              ),
            ),
          )
          .then((_) {
            if (mounted) _logWorkspaceRoute(_workspace);
          }),
    );
  }

  void _logWorkspaceRoute(FleetWorkspace workspace) {
    final path = switch (workspace) {
      FleetWorkspace.liveMap => '/',
      FleetWorkspace.playback => '/playback',
      FleetWorkspace.devices => '/devices',
      FleetWorkspace.users => '/users',
    };
    _logNavigation(path);
  }

  void _logNavigation(String path) {
    final uri = Uri(path: path);
    if (kIsWeb) {
      unawaited(
        SystemNavigator.routeInformationUpdated(
          uri: uri,
          replace: false,
          state: null,
        ),
      );
    }
  }

  Future<void> _playHistory(
    BuildContext context,
    VehicleTelemetry vehicle,
    FleetMapState state,
  ) async {
    final cubit = context.read<FleetMapCubit>();
    final selectedDay = state.selectedHistoryDay;
    if (selectedDay == null) return;
    await cubit.loadHistory(vehicle, day: selectedDay);
    if (mounted && cubit.state.historyPlaybackDeviceId != null) {
      setState(() => _workspace = FleetWorkspace.playback);
    }
  }
}
