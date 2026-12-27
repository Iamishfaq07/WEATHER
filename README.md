# Mausam JK

An [iPhone prototype](apps/mobile), Next.js web app and FastAPI demo service for Srinagar and Jammu. **The default demo uses fictional weather, reports and exercise notices.** The demo clock is fixed at 10 AM IST on 27 March 2026. Do not use the demo for travel or safety decisions.

## iPhone app

See [setup and screen previews](apps/mobile/README.md) and [iOS design research](docs/ios-design.md). The iOS client opens offline with the same versioned sample forecasts as the web app. The [opt-in private pilot](apps/mobile/README.md#private-forecast-pilot) adds two-city Open-Meteo forecasts and interactive hourly charts.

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
- Tap Model estimate for the source and expiry. The app includes both sample snapshots in the build and caches the public shell for offline reloads. It does not store live forecasts or alerts.
- Open Alerts for official links and a fictional exercise timeline. Open JK Live for sample reports filtered by review status. NH44 status stays unknown.

## Verify and regenerate

From the repository root with the venv active and web dependencies installed, run the following. Commit regenerated files with changes to models or fixtures.

```sh
python -m pytest -q
python -m backend.main
npm run contract --prefix apps/web
git diff --exit-code -- contracts apps/web/app/demo.json apps/web/app/api.d.ts
```

For the browser smoke test, leave both production servers running and run the following.

```sh
pip install playwright
python -m playwright install chromium
python apps/web/smoke.py
```

## Scope

This first slice exercises UI and data contracts ahead of M0 source approval. Open-Meteo evaluation requires a separate worker. Official sources remain links only. The fixture replay is in memory and does not ingest CAP or send notifications. There is no staff console, Android target, database, map, AI service or live warning feed yet. The generated landscape illustrations are decorative.

Before a public pilot, verify provider rights and dated samples, implement durable intake and withdrawal handling, then validate freshness, permissions, connectivity and offline expiry on real devices. See [source status](docs/sources.md).

## Contributors

- [Ishfaq Ahmad Bhat](https://github.com/Iamishfaq07) (@Iamishfaq07) — project specification and product direction
