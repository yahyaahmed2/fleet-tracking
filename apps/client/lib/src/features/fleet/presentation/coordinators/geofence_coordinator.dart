import 'package:client/src/core/errors/either.dart';
import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/geofences/domain/entities/fleet_geofence.dart';
import 'package:client/src/core/domain/entities/geo_point.dart';
import 'package:client/src/features/geofences/domain/use_cases/manage_fleet_geofences.dart';
import 'package:client/src/features/fleet/presentation/cubit/fleet_map_state.dart';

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
    _emitState(
      _readState().copyWith(isLoadingGeofences: true, clearGeofenceError: true),
    );
    final result = await _manageGeofences.fetch();
    if (_isClosed()) return;
    result.fold(
      (failure) => _emitState(
        _readState().copyWith(
          isLoadingGeofences: false,
          geofenceError: failure.message,
        ),
      ),
      (geofences) => _emitState(
        _readState().copyWith(
          geofences: geofences,
          isLoadingGeofences: false,
          clearGeofenceError: true,
        ),
      ),
    );
  }

  Future<Either<Failure, void>> createCircleGeofence({
    required String name,
    required GeoPoint center,
    required double radiusMeters,
  }) => createGeofence(
    FleetGeofence(
      name: name,
      shape: GeofenceShape.circle,
      center: center,
      radiusMeters: radiusMeters,
    ),
  );

  Future<Either<Failure, void>> createPolygonGeofence({
    required String name,
    required List<GeoPoint> vertices,
  }) => createGeofence(
    FleetGeofence(name: name, shape: GeofenceShape.polygon, vertices: vertices),
  );

  Future<Either<Failure, void>> createGeofence(FleetGeofence geofence) =>
      _runMutation(
        () => _manageGeofences.create(geofence),
        onSuccess: (state, created) =>
            state.copyWith(geofences: [created, ...state.geofences]),
      );

  Future<Either<Failure, void>> updateGeofence(
    FleetGeofence geofence, {
    String? name,
    bool? active,
  }) => _runMutation(
    () async {
      final id = geofence.id;
      if (id == null) {
        return Left<Failure, FleetGeofence>(
          ValidationFailure('Cannot update an unsaved geofence.'),
        );
      }
      return _manageGeofences.update(id, name: name, active: active);
    },
    onSuccess: (state, updated) =>
        state.copyWith(geofences: _replaceGeofence(updated)),
  );

  Future<Either<Failure, void>> assignGeofenceDevices(
    FleetGeofence geofence,
    List<String> deviceIds,
  ) => _runMutation(
    () async {
      final id = geofence.id;
      if (id == null) {
        return Left<Failure, FleetGeofence>(
          ValidationFailure('Cannot assign an unsaved geofence.'),
        );
      }
      return _manageGeofences.assignDevices(id, deviceIds);
    },
    onSuccess: (state, updated) =>
        state.copyWith(geofences: _replaceGeofence(updated)),
  );

  Future<Either<Failure, void>> deleteGeofence(FleetGeofence geofence) =>
      _runMutation(
        () async {
          final id = geofence.id;
          if (id == null) {
            return Left(
              ValidationFailure('Cannot delete an unsaved geofence.'),
            );
          }
          final result = await _manageGeofences.delete(id);
          return result.map((_) => true);
        },
        onSuccess: (state, _) {
          final id = geofence.id;
          return state.copyWith(
            geofences: state.geofences.where((item) => item.id != id).toList(),
          );
        },
      );

  List<FleetGeofence> _replaceGeofence(FleetGeofence replacement) => [
    for (final fence in _readState().geofences)
      if (fence.id == replacement.id) replacement else fence,
  ];

  Future<Either<Failure, void>> _runMutation<T>(
    Future<Either<Failure, T>> Function() action, {
    required FleetMapState Function(FleetMapState state, T value) onSuccess,
  }) async {
    if (_isClosed()) {
      return Left(CancelledFailure('The geofence operation was cancelled.'));
    }
    _emitState(
      _readState().copyWith(isSavingGeofence: true, clearGeofenceError: true),
    );
    final result = await action();
    if (_isClosed()) {
      return Left(CancelledFailure('The geofence operation was cancelled.'));
    }
    return result.fold(
      (failure) {
        _emitState(
          _readState().copyWith(
            isSavingGeofence: false,
            geofenceError: failure.message,
          ),
        );
        return Left(failure);
      },
      (value) {
        _emitState(
          onSuccess(
            _readState(),
            value,
          ).copyWith(isSavingGeofence: false, clearGeofenceError: true),
        );
        return const Right(null);
      },
    );
  }
}
