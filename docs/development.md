# Web and API development

Start in the repository root. See the [iPhone guide](../apps/mobile/README.md) for Flutter and the optional forecast worker.

## Run the web app locally

With Docker Compose, run `docker compose up --build` and open http://localhost:3000. The API docs are at http://localhost:8090/docs.

If a trusted network proxy signs package downloads, supply the host's trusted CA bundle at build time. The optional override mounts it as a build secret. Adjust the path for your system.

```sh
CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt docker compose -f compose.yaml -f infra/compose.ca.yaml up --build
```

Or use Python 3.12 and Node 24. From the repository root, start the API in one terminal.

```sh
python -m venv .venv
. .venv/bin/activate
pip install -r backend/requirements.txt
uvicorn backend.main:app --port 8090
```

In a second terminal, start the production web build.

```sh
cd apps/web
npm ci
npm run build
npm start
```

Use `npm run dev` for editing. The service worker runs only on production builds over localhost or HTTPS. The web build proxies /api to the local API by default. Set API_URL at build time for a different host.

## Try the demo

- Tap the city name to switch cities. Change °C to °F in Settings. Both choices stay on the device.
- Browse the next 24 hours, expand a day, and open Forecast changes to compare two fixed revisions with matching valid hours. The comparison is against the demo's previous run, independent of visit history.
- Tap Fictional demo for the source and expiry. The app includes both sample snapshots in the build and caches the public shell for offline reloads. Only the private pilot stores model snapshots.
- Open /about for the project tour. On supported browsers a successful service worker install saves the demo shell and tries to cache the tour separately. It never caches API responses.
- Try “PM2.5 at 2 PM?” or “Visibility for school?” in Ask Mausam. The web version selects a dated card or an exact hour with local rules. It has no network inference service.
- Open Alerts for official links and a fictional exercise timeline. Open JK Live for sample reports filtered by review status. NH44 status stays unknown.

## Verify and regenerate

From the repository root with the venv active and web dependencies installed, run the following. Commit regenerated files with changes to models or fixtures.

```sh
python -m pytest -q
python -m backend.main
npm run contract --prefix apps/web
git diff --exit-code -- contracts apps/mobile/assets/{demo,phrases}.json apps/web/app/{demo,phrases}.json apps/web/app/api.d.ts
```

For the browser smoke test, leave both production servers running and run the following.

```sh
pip install playwright
python -m playwright install chromium
python apps/web/smoke.py
mock=$(python -m backend.tests.preview)
python apps/web/pilot_smoke.py "$mock"
(cd apps/mobile && flutter test --dart-define=MOCK_ESTIMATE="$mock/synthetic-estimate.json" test/contract_preview.dart)
```

## Private writer and offline packs

Keep one process writing to a private directory. The CLI holds a nonblocking file lock until exit. Use a local filesystem with working advisory locks. Use the same MAUSAM_STORE in the writer and API process. The default is .pilot relative to the repository root. Do not serve that directory over HTTP. No keys are required for the fictional app.

```sh
# From the repository root, in the activated backend environment
python -m backend.pilot          # one refresh of both city models and past radar metadata
python -m backend.pilot --watch # alternative long-running writer
```

Select **Open private pilot** on the web forecast or set WEATHER_API for Flutter. The API only reads stored files. GET /pilot/weather/srinagar and GET /pilot/weather/jammu return 503 until populated. GET /pilot/radar can succeed even when GET /pilot/radar/{epoch}.png has no validated tile. Check the frame clock and the expiry. A missing tile cannot establish dry weather.

GET /pilot/status checks the stored products without contacting providers. It reports the check time, per-place retrieval and expiry, air availability and the radar manifest state. Weather becomes stale after 30 minutes and radar after five. Expiry takes precedence. HTTP 503 retains the diagnostic body when the store is empty, either primary city is expired or unavailable, or the writer heartbeat is missing or older than 25 minutes. An empty store and an invalid file both withhold readings.

### Private Compose setup

With Docker Compose 2.24.4 or newer, the optional overlay binds the web app and API to loopback and starts a single noncommercial writer. This step contacts providers. The normal demo command still runs without a writer.

```sh
MAUSAM_REGIONAL=1 docker compose -f compose.yaml -f infra/compose.pilot.yaml up --build
# In a second terminal
curl -fsS http://127.0.0.1:8090/pilot/status
```

The writer owns a persistent volume. The API mounts the volume read-only. Stop the stack with the same two Compose files and `down`. Stopping it retains the volume. To isolate a new evaluation, use a separate Compose project name. Tiles default to disabled.

Export the switches in [.env.example](../.env.example) in the writer shell. The file is a reference and is not loaded automatically.

