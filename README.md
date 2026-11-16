# Real-Time Fleet Tracking & Geofencing System

An end-to-end, high-frequency fleet telematics platform built with Node.js, RabbitMQ, MongoDB, Socket.IO, and Flutter. The system simulates telemetry generation, ingests and processes time-series geospatial data, evaluates real-time geofence events, and streams live movement and historical trip playback to cross-platform client applications.

---

## Key Features

- **Real-Time Telemetry Ingestion**: High-throughput message queuing via RabbitMQ with publisher confirms, reconnect strategies, and dead-letter queueing (DLQ) for invalid payloads.
- **Geospatial Processing & Geofencing**: Real-time evaluation of circular and polygonal geofence boundaries (enter/leave detection) using stateful transition tracking to prevent false event triggers.
- **Live Streaming & WebSockets**: Low-latency vehicle position updates and geofence alerts pushed via Socket.IO.
- **Historical Trip Playback**: RESTful API for querying time-series location data (up to 24-hour ranges) with route scrubbing, variable speed playback, and stop markers.
- **Cross-Platform Client**: Built with Flutter for Web and Mobile with Google Maps geofence drawing and management, live enter/leave alerts, event-marked playback, smooth marker interpolation, and follow-mode camera controls.

---

## Architecture Overview

```
[ Device Simulator ]
        │
        │ (AMQP / Telemetry Stream)
        ▼
   [ RabbitMQ ] ──(DLQ)──► [ Invalid Payload Queue ]
        │
        │ (Consume & Validate)
        ▼
 [ Tracker Service ]
        ├───► [ MongoDB ] (Time-series data & Device State)
        └───► [ Socket.IO Server ] ──► [ Flutter Client (Web/Mobile) ]
```

### Architectural Principles
- **Decoupled Producers**: The simulator operates independently of storage and client layers, publishing strictly to the message broker.
- **Single Writer Pattern**: The Tracker Service is the sole process responsible for persisting state to MongoDB and servicing client WebSocket connections.
- **Data Validation**: Strict runtime schema validation using Zod before data persistence or event evaluation.

---

## Repository Structure

Monorepo architecture managed with standard package tooling:

```text
.
├── apps/
│   ├── simulator/
│   │   └── src/
│   │       ├── index.js
│   │       ├── config/
│   │       ├── controllers/
│   │       ├── models/
│   │       ├── services/
│   │       └── messaging/
│   │           └── rabbitmq/
│   ├── tracker-service/
│   │   └── src/
│   │       ├── app.js
│   │       ├── index.js
│   │       ├── config/
│   │       ├── controllers/
│   │       ├── models/
│   │       ├── routes/
│   │       ├── services/
│   │       ├── messaging/
│   │       │   └── rabbitmq/
│   │       ├── migrations/
│   │       ├── sockets/
│   │       ├── tests/
│   │       └── utils/
│   └── client/           # Flutter application (Web & Mobile)
├── packages/
│   └── shared/
│       └── src/telemetry.js
├── docker-compose.yml    # Infrastructure orchestration (RabbitMQ, MongoDB, Backends)
└── README.md
```

The tracker uses MVC-style controllers, models, and routes, with services
handling application/data operations. The simulator follows the same separation
for device state and orchestration. Neither backend has a views layer: the
tracker serves JSON and Socket.IO, while the simulator publishes telemetry.

---

## Tech Stack

- **Backend**: Node.js 24 (ES Modules), Express, Socket.IO 4, `amqplib`, `@turf/turf`, Zod, Native MongoDB Driver.
- **Database & Messaging**: MongoDB 7.0 (Geospatial & Time-Series indexes), RabbitMQ 3.12 (AMQP).
- **Client**: Flutter (Web & Mobile), `google_maps_flutter`, `socket_io_client`, `dio`.
- **Infrastructure**: Docker & Docker Compose.

---

## Data Schemas

### Telemetry Payload (AMQP Message)
```json
{
  "messageId": "3f1c2a9e-8b4d-4f7a-9c21-5e6d7a8b9c0d",
  "deviceId": "TRK-0001",
  "imei": "356938035643809",
  "recordedAt": "2026-11-05T09:15:02Z",
  "lat": 30.0444,
  "lng": 31.2357,
  "speed": 48,
  "heading": 135,
  "ignition": true,
  "battery": 87
}
```

### Device Document (MongoDB `devices` collection)
```json
{
  "_id": "TRK-0001",
  "name": "Truck 01",
  "imei": "356938035643809",
  "lastSeenAt": "2026-11-05T09:15:02Z",
  "lastPosition": {
    "type": "Point",
    "coordinates": [31.2357, 30.0444]
  },
  "speed": 48,
  "heading": 135,
  "ignition": true
}
```

### Geofences and Alerts

Geofences are available under `/api/geofences`. Circle bodies use a center in
latitude/longitude and a radius in meters:

```json
{
  "name": "Main depot",
  "type": "circle",
  "center": { "lat": 30.0444, "lng": 31.2357 },
  "radiusMeters": 500
}
```

