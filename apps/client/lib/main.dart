import 'package:flutter/material.dart';

import 'src/fleet_map_page.dart';

export 'src/fleet_map_page.dart' show FleetMapPage;

void main() {
  runApp(const FleetMapApp());
}

class FleetMapApp extends StatelessWidget {
  const FleetMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fleet Live',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF167D72),
          surface: const Color(0xFFF7F8F5),
        ),
        useMaterial3: true,
      ),
      home: const FleetMapPage(),
    );
  }
}