| Setting | Default | Effect |
| --- | --- | --- |
| MAUSAM_FORECAST | 1 | Refresh eight calendar days hourly. Two cities by default. |
| MAUSAM_AIR | 1 | Reuse validated CAMS payloads for up to six hours. Publish null on failure. |
| MAUSAM_RADAR | 1 | Refresh the past manifest every ten minutes. |
| MAUSAM_TILES | 0 | Opt in to cache a fixed regional tile after checking RainViewer rights and coverage. |
| MAUSAM_REGIONAL | 0 | Request eight town models plus two upper Gulmarg levels. |
| MAUSAM_COMMERCIAL | 0 | Any nonzero value stops the free writer. A paid provider and rights review are required for commercial use. |

Turning off ingestion does not delete earlier files. Use a separate store to isolate configurations. Run only mocked tests in CI. Backend tests block real HTTP transports. Editing fixtures/phrases.json requires the same generation step as a forecast change. Read [the source registry](sources.md) before changing any thresholds or provider.

### Ask service

`POST /ask` answers a typed question from the stored forecast for one place, using Claude Haiku 5.5. It needs `ANTHROPIC_API_KEY` in the API process. Without the key the route returns 503 and everything else works as before. Keep the key in the host's secret store, never in the app or this repository, and set a monthly spend limit in the Claude Console.

```sh
curl -fsS http://127.0.0.1:8090/ask -H 'Content-Type: application/json' \
  -d '{"place":"srinagar","question":"Will it snow tonight?","language":"en"}'
```

`language` is `en`, `hi` or `ur`. A question has 2 to 300 characters. Show `label` with every `answer`. Fall back to the on-device answer for any other status: 404 unknown place, 422 invalid or declined question, 429 limit reached (see `Retry-After`), 502 incomplete answer, 503 no current forecast, no key or service unavailable. Allow up to 35 seconds.

| Setting | Default | Effect |
| --- | --- | --- |
| MAUSAM_ASK_PER_HOUR | 20 | Questions per IP address per hour. |
| MAUSAM_ASK_PER_DAY | 1000 | Questions from everyone per UTC day. |
| MAUSAM_PROXY | 0 | Set to 1 only behind a proxy that overwrites `X-Real-IP`, such as Railway. |

Limits live in memory, so a restart clears them. Logs hold the place, token counts and errors, never the question.

### One-container hosting

`python -m backend.serve` runs the API and the single writer together for hosts that attach a volume to one service. It listens on `PORT`. Set `MAUSAM_STORE` to the volume path and run exactly one replica. `backend/Dockerfile.host` builds this image on hosts without build secrets, such as Railway.

## Before a public pilot

The demo uses a fixed clock at 10 AM IST on 27 March 2026. Official sources remain links only. The fixture replay runs in memory. It does not ingest CAP or send notifications. There is no staff console, Android target, database or live warning feed. The optional Ask service is off by default. The radar view is a private prototype.

Before a public pilot, verify provider rights and dated samples, implement durable intake and withdrawal handling, then validate freshness, permissions, connectivity and offline expiry on real devices. See [source status](sources.md).


## Deferred scope

Release gates include Xcode builds, paired-device and accessibility testing, frame timing, reviewed translations, provider permissions and local radar coverage. Until they pass, phase six is deferred. This includes ensemble percentiles, NASA GIBS, SACHET CAP, keyed IMD and CPCB, moderated reports and webcams, fixed-point snow measurements, in-app voting and changelogs, and paid customization. Do not derive normals, records or measured accuracy until a dated, representative observation archive exists.

## Planning scope and deferred work

Local choices require no account. The seven-day forecast cannot support ten-day pins or historical climate odds. Those need new validated inputs. Aasmaan covers the coming night. It has no multi-night ephemeris. The NH-44 itinerary is illustrative. No routing service is connected. Layer explanations open on request to keep the initial map accessible. The optional snow-change preset can be used alone. Unattended checks depend on iOS scheduling and respect quiet hours, including at 03:00.

The Atlas has point forecasts only. District interpolation, road overlays, disturbance tracking and Doodhpathri rerouting need additional licensed geography, forecast points or tracking data. There is no guaranteed push delivery. Family checks use the selected town, with no tracking of family members.

Deferred C10 experiments include opt-in messaging and district business briefs (consent and delivery infrastructure), community sensors and ground truth (moderation and verification), sport routes, race pace, heating costs and personal yearbooks (additional data and privacy review), living-diorama widgets, StandBy and coordinated style packs (device testing). No billing is enabled. Any future paid themes, widget composer, event tools or business use require provider and commercial-plan review first. Safety features remain free.
