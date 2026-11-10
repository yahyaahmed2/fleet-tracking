import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../tracker_api.dart';
import 'models/vehicle_telemetry.dart';
import 'tracker_config.dart';
import 'widgets/fleet_panel.dart';
import 'widgets/follow_control.dart';
import 'widgets/map_header.dart';

class FleetMapPage extends StatefulWidget {
  const FleetMapPage({super.key, this.api, this.enableSocket = true});

  final TrackerApi? api;
  final bool enableSocket;

  @override
  State<FleetMapPage> createState() => _FleetMapPageState();
}

class _FleetMapPageState extends State<FleetMapPage> {
  static const LatLng _cairo = LatLng(30.0444, 31.2357);
  static const Duration _markerAnimationDuration = Duration(milliseconds: 800);

  final Map<String, VehicleTelemetry> _vehicles = {};
  final Map<String, LatLng> _markerPositions = {};
  final Map<String, _MarkerTransition> _markerTransitions = {};
  List<FleetHistoryPoint> _historyPoints = [];
  final TextEditingController _searchController = TextEditingController();
  late final TrackerApi _api;
  socket_io.Socket? _socket;
  GoogleMapController? _mapController;
  Timer? _markerAnimationTimer;
  String _connectionStatus = 'Connecting';
  DateTime? _lastUpdate;
  String? _selectedDeviceId;
  String? _followDeviceId;
  String _searchQuery = '';
  bool _isLoadingDevices = true;
  String? _deviceLoadError;

  String get _socketUrl => trackerSocketUrl;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DioTrackerApi(baseUrl: trackerApiUrl);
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
            () => VehicleTelemetry(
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

    final vehicle = VehicleTelemetry(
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
    final currentPosition =
        _markerPositions[deviceId] ?? _vehicles[deviceId]?.position;
    setState(() {
      _vehicles[deviceId] = vehicle;
      if (currentPosition == null) {
        _markerPositions[deviceId] = vehicle.position;
      } else {
        _markerTransitions[deviceId] = _MarkerTransition(
          from: currentPosition,
          to: vehicle.position,
          startedAt: DateTime.now(),
        );
      }
      _lastUpdate = DateTime.now();
    });
    if (currentPosition != null) _startMarkerAnimation();
    if (deviceId == _followDeviceId) {
      unawaited(_moveCameraTo(vehicle.position));
    }
  }

  void _startMarkerAnimation() {
    _markerAnimationTimer ??= Timer.periodic(const Duration(milliseconds: 16), (
      _,
    ) {
      final now = DateTime.now();
      final completedTransitions = <String>[];
      for (final entry in _markerTransitions.entries) {
        final transition = entry.value;
        final progress =
            (now.difference(transition.startedAt).inMicroseconds /
                    _markerAnimationDuration.inMicroseconds)
                .clamp(0.0, 1.0);
        _markerPositions[entry.key] = LatLng(
          transition.from.latitude +
              (transition.to.latitude - transition.from.latitude) * progress,
          transition.from.longitude +
              (transition.to.longitude - transition.from.longitude) * progress,
        );
        if (progress == 1) completedTransitions.add(entry.key);
      }
      for (final deviceId in completedTransitions) {
        _markerTransitions.remove(deviceId);
      }
      if (!mounted) return;
      setState(() {});
      if (_markerTransitions.isEmpty) {
        _markerAnimationTimer?.cancel();
        _markerAnimationTimer = null;
      }
    });
  }

  Set<Marker> get _markers => {
    ..._filteredVehicles.map((vehicle) {
      return Marker(
        markerId: MarkerId(vehicle.deviceId),
        position: _markerPositions[vehicle.deviceId] ?? vehicle.position,
        icon: BitmapDescriptor.defaultMarker,
        infoWindow: InfoWindow(
          title: vehicle.name ?? vehicle.deviceId,
          snippet: vehicle.speed == null
              ? vehicle.deviceId
              : '${vehicle.speed!.toStringAsFixed(0)} km/h | Heading: ${vehicle.heading!.toInt()}°',
        ),
        onTap: () => unawaited(_loadHistory(vehicle)),
      );
    }),
    ..._historyMarkers,
  };

  Set<Marker> get _historyMarkers {
    if (_historyPoints.isEmpty) return {};
    final first = _historyPoints.first;
    final last = _historyPoints.last;
    return {
      Marker(
        markerId: const MarkerId('history-start'),
        position: LatLng(first.latitude, first.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: const InfoWindow(title: 'Route start'),
      ),
      Marker(
        markerId: const MarkerId('history-end'),
        position: LatLng(last.latitude, last.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(title: 'Route end'),
      ),
    };
  }

  Set<Polyline> get _polylines {
    if (_historyPoints.length < 2) return {};
    return {
      Polyline(
        polylineId: const PolylineId('vehicle-history'),
        points: _historyPoints
            .map((point) => LatLng(point.latitude, point.longitude))
            .toList(),
        color: const Color(0xFF167D72),
        width: 5,
      ),
    };
  }

  List<VehicleTelemetry> get _filteredVehicles {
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

  Future<void> _focusVehicle(VehicleTelemetry vehicle) async {
    setState(() {
      _selectedDeviceId = vehicle.deviceId;
      _followDeviceId = vehicle.deviceId;
    });
    unawaited(_loadHistory(vehicle));
    await _moveCameraTo(vehicle.position, zoom: 15);
  }

  Future<void> _loadHistory(VehicleTelemetry vehicle) async {
    final deviceId = vehicle.deviceId;
    setState(() {
      _selectedDeviceId = deviceId;
      _historyPoints = [];
    });

    final to = DateTime.now();
    try {
      final points = await _api.fetchHistory(
        deviceId,
        from: to.subtract(const Duration(hours: 24)),
        to: to,
      );
      if (!mounted || _selectedDeviceId != deviceId) return;
      setState(() => _historyPoints = points);
    } catch (_) {
      if (!mounted || _selectedDeviceId != deviceId) return;
      setState(() => _historyPoints = []);
    }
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
    _markerAnimationTimer?.cancel();
    _socket?.dispose();
    _mapController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final followedVehicle = _vehicles[_followDeviceId];
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: _cairo,
              zoom: 12.5,
            ),
            markers: _markers,
            polylines: _polylines,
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
              child: MapHeader(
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
              child: FleetPanel(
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
            FollowControl(
              vehicleName: followedVehicle?.name ?? _followDeviceId!,
              onStop: _stopFollowing,
            ),
        ],
      ),
    );
  }
}

class _MarkerTransition {
  const _MarkerTransition({
    required this.from,
    required this.to,
    required this.startedAt,
  });

  final LatLng from;
  final LatLng to;
  final DateTime startedAt;
}
