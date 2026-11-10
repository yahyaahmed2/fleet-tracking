import 'package:flutter/foundation.dart';

const String _configuredApiUrl = String.fromEnvironment('TRACKER_API_URL');
const String _configuredSocketUrl = String.fromEnvironment(
  'TRACKER_SOCKET_URL',
);

String get trackerApiUrl {
  if (_configuredApiUrl.isNotEmpty) return _configuredApiUrl;
  return defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:3000'
      : 'http://127.0.0.1:3000';
}

String get trackerSocketUrl {
  if (_configuredSocketUrl.isNotEmpty) return _configuredSocketUrl;
  return trackerApiUrl;
}
