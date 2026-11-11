import 'package:equatable/equatable.dart';

class FleetHistoryPoint extends Equatable {
  const FleetHistoryPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  @override
  List<Object> get props => [latitude, longitude];
}
