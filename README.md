# Fleet Tracking — Live Map, Playback & Geofences

A local fleet tracking prototype with a Node.js API gateway, user service, tracker service, chat service, telemetry simulator, RabbitMQ, MongoDB, Redis, Socket.IO, and a Flutter client. The API gateway routes authentication, account, role, geofence, and chat requests to their services and device/history requests to Tracker. Tracker validates and stores telemetry, then sends live updates to the API service over Socket.IO for delivery to authorized Flutter clients.

---

## Key Features

- **Telemetry simulation and ingestion**: Five configured vehicles follow OSRM road routes when available (straight-line fallback), with smooth speed changes and occasional stops. The simulator publishes to RabbitMQ every two seconds using publisher confirms and retries broker connections. The tracker validates messages, drops duplicate message IDs, stores telemetry and device state, and sends invalid payloads to a dead-letter queue.
- **Geospatial Processing & Geofencing**: Real-time evaluation of circular and polygonal geofence boundaries (enter/leave detection) using stateful transition tracking to prevent false event triggers.
- **Live Streaming & WebSockets**: Low-latency vehicle position updates and geofence alerts pushed via Socket.IO.
- **Device list cache**: Redis briefly caches `/api/devices` responses per access scope; MongoDB remains authoritative and is used whenever Redis is unavailable.
- **Redis-backed API coordination**: The API briefly caches validated access contexts, and Redis backs the API Socket.IO adapter across instances. The simulator caches Tracker's device snapshot for recovery if a scheduled sync fails.
- **Historical trip playback**: REST API returns a device's points for ranges within a rolling 90-day retention window, with pagination. MongoDB expires older telemetry automatically. The client draws the route and supports play, pause, speed changes, and timeline scrubbing. Long-stop markers are not implemented.
- **Flutter client**: One Flutter codebase for web and mobile, with live map markers, device search, follow mode, connection status, geofence drawing and management, and live enter/leave alerts. Cross-platform operation still needs verification in the target environment.
- **JWT authentication and fleet ownership**: Users sign up and log in with email/password. Password hashes and vehicle ownership are stored in MongoDB; REST and Socket.IO access require a signed JWT. An optional one-time invitation code grants access to specific existing vehicles.

---

## Architecture Overview

```
[ Flutter Client ] ── HTTP / Socket.IO ──► [ API Service :3000 ]
                                            │       ▲       │
                          user/chat APIs ───┤       │       ├── fleet APIs
                                            ▼       │       ▼
                                    [ User :3002 ]  │ [ Tracker :3001 ]
                                            │       │       │
                                            └───┬───┘       │
                                                ▼           ▼
                                           [ MongoDB ]   [ Redis ]
[ API ] ── chat HTTP requests ──► [ Chat Service :3100 ]
[ Flutter ] ── chat Socket.IO ──► [ API ] ── save message ──► [ Chat Service ]
[ Tracker ] ── internal Socket.IO ──► [ API ]

[ Simulator ] ── telemetry ──► [ RabbitMQ ] ── telemetry ──► [ Tracker ]
[ Simulator ] ◄── command ──── [ RabbitMQ ] ◄── command ───── [ Tracker ]
[ Simulator ] ◄──── device list (HTTP, every minute) ───────── [ Tracker ]
```

### Architectural Principles
- **Decoupled Producers**: The simulator operates independently of storage and client layers, publishing strictly to the message broker.
- **Tracker owns device and telemetry writes**: Tracker consumes telemetry, updates device state, and stores history and geofence transitions. User owns user-facing geofence configuration and authorization.
- **API owns client sockets**: Tracker connects to the API service and publishes telemetry and geofence events. Flutter keeps one authenticated Socket.IO connection per signed-in session and routes telemetry, geofence, and chat events into feature-specific streams. The API authenticates Flutter sockets through User and relays events only to clients with device access.
- **API owns chat sockets and broadcasts**: The API authenticates client sockets, checks chat membership through Chat Service, asks Chat Service to save socket messages, then broadcasts saved messages to that chat room. Chat Service owns chat data and message persistence, not client sockets.
- **Redis responsibilities**: API Redis stores short-lived access lookups and shares Socket.IO rooms between API instances. Simulator Redis keeps a short-lived Tracker device snapshot. Tracker also uses Redis for its device-list cache.
- **Simulator device synchronization**: The simulator fetches device IDs and IMEIs from Tracker's authenticated internal endpoint every minute. Tracker owns device records; the simulator only maintains runtime simulation state and configured routes.
- **Data Validation**: Strict runtime schema validation using Zod before data persistence or event evaluation.

---

## Repository Structure

Monorepo architecture managed with standard package tooling:

```text
.
├── apps/
│   ├── api/              # HTTP gateway and client Socket.IO server
│   ├── user-service/     # Authentication, account, role, and geofence endpoints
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
│       └── src/{telemetry,auth-token}.js
├── docker-compose.yml    # Infrastructure orchestration (RabbitMQ, MongoDB, Backends)
└── README.md
```

The User service owns authentication, account, role, and geofence endpoints.
The API gateway asks it for authorization and device access before proxying
requests to Tracker and when authenticating client sockets. Tracker manages
device and telemetry data without user or role middleware and publishes updates
to the API service over its internal Socket.IO connection.