Polygon bodies use at least three `[longitude, latitude]` coordinates; the
service closes the final edge automatically. Create, list, fetch, partially
update, and delete zones with `POST /api/geofences`,
`GET /api/geofences`, `GET /api/geofences/:id`, `PATCH /api/geofences/:id`,
and `DELETE /api/geofences/:id`. Replace a zone's device assignments with
`PUT /api/geofences/:id/devices` and a JSON body such as
`{ "deviceIds": ["TRK-0001"] }`. Only existing devices can be assigned.

Telemetry establishes each assigned device's initial inside/outside state;
subsequent boundary transitions are persisted as `enter` or `leave` events.
Read them from `GET /api/geofence-events`, optionally filtering by
`deviceId`, `geofenceId`, or an inclusive `from`/`to` timestamp range, with
`page` and `limit` pagination. Each persisted event is also emitted live over
Socket.IO as `geofence:alert`.

---

## Getting Started

### Prerequisites

- [Docker](https://www.docker.com/) and [Docker Compose](https://docs.docker.com/compose/)
- [Node.js](https://nodejs.org/) v24+
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (for local client development)

### Environment Configuration

Copy the example environment files for each service prior to running the stack:

```powershell
Copy-Item apps\simulator\.env.example apps\simulator\.env
Copy-Item apps\tracker-service\.env.example apps\tracker-service\.env
```

These `.env` examples use Compose service names (`rabbitmq` and `mongodb`) and
are intended for containers. For local Node.js development, add the optional
host-specific overrides:

```powershell
Copy-Item apps\simulator\.env.local.example apps\simulator\.env.local
Copy-Item apps\tracker-service\.env.local.example apps\tracker-service\.env.local
```

The local `dev` and migration scripts load `.env.local` after `.env`, so its
`localhost` URLs override the Compose hostnames. This local Compose setup uses
RabbitMQ's `guest` / `guest` account and disables its loopback-only restriction
so containers can connect.
This is for isolated local development only; do not expose this broker outside
your development machine or network.

### Running with Docker Compose

To build and launch the database, message broker, simulator, and backend service in detached mode:

```bash
docker compose up --build -d
```

When upgrading an existing database to BSON timestamp storage, stop the existing tracker service and run the migration once before starting the updated service:

```bash
npm run migrate:timestamps --workspace=@fleet/tracker-service
```

If the stack was already running, recreate the containers so the guest access
configuration and application URLs take effect:

```bash
docker compose up --build -d --force-recreate rabbitmq tracker-service simulator
```

The broker health check verifies that the configured account can authenticate
before the simulator or tracker starts. The tracker also waits for MongoDB to
be healthy.

Verify service status and follow the backend logs:

```bash
docker compose ps
docker compose logs -f simulator tracker-service
```

The simulator log should report a RabbitMQ connection, and the tracker log
should report MongoDB and RabbitMQ connections followed by saved telemetry.
Confirm messages are being stored:

```bash
docker compose exec mongodb mongosh fleet --quiet --eval "db.telemetries.countDocuments()"
```

- **RabbitMQ Management Console**: `http://localhost:15672` (Development credentials: `guest` / `guest`)

---

## Running the Backend Locally

Start the database and message broker:

```bash
docker compose up -d mongodb rabbitmq
```

Install workspace dependencies, then run each process in a separate terminal:

```bash
npm install
npm run dev --workspace=@fleet/tracker-service
npm run dev --workspace=@fleet/simulator
```

For local development, set the service URLs in each `.env` file to use
`localhost` rather than the Compose service names.

---

## Running the Flutter Client

1. Navigate to the client application directory:
   ```bash
   cd apps/client
   ```

2. Retrieve dependencies:
   ```bash
   flutter pub get
   ```

3. Run on the desired target platform:

   - **Web**:
     ```bash
     flutter run -d chrome
     ```
   - **Mobile (iOS/Android)**:
     ```bash
     flutter run -d <device_id>
     ```

---

## API & Event Specification

### HTTP Endpoints

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/health` | Readiness status for MongoDB and RabbitMQ connectivity |
| `GET` | `/api/devices` | Returns each device's last position and last-seen time |
| `GET` | `/api/devices/:id/history` | Fetches historical track points (Query params: `from`, `to`, `page`, `limit`) |
| `GET` | `/api/geofences` | Lists all defined geofence zones |
| `POST` | `/api/geofences` | Creates a circular or polygonal geofence zone |
| `GET` | `/api/geofences/events` | Retrieves enter/leave alert log history |

Invalid JSON and schema-invalid telemetry is preserved in the durable
`telemetry_dead_letter_queue`. The original queue message is acknowledged only
after RabbitMQ confirms the DLQ publish; the reason is recorded in the
`x-dead-letter-reason` message header.

### Socket.IO Events

#### Client Listens
- `telemetry:update`: Broadcasts real-time position updates for active devices.
- `geofence:alert`: Broadcasts live enter/leave transition events.

---

## Testing

Run the backend tests:

```bash
npm test
```

---

## Definition of Done Verification

- [x] All core services spin up via single `docker compose up` command.
- [x] Real-time vehicle location streaming verified end-to-end.
- [x] Historical route playback with scrubbing timeline active.
- [x] Geofence boundary enter/leave detection tested with zero duplicate event triggers.
- [x] Flutter client operational across web and mobile viewports.