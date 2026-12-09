import 'package:equatable/equatable.dart';

class FleetHistoryPoint extends Equatable {
  const FleetHistoryPoint({
    required this.latitude,
    required this.longitude,
    this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final DateTime? recordedAt;

  @override
  List<Object?> get props => [latitude, longitude, recordedAt];
}