---

## Tech Stack

- **Backend**: Node.js 24 (ES Modules), Express, Socket.IO 4, `amqplib`, `node-schedule`, Zod, Mongoose.
- **Database, Cache & Messaging**: MongoDB 7.0, Redis 7, and RabbitMQ (AMQP).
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

## Current status and verification

The repository contains implementations of the simulator, tracker HTTP and Socket.IO services, and the Flutter client. The backend test suite currently has 18 passing tests (`npm test`): telemetry message handling and validation, history parameter/query helpers, geofence shape validation, and circle/polygon geometry.

The checked-in tests do not exercise a live Docker Compose stack, Flutter on web or mobile, MongoDB integration, or stateful geofence enter/leave transitions end to end. No demo artifact is included. Treat these as unverified until run and demonstrated in the target environment. Playback currently marks geofence enter/leave events on the map; long-stop markers are not implemented. Stretch rules (active hours, dwell time, and zone speed limits) are not implemented.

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

`TRACKER_API_SOCKET_TOKEN` can be set to a separate private service token in
`apps\tracker-service\.env`; when empty, the API and Tracker reuse
`SIMULATOR_SERVICE_TOKEN` for their internal Socket.IO connection.

These `.env` examples use Compose service names (`rabbitmq` and `mongodb`) and
are intended for containers. For local Node.js development, add the optional
host-specific overrides:

```powershell
Copy-Item apps\simulator\.env.local.example apps\simulator\.env.local
Copy-Item apps\tracker-service\.env.local.example apps\tracker-service\.env.local
```

Set `JWT_SECRET` in the tracker environment to a private random value of at
least 32 bytes. For example, generate one with
`node -e "console.log(require('node:crypto').randomBytes(48).toString('base64url'))"`.
Do not use the example placeholder in a deployed environment.

Set `SIMULATOR_SERVICE_TOKEN` to a separate private random value of at least
32 characters, using the same value in the tracker and simulator environment
files (including `.env.local` overrides when used). Tracker uses it to protect
the internal device-list endpoint that the simulator polls once per minute.
Generate it with the same random-byte command shown above, but use a different
value from `JWT_SECRET`.

To grant a new account access to existing devices, configure
`DEVICE_INVITES` as a JSON object mapping private, one-time codes to device
IDs, for example:

```dotenv
DEVICE_INVITES={"fleet-invite-a-long-random-code":["TRK-0001","TRK-0002","TRK-0003","TRK-0004","TRK-0005"]}
```

Give the code to its intended user. It can be redeemed once at signup; the
code's hash and the resulting account/device ownership are persisted in
MongoDB. Signup without an invitation remains available, but does not reveal
existing vehicles. Newly simulated vehicles belong to the authenticated user
who created them.

The five demo vehicle IDs are `TRK-0001` through `TRK-0005`; use all five IDs
in the invitation's array if the account should see the complete demo fleet.

The local `dev` and migration scripts load `.env.local` after `.env`, so its
`localhost` URLs override the Compose hostnames. Redis-backed caches are
best-effort: Tracker reads device lists from MongoDB and Simulator syncs
directly from Tracker when Redis is unavailable. The API falls back to local
Socket.IO rooms and uncached User Service checks if Redis is unavailable.
This local Compose setup uses
RabbitMQ's `guest` / `guest` account and disables its loopback-only restriction
so containers can connect.
This is for isolated local development only; do not expose this broker outside
your development machine or network.

### Running backend and infrastructure with Docker Compose

Compose starts MongoDB, RabbitMQ, Redis, the API gateway, tracker service, the
internal chat service, and simulator. The gateway is exposed on port 3000 and
hosts client Socket.IO connections while forwarding HTTP requests to backend
services. Tracker is not published directly to the host. Chat reuses the tracker
environment file so both services verify the same JWT secret; simulator polls
Tracker over the internal Docker network every minute. Chat is reachable by Tracker at
`http://chat:3100` and is not published directly to the host. The Flutter client
is run separately. Copy the service environment files first, then start the stack:

```bash
docker compose up --build -d
```

The README setup commands assume this is run from the repository root. The services depend on OSRM for road routing when available; if it cannot be reached, the simulator uses a straight-line route.

When upgrading an existing database to BSON timestamp storage, stop the existing tracker service and run the migration once before starting the updated service:

```bash
npm run migrate:timestamps --workspace=@fleet/tracker-service
```

If the stack was already running, recreate the containers so the guest access
configuration and application URLs take effect:

```bash
docker compose up --build -d --force-recreate rabbitmq chat tracker-service api simulator
```

The broker health check verifies that the configured account can authenticate
before the simulator or tracker starts. The tracker also waits for MongoDB to
be healthy. Redis is required by Compose startup for the API socket adapter and
Simulator cache; Tracker can still serve device lists from MongoDB if its Redis
cache disconnects. Tracker device-list cache entries expire after two seconds.

Verify service status and follow the backend logs:

```bash
docker compose ps
docker compose logs -f api tracker-service simulator chat
```

