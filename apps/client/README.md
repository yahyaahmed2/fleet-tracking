# Fleet Tracking client

Flutter client for the live fleet map, trip playback, and geofence management.

## Run

From this directory:

```sh
flutter pub get
flutter run -d chrome
```

For a mobile emulator, run `flutter devices` and pass its device ID to
`flutter run -d <device-id>`. The tracker service must be running and reachable
from the target device.

The default API and Socket.IO URL is `http://127.0.0.1:3000`, except on the
Android emulator where it is `http://10.0.2.2:3000`. Set URLs at build/run time
for a phone, another host, or a deployed app:

```sh
flutter run -d chrome \
  --dart-define=TRACKER_API_URL=http://<tracker-host>:3000 \
  --dart-define=TRACKER_SOCKET_URL=http://<tracker-host>:3000
```

For Flutter Web, configure the tracker service's `API_CORS_ORIGIN` to allow the
origin serving the client. The web map and Google Maps JavaScript API loader
are disabled for now; Android and iOS still require platform-specific API keys.

## Code layout

```text
lib/src/
  app/       App composition and dependency injection
  core/      App-wide configuration, HTTP client defaults, and theme
  features/
    fleet/   Fleet data sources, models, repositories, domain actions,
             state, map screen, and fleet-specific widgets
```

`core` is for concerns shared by app features. Fleet API and Socket.IO
contracts, fleet entities, and map behavior stay within `features/fleet`.
`app/di` wires those feature implementations together with the shared runtime
configuration and HTTP client.
