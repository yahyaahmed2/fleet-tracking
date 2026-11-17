import '../../../../core/errors/either.dart';
import '../../../../core/errors/failure.dart';
import '../../domain/entities/fleet_geofence.dart';
import '../../domain/entities/geo_point.dart';
import '../../domain/use_cases/manage_fleet_geofences.dart';
import '../cubit/fleet_map_state.dart';

/// Owns geofence loading and CRUD state transitions for the map presentation.
class GeofenceCoordinator {
  GeofenceCoordinator(
    this._readState,
    this._emitState,
    this._isClosed,
    this._manageGeofences,
  );

  final FleetMapState Function() _readState;
  final void Function(FleetMapState) _emitState;
  final bool Function() _isClosed;
  final ManageFleetGeofences _manageGeofences;

  Future<void> loadGeofences() async {
    if (_isClosed()) return;
    _emitState(_readState().copyWith(
      isLoadingGeofences: true,
      clearGeofenceError: true,
    ));
    final result = await _manageGeofences.fetch();
    if (_isClosed()) return;
    result.fold(
      (failure) => _emitState(_readState().copyWith(
        isLoadingGeofences: false,
        geofenceError: failure.message,
      )),
      (geofences) => _emitState(_readState().copyWith(
        geofences: geofences,
        isLoadingGeofences: false,
        clearGeofenceError: true,
      )),
    );
  }

  Future<bool> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => createGeofence(FleetGeofence(
    name: name,
    shape: GeofenceShape.circle,
    center: center,
    radiusMeters: radiusMeters,
  ));

  Future<bool> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => createGeofence(FleetGeofence(
    name: name,
    shape: GeofenceShape.polygon,
    vertices: vertices,
  ));

  Future<bool> createGeofence(FleetGeofence geofence) => _runMutation(() async {
    final result = await _manageGeofences.create(geofence);
    return result.map((created) => _emitState(_readState().copyWith(
      geofences: [created, ..._readState().geofences],
    )));
  });

  Future<bool> updateGeofence(FleetGeofence geofence, {String? name, bool? active}) =>
      _runMutation(() async {
        final id = geofence.id;
        if (id == null) return Left(ValidationFailure('Cannot update an unsaved geofence.'));
        final result = await _manageGeofences.update(id, name: name, active: active);
        return result.map((updated) => _emitState(_readState().copyWith(
          geofences: _replaceGeofence(updated),
        )));
      });

  Future<bool> assignGeofenceDevices(FleetGeofence geofence, List<String> deviceIds) =>
      _runMutation(() async {
        final id = geofence.id;
        if (id == null) return Left(ValidationFailure('Cannot assign an unsaved geofence.'));
        final result = await _manageGeofences.assignDevices(id, deviceIds);
        return result.map((updated) => _emitState(_readState().copyWith(
          geofences: _replaceGeofence(updated),
        )));
      });

  Future<bool> deleteGeofence(FleetGeofence geofence) => _runMutation(() async {
    final id = geofence.id;
    if (id == null) return Left(ValidationFailure('Cannot delete an unsaved geofence.'));
    final result = await _manageGeofences.delete(id);
    return result.map((_) => _emitState(_readState().copyWith(
      geofences: _readState().geofences.where((item) => item.id != id).toList(),
    )));
  });

  List<FleetGeofence> _replaceGeofence(FleetGeofence replacement) => [
    for (final fence in _readState().geofences)
      if (fence.id == replacement.id) replacement else fence,
  ];

  Future<bool> _runMutation(Future<Either<Failure, void>> Function() action) async {
    if (_isClosed()) return false;
    _emitState(_readState().copyWith(isSavingGeofence: true, clearGeofenceError: true));
    final result = await action();
    if (_isClosed()) return false;
    return result.fold(
      (failure) {
        _emitState(_readState().copyWith(isSavingGeofence: false, geofenceError: failure.message));
        return false;
      },
      (_) {
        _emitState(_readState().copyWith(isSavingGeofence: false, clearGeofenceError: true));
        return true;
      },
    );
  }
}
