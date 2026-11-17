class TrackerRequestFailure implements Exception {
  const TrackerRequestFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
