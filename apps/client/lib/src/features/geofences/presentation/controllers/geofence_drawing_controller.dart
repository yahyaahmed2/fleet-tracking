import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:client/src/features/geofences/presentation/models/geofence_drawing_draft.dart';

class GeofenceDrawingController extends ChangeNotifier {
  GeofenceDrawingMode? _mode;
  CircleGeofenceDraft? _circleDraft;
  String? _polygonDraftName;
  final List<LatLng> _polygonDraft = [];

  GeofenceDrawingMode? get mode => _mode;
  int get polygonPointCount => _polygonDraft.length;
  List<LatLng> get polygonPoints => List.unmodifiable(_polygonDraft);

  void startCircle(CircleGeofenceDraft draft) {
    _mode = GeofenceDrawingMode.circle;
    _circleDraft = draft;
    _polygonDraftName = null;
    _polygonDraft.clear();
    notifyListeners();
  }

  void startPolygon(String name) {
    _mode = GeofenceDrawingMode.polygon;
    _circleDraft = null;
    _polygonDraftName = name;
    _polygonDraft.clear();
    notifyListeners();
  }

  CircleGeofenceDraft? placeCircle() {
    if (_mode != GeofenceDrawingMode.circle) return null;
    final draft = _circleDraft;
    _clear();
    return draft;
  }

  void addPolygonPoint(LatLng point) {
    if (_mode != GeofenceDrawingMode.polygon) return;
    _polygonDraft.add(point);
    notifyListeners();
  }

  PolygonGeofenceDraft? finishPolygon() {
    if (_mode != GeofenceDrawingMode.polygon || _polygonDraft.length < 3) {
      return null;
    }
    final name = _polygonDraftName;
    final draft = name == null
        ? null
        : PolygonGeofenceDraft(name: name, points: _polygonDraft);
    _clear();
    return draft;
  }

  void undo() {
    if (_mode != GeofenceDrawingMode.polygon || _polygonDraft.isEmpty) return;
    _polygonDraft.removeLast();
    notifyListeners();
  }

  void cancel() => _clear();

  void _clear() {
    _mode = null;
    _circleDraft = null;
    _polygonDraftName = null;
    _polygonDraft.clear();
    notifyListeners();
  }
}
