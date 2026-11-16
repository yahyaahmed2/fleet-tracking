import 'package:flutter/foundation.dart';

/// Runtime endpoints shared by the app's feature modules.
class AppConfig {
  const AppConfig({required this.apiUrl, required this.socketUrl});

  factory AppConfig.fromEnvironment() {
    const apiOverride = String.fromEnvironment('TRACKER_API_URL');
    const socketOverride = String.fromEnvironment('TRACKER_SOCKET_URL');

    final defaultApiUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://127.0.0.1:3000';
    final apiUrl = apiOverride.isNotEmpty ? apiOverride : defaultApiUrl;
    return AppConfig(
      apiUrl: apiUrl,
      socketUrl: socketOverride.isNotEmpty ? socketOverride : apiUrl,
    );
  }

  final String apiUrl;
  final String socketUrl;
}
