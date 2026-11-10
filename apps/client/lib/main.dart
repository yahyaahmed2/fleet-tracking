import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import 'tracker_api.dart';

const String _configuredApiUrl = String.fromEnvironment('TRACKER_API_URL');

String get _trackerApiUrl {
  if (_configuredApiUrl.isNotEmpty) return _configuredApiUrl;
  return defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:3000'
      : 'http://127.0.0.1:3000';
}

void main() {
  runApp(const FleetMapApp());
}

class FleetMapApp extends StatelessWidget {
  const FleetMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fleet Live',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF167D72),
          surface: const Color(0xFFF7F8F5),
        ),
        useMaterial3: true,
      ),
      home: const FleetMapPage(),
    );
  }
}

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, this.api, this.enableSocket = true});

  final TrackerApi? api;
  final bool enableSocket;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage> {
  static const LatLng _cairo = LatLng(30.0444, 31.2357);
  static const String _configuredSocketUrl = String.fromEnvironment(
    'TRACKER_SOCKET_URL',
  );

  final Map<String, _Telemetry> _vehicles = {};
  final TextEditingController _searchController = TextEditingController();
  late final TrackerApi _api;
  socket_io.Socket? _socket;
  GoogleMapController? _mapController;
  String _connectionStatus = 'Connecting';
  DateTime? _lastUpdate;
  String? _selectedDeviceId;
  String? _followDeviceId;
  String _searchQuery = '';
  bool _isLoadingDevices = true;
  String? _deviceLoadError;

  String get _socketUrl {
    if (_configuredSocketUrl.isNotEmpty) return _configuredSocketUrl;
    return _trackerApiUrl;
  }

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DioTrackerApi(baseUrl: _trackerApiUrl);
    if (widget.enableSocket) _connectToTracker();
    _loadDevices(initial: true);
  }

  Future<void> _loadDevices({bool initial = false}) async {
    if (!initial) {
      setState(() {
        _isLoadingDevices = true;
        _deviceLoadError = null;
      });
    }

    try {
      final devices = await _api.fetchDevices();
      if (!mounted) return;
      setState(() {
        for (final device in devices) {
          _vehicles.putIfAbsent(
            device.id,
            () => _Telemetry(
              deviceId: device.id,
              name: device.name,
              position: LatLng(device.latitude, device.longitude),
              lastSeenAt: device.lastSeenAt,
            ),
          );
        }
        _isLoadingDevices = false;
        _deviceLoadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingDevices = false;
        _deviceLoadError =
            'Unable to load devices. Check the tracker service and retry.';
      });
    }
  }

  void _connectToTracker() {
    final socket = socket_io.io(_socketUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'reconnection': true,
    });
    _socket = socket;
    socket.onConnect((_) {
      if (mounted) setState(() => _connectionStatus = 'Connected');
    });
    socket.onConnectError((_) {
      if (mounted) setState(() => _connectionStatus = 'Connection error');
    });
    socket.onDisconnect((_) {
      if (mounted) setState(() => _connectionStatus = 'Reconnecting');
    });
    socket.on('telemetry:update', _onTelemetry);
    socket.connect();
  }

  void _onTelemetry(dynamic payload) {
    if (payload is! Map) return;
    final data = Map<String, dynamic>.from(payload);
    final deviceId = data['deviceId'];
    final lat = data['lat'];
    final lng = data['lng'];
    if (deviceId is! String || lat is! num || lng is! num) return;

    final vehicle = _Telemetry(
      deviceId: deviceId,
      name: _vehicles[deviceId]?.name,
      position: LatLng(lat.toDouble(), lng.toDouble()),
      speed: (data['speed'] as num?)?.toDouble() ?? 0,
      heading: (data['heading'] as num?)?.toDouble() ?? 0,
      ignition: data['ignition'] as bool? ?? false,
      battery: (data['battery'] as num?)?.toInt() ?? 0,
      lastSeenAt: DateTime.tryParse(data['recordedAt'] as String? ?? ''),
    );
    if (!mounted) return;
    setState(() {
      _vehicles[deviceId] = vehicle;
      _lastUpdate = DateTime.now();
    });
    if (deviceId == _followDeviceId) {
      unawaited(_moveCameraTo(vehicle.position));
    }
  }

  Set<Marker> get _markers => _filteredVehicles.map((vehicle) {
    return Marker(
      markerId: MarkerId(vehicle.deviceId),
      position: vehicle.position,
      icon: BitmapDescriptor.defaultMarker,
      infoWindow: InfoWindow(
        title: vehicle.name ?? vehicle.deviceId,
        snippet: vehicle.speed == null
            ? vehicle.deviceId
            : '${vehicle.speed!.toStringAsFixed(0)} km/h | Heading: ${vehicle.heading!.toInt()}°',
      ),
      onTap: () => setState(() => _selectedDeviceId = vehicle.deviceId),
    );
  }).toSet();

  List<_Telemetry> get _filteredVehicles {
    final query = _searchQuery.trim().toLowerCase();
    final vehicles = _vehicles.values.toList()
      ..removeWhere((vehicle) {
        if (query.isEmpty) return false;
        return !vehicle.deviceId.toLowerCase().contains(query) &&
            !(vehicle.name?.toLowerCase().contains(query) ?? false);
      })
      ..sort((a, b) => a.deviceId.compareTo(b.deviceId));
    return vehicles;
  }

  Future<void> _focusVehicle(_Telemetry vehicle) async {
    setState(() {
      _selectedDeviceId = vehicle.deviceId;
      _followDeviceId = vehicle.deviceId;
    });
    await _moveCameraTo(vehicle.position, zoom: 15);
  }

  Future<void> _moveCameraTo(LatLng position, {double? zoom}) async {
    final controller = _mapController;
    if (controller == null) return;
    final update = zoom == null
        ? CameraUpdate.newLatLng(position)
        : CameraUpdate.newLatLngZoom(position, zoom);
    await controller.animateCamera(update);
  }

  void _stopFollowing() {
    setState(() => _followDeviceId = null);
  }

  @override
  void dispose() {
    _socket?.dispose();
    _mapController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: _cairo,
              zoom: 12.5,
            ),
            markers: _markers,
            mapToolbarEnabled: false,
            myLocationButtonEnabled: false,
            onMapCreated: (controller) {
              _mapController = controller;
              final vehicle = _vehicles[_followDeviceId];
              if (vehicle != null) {
                unawaited(_moveCameraTo(vehicle.position, zoom: 15));
              }
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: _MapHeader(
                connectionStatus: _connectionStatus,
                vehicleCount: _filteredVehicles.length,
                socketUrl: _socketUrl,
                isLoadingDevices: _isLoadingDevices,
                deviceLoadError: _deviceLoadError,
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _FleetPanel(
                vehicles: _filteredVehicles,
                searchQuery: _searchQuery,
                searchController: _searchController,
                selectedDeviceId: _selectedDeviceId,
                lastUpdate: _lastUpdate,
                isLoadingDevices: _isLoadingDevices,
                deviceLoadError: _deviceLoadError,
                onRetry: _loadDevices,
                onVehicleTap: _focusVehicle,
                onSearchChanged: (query) =>
                    setState(() => _searchQuery = query),
              ),
            ),
          ),
          if (_followDeviceId != null)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16, bottom: 252),
                  child: Tooltip(
                    message:
                        'Following ${_vehicles[_followDeviceId]?.name ?? _followDeviceId}',
                    child: FloatingActionButton.extended(
                      heroTag: 'stop-following',
                      onPressed: _stopFollowing,
                      icon: const Icon(Icons.pause),
                      label: const Text('Stop following'),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Telemetry {
  const _Telemetry({
    required this.deviceId,
    required this.position,
    this.name,
    this.speed,
    this.heading,
    this.ignition,
    this.battery,
    this.lastSeenAt,
  });

  final String deviceId;
  final String? name;
  final LatLng position;
  final double? speed;
  final double? heading;
  final bool? ignition;
  final int? battery;
  final DateTime? lastSeenAt;
}

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.connectionStatus,
    required this.vehicleCount,
    required this.socketUrl,
    required this.isLoadingDevices,
    required this.deviceLoadError,
  });

  final String connectionStatus;
  final int vehicleCount;
  final String socketUrl;
  final bool isLoadingDevices;
  final String? deviceLoadError;

  @override
  Widget build(BuildContext context) {
    final connected = connectionStatus == 'Connected';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_outlined, color: Color(0xFF167D72)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'FLEET LIVE',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                Text(
                  isLoadingDevices
                      ? 'Loading devices...'
                      : deviceLoadError != null && vehicleCount == 0
                      ? 'Device list unavailable'
                      : '$vehicleCount ${vehicleCount == 1 ? 'vehicle' : 'vehicles'} on map',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFF66716E)),
                ),
              ],
            ),
          ),
          Tooltip(
            message: socketUrl,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 9,
                  color: connected
                      ? const Color(0xFF168A5B)
                      : const Color(0xFFCC8533),
                ),
                const SizedBox(width: 6),
                Text(
                  connectionStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FleetPanel extends StatelessWidget {
  const _FleetPanel({
    required this.vehicles,
    required this.searchQuery,
    required this.searchController,
    required this.selectedDeviceId,
    required this.lastUpdate,
    required this.isLoadingDevices,
    required this.deviceLoadError,
    required this.onRetry,
    required this.onVehicleTap,
    required this.onSearchChanged,
  });

  final List<_Telemetry> vehicles;
  final String searchQuery;
  final TextEditingController searchController;
  final String? selectedDeviceId;
  final DateTime? lastUpdate;
  final bool isLoadingDevices;
  final String? deviceLoadError;
  final VoidCallback onRetry;
  final ValueChanged<_Telemetry> onVehicleTap;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 236,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAF7).withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 18,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Vehicles',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                isLoadingDevices
                    ? 'Loading devices...'
                    : lastUpdate == null
                    ? 'Waiting for telemetry'
                    : 'Updated ${_timeAgo(lastUpdate!)}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: const Color(0xFF66716E)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search name or device ID',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          searchController.clear();
                          onSearchChanged('');
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(color: Color(0xFFDCE2DE)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(color: Color(0xFFDCE2DE)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: _buildVehicleContent(context)),
        ],
      ),
    );
  }

  Widget _buildVehicleContent(BuildContext context) {
    if (vehicles.isEmpty && isLoadingDevices) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(height: 10),
            Text('Loading devices...'),
          ],
        ),
      );
    }

    if (vehicles.isEmpty && deviceLoadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              deviceLoadError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF8A382E)),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (vehicles.isEmpty) {
      return Center(
        child: Text(
          searchQuery.trim().isEmpty
              ? 'No devices available'
              : 'No matching vehicles',
          style: TextStyle(color: Color(0xFF66716E)),
        ),
      );
    }

    return ListView.separated(
      itemCount: vehicles.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        final selected = vehicle.deviceId == selectedDeviceId;
        final details = <String>[];
        if (vehicle.speed != null) {
          details.add('${vehicle.speed!.toStringAsFixed(0)} km/h');
        }
        if (vehicle.battery != null) {
          details.add('${vehicle.battery}% battery');
        }
        if (details.isEmpty) {
          details.add('Last seen ${_timeAgo(vehicle.lastSeenAt)}');
        }
        return Material(
          type: MaterialType.transparency,
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            selected: selected,
            selectedTileColor: const Color(0xFFE7F2EE),
            leading: Icon(
              Icons.local_shipping,
              color: vehicle.ignition == null
                  ? const Color(0xFF66716E)
                  : vehicle.ignition!
                  ? const Color(0xFF167D72)
                  : const Color(0xFFB9742D),
            ),
            title: Text(
              vehicle.name ?? vehicle.deviceId,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('${vehicle.deviceId} | ${details.join(' | ')}'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => onVehicleTap(vehicle),
          ),
        );
      },
    );
  }

  static String _timeAgo(DateTime? time) {
    if (time == null) return 'time unavailable';
    final seconds = DateTime.now().difference(time).inSeconds;
    if (seconds < 5) return 'just now';
    if (seconds < 60) return '${seconds}s ago';
    return '${seconds ~/ 60}m ago';
  }
}
