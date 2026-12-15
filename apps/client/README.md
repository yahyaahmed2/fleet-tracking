# Fleet Tracking client

Flutter client for the live fleet map, trip playback, and geofence management.

## Run

From this directory:

```sh
flutter pub get
flutter run -d chrome
```

For a mobile emulator, run `flutter devices` and pass its device ID to
`flutter run -d <device-id>`. The API gateway must be reachable from the target
device; Tracker is reached through the gateway.

The default API and Socket.IO URL is `http://127.0.0.1:3000`, except on the
Android emulator where it is `http://10.0.2.2:3000`. Set URLs at build/run time
for a phone, another host, or a deployed app. Both endpoints should use the
API gateway:

```sh
flutter run -d chrome \
  --dart-define=TRACKER_API_URL=http://<api-host>:3000 \
  --dart-define=TRACKER_SOCKET_URL=http://<api-host>:3000
```

For Flutter Web, configure the tracker service's `API_CORS_ORIGIN` and
`SOCKET_CORS_ORIGIN` to allow the origin serving the client. The web map uses
the Google Maps JavaScript API key configured in `web/index.html`; restrict that
key to the Maps JavaScript API and your allowed HTTP referrers. Android and iOS
require platform-specific API keys.

## Code layout

```text
lib/src/
  app/       App composition and dependency injection
  core/      Shared configuration, HTTP client defaults, errors, and GeoPoint
  features/
    devices/     Device API, entities, use cases, and device workspace
    tracking/    Live telemetry, tracker socket, and marker presentation
    history/     History API, playback actions, and playback presentation
    geofences/   Geofence API, entities, drawing, and management UI
    admin_users/ User administration API, models, and workspace
    roles/       Role administration API, models, and workspace
    fleet/       FleetMapPage/FleetMapCubit and map composition adapters
```

Feature modules own their `data`, `domain`, and `presentation` code where
applicable. `core` contains shared concerns such as `GeoPoint`, the common
tracker error mapper, runtime configuration, and HTTP client defaults.
Device, history, and geofence REST data sources and repositories are scoped to
their respective modules; tracking owns the Socket.IO telemetry contract.
`fleet` is the integration layer: its map page, cubit, and map-specific
coordinators combine feature use cases and presentation components.
`app/di` constructs the feature-specific repositories and injects them into
that map composition.
