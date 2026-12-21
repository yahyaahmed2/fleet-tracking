import 'package:client/src/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the API URL for Socket.IO by default', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final config = AppConfig.fromEnvironment();

    expect(config.apiUrl, 'http://10.0.2.2:3000');
    expect(config.socketUrl, config.apiUrl);
  });
}