The simulator log should report a RabbitMQ connection and telemetry publishing; the tracker log should report MongoDB and RabbitMQ connections and saved telemetry.
Confirm messages are being stored:

```bash
docker compose exec mongodb mongosh fleet --quiet --eval "db.telemetries.countDocuments()"
```

- **RabbitMQ Management Console**: `http://localhost:15672` (Development credentials: `guest` / `guest`)

---

## Running the Backend Locally

Start the databases and message broker:

```bash
docker compose up -d mongodb rabbitmq redis
```

Install workspace dependencies, then run each process in a separate terminal:

```bash
npm install
npm run dev --workspace=@fleet/tracker-service
npm run dev --workspace=@fleet/api
npm run dev --workspace=@fleet/simulator
```

For local development, set `PORT=3001` in the tracker `.env.local`. Set the
same `SIMULATOR_SERVICE_TOKEN` in both the tracker and simulator `.env.local`
files. The API gateway defaults to `http://localhost:3001` for its tracker
upstream, and the simulator defaults to the same Tracker URL. Keep the
tracker's other service URLs set to `localhost` rather than Compose service
names.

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

   The client is not a Compose service. HTTP and Socket.IO both use the API gateway on port 3000. Defaults use `127.0.0.1` for web and most targets and `10.0.2.2` on an Android emulator. For a physical phone, use the host computer's reachable LAN address. Tracker must allow the web app origin through `API_CORS_ORIGIN` and `SOCKET_CORS_ORIGIN`.

   The Google Maps view and JavaScript API loader are disabled on web for now. Android and iOS still require their platform-specific Maps API keys. Do not commit production keys.

   - **Web**:
     ```bash
     flutter run -d chrome \
       --dart-define=TRACKER_API_URL=http://127.0.0.1:3000 \
       --dart-define=TRACKER_SOCKET_URL=http://127.0.0.1:3000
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
| `POST` | `/api/auth/signup` | Create an account; optional JSON `invitationCode` grants access to configured devices |
| `POST` | `/api/auth/login` | Exchange email/password for a JWT access token |
| `GET` | `/api/chat/participants?query=` | Search other users by email prefix |
| `POST` | `/api/chats` | Create or retrieve a direct chat through the chat service (`participantId`) |
| `GET` | `/api/chats/:chatId/messages` | Read paginated chat history through the chat service (`page`, `limit`) |
| `POST` | `/api/chats/:chatId/messages` | Send a message through the chat service (`content`) |
| `GET` | `/api/devices` | Returns the signed-in user's devices and last positions |
| `POST` | `/api/devices` | Creates a device (`deviceId`, `name`, `imei`, `lat`, `lng`) |
| `POST` | `/api/devices/simulate` | Creates a device owned by the signed-in user and requests a simulator route |
| `GET` | `/api/devices/:id` | Reads an accessible device |
| `PATCH`, `PUT` | `/api/devices/:id` | Updates an accessible device's `name` and/or `imei` |
| `DELETE` | `/api/devices/:id` | Stops its simulator and removes the device from active listings |
| `GET` | `/api/devices/:id/history` | Fetches history only for an accessible device (query: `from`, `to`, `page`, `limit`) |
| `GET` | `/api/devices/:id/history/days` | Lists history dates only for an accessible device |
| `GET` | `/api/geofences` | Lists the signed-in user's geofences |
| `POST` | `/api/geofences` | Creates a circular or polygonal geofence for the signed-in user |
| `GET` | `/api/geofence-events` | Retrieves alert history only for the signed-in user's devices |

Geofence management also supports `GET /api/geofences/:id`, `PATCH /api/geofences/:id`, `DELETE /api/geofences/:id`, and `PUT /api/geofences/:id/devices` to replace assigned devices. Circle coordinates use `{ "center": { "lat": ..., "lng": ... }, "radiusMeters": ... }`; polygon vertices use `[longitude, latitude]` pairs.
All `/api` endpoints except signup and login require an `Authorization: Bearer <token>` header. The API gateway validates access with User Service before forwarding protected requests, then applies device access filtering before forwarding Tracker requests. The socket handshake provides the same token in `auth.token`; the API relays telemetry only to administrators and clients with device access, and relays saved chat messages only to members who joined that chat room.

Device deletion is soft-deletion: Tracker waits for the simulator to confirm
the stop command, excludes the device from active listings, and ignores
subsequent telemetry for that deleted device so queued simulator messages do
not recreate it.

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

Run the backend tests (the service Dockerfiles use Node.js 24):

```bash
npm test
```

---

## Definition of Done checklist

- [x] Backend and infrastructure services are described in Docker Compose; Flutter is launched separately.
- [x] Backend unit tests pass for telemetry handling, history parsing/query helpers, geofence validation, and geometry.
- [ ] Run and verify the full Compose pipeline with live telemetry persisted in MongoDB.
- [ ] Verify the configured Flutter app connects and works on web and a mobile target.
- [ ] Add tests for stateful geofence enter/leave transitions, including duplicate and late points.
- [ ] Verify playback stop markers or implement them (currently absent).
- [ ] Present the live map, playback, and geofence alert demo to the team.
