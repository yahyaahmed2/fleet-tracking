import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'src/app/app.dart';

export 'src/features/fleet/presentation/pages/fleet_map_page.dart'
    show FleetMapPage;

void main() {
  if (kIsWeb) usePathUrlStrategy();
  runApp(const FleetApp());
}
