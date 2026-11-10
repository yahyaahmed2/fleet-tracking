# client

A new Flutter project.

The tracker API and socket default to `http://10.0.2.2:3000` on the Android
emulator and `http://127.0.0.1:3000` elsewhere. Override the API base URL with
`--dart-define=TRACKER_API_URL=http://<tracker-host>:3000`; set
`TRACKER_SOCKET_URL` separately if the socket uses a different host. For Flutter
Web, configure the tracker service's `API_CORS_ORIGIN` to allow the app origin.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
