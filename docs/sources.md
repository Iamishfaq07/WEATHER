# Source status

| Product | State | Evidence and next requirement |
| --- | --- | --- |
| Forecast | Test only | Synthetic hourly temperatures in °C, wind in km/h, visibility in km, humidity and precipitation chance in percent. The web app and default mobile build use this fixture. |
| Open-Meteo | Noncommercial pilot only | Dated weather samples retrieved for eight towns and two mountain levels. Check plan, provenance and reliability before wider use. |
| IMD observations | Disabled | No station identity or sample verified. |
| IMD and SACHET warnings | Links only | No successful check. Require authorised intake, scope validation, update and cancellation replay, rights and fallback review. |
| Traffic orders | Links only | No validated direction, vehicle class or active time window. |
| Local reports | Test only | Fictional records with explicit status. Obtain publisher permission, validate provenance and require human review before any publication. |
| Claude (Ask service) | Optional, off without a key | Receives the typed question and one stored forecast. Output is a labelled AI summary, never a weather source. The app and web demo do not call it yet. |
| DeepSeek | Disabled | No outbound data. Gate on processing rights and grounding tests. |

## Private Open-Meteo evaluation

The [free API terms](https://open-meteo.com/en/terms) allow private noncommercial evaluation and require fewer than 600 calls per minute, 5,000 per hour and 10,000 per day. Budget for a weather request per point per hour, optional height fallback, three-day air requests every six hours and the separate radar writer. Check weighted usage with the provider. Do not enable it for an advertising-supported, subscription, commercial or promotional product. Review the intended use and provider plan before deployment.

Weather data by [Open-Meteo](https://open-meteo.com/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The adapter rounds numerical values, converts visibility from metres to kilometres, maps wind to eight compass directions and groups [WMO condition codes](https://open-meteo.com/en/docs). It retains the hourly numeric codes. The daily probability is the peak hourly precipitation probability. Provider blend, model run time unknown. The hourly model estimate has a distinct retrieval timestamp. No station, nowcast or official warning is inferred.

A capture at 00:00 IST on 28 December 2026 returned the following grid cells. Heights are provider terrain elevations. Coordinates use latitude followed by longitude.

| City | Requested | Returned | Elevation |
| --- | --- | --- | --- |
| Srinagar | 34.0837, 74.7973 | 34.059753, 74.8125 | 1,589 m |
| Jammu | 32.7266, 74.8570 | 32.724075, 74.83517 | 310 m |

The single-writer file store retains the last validated product per city. The phone caches a snapshot for each selected city and API origin. A failed check cannot promote an expired estimate. This test does not establish forecast accuracy, winter reliability, or coverage beyond the pilot. No publisher, official agency or AI ingestion is enabled. Links are for manual verification.

## Pilot products and attribution

| Product | Type, units and limits |
| --- | --- |
| Open-Meteo forecast | Model estimate. Hourly rain and total precipitation in mm, snowfall in cm, each **ending** at the timestamp. Daily values are provider calendar-day sums. Total precipitation already includes liquid equivalent. Cloud cover is hourly percent or the arithmetic daily mean. |
| Freezing height | Optional Open-Meteo model level in metres above sea level. Visibility in metres and 10 m wind in km/h are hourly estimates. No measured snow line or road condition. |
| [CAMS via Open-Meteo](https://open-meteo.com/en/docs/air-quality-api) | CAMS model estimate, not a CPCB station. PM₂.₅ and PM₁₀ in µg/m³, US and European AQI on their respective index scales. No Indian NAQI conversion. Global model near J&K is roughly 45 km and three-hourly, served on an hourly axis. |
| [RainViewer](https://www.rainviewer.com/api.html) | Weather data by RainViewer. Past radar observation manifest only, UTC epoch seconds. No nowcast, SLA or verified Himalayan coverage. Missing echoes cannot establish dry conditions. |

The single private writer requests weather hourly, CAMS every six hours (three local days, 72 validated samples) and radar every ten minutes. Read routes never call providers. Weather and CAMS windows are aligned to IST. Every row inherits its product's kind, attribution, retrieval and expiry. Missing air quality is null. A failed weather or manifest update preserves the original validity deadline. Check valid_until before use.

During the first six hours after IST midnight the air endpoint can return a block beginning at the previous local midnight. The writer validates the complete 72-hour sequence from its actual start, then selects the 24 exact timestamps matching the forecast. Any gap, null sample, wrong unit, unsupported start or missing match leaves air unavailable. A cached block retains its original retrieval time.

CAMS attribution includes Copernicus Atmosphere Monitoring Service information via Open-Meteo, CC BY 4.0. CPCB requires a separate authorized source and key. RainViewer is for personal, educational or small-community use subject to its terms. Display “Weather data by RainViewer” on the map. Verify local coverage and redistribution rights before any public launch. MAUSAM_COMMERCIAL=1 blocks this writer. Ads, subscriptions and paid use require a commercial Open-Meteo plan and renewed rights checks.

## Decision cards, sites and history

In the fictional sample, cloud cover follows the sky symbol at the timestamp (sunny 8%, partly cloudy 32%, cloudy 78%, rain 92%). These are illustration values only. In keeping with [Open-Meteo hourly conventions](https://open-meteo.com/en/docs), the sum for 6–7 PM is stored at 7 PM. The pilot rejects stored summaries inconsistent with their first hourly weather or air readings and daily rows that do not start at successive IST midnights.

The default API kind is fictional. Its second travel day repeats the sample day. All amounts, regional totals, previous runs and particles in demo mode are invented. The writer requests eight local calendar days to cover a rolling seven days and exposes seven daily rows. Set MAUSAM_REGIONAL=1 to include all eight towns plus Kongdoori and Apharwat. Reference elevations and coordinates in backend/decisions.py are approximate planning references, not surveyed instruments. The Gulmarg profile requests separate grid estimates at three elevations. Coarse grids can coincide. These cannot assess lift operations. If a response only covers seven calendar days, any incomplete rolling week is omitted. Rankings omit unavailable locations and exclude the two upper mountain points. Ranges compare successive run totals for the same time span, never confidence intervals. No observations, climatological normals or record claims are available.

The regional point view uses the reference latitude and longitude for each named town. Each site carries its own retrieval time and inherits the parent forecast kind, source, attribution and deadline. The 25 timestamps span the current hour through +24 hours. Temperature (°C) and visibility (m) apply at the timestamp. Snowfall (cm) and total precipitation (mm) describe the preceding hour. The next-day total excludes the initial accumulation and includes the last one. The writer only groups points for the same issue hour. The grid shows no estimates between points. It supplies neither radar nor administrative boundaries.

A wet window joins consecutive positive hourly amounts of the same kind. Peak is the first contiguous maximum. Dry gaps require two consecutive hours with zero amount, no wet code and less than 30% precipitation chance. Hourly amounts end at the time shown. A city visibility minimum below 1,000/500/200 metres within six hours triggers a yellow/orange/red internal outlook, never an agency alert. Visibility alone cannot establish fog. The freezing comparison uses a ±250 m buffer. Orchard hours count rounded model temperatures below 7 °C, with a frost flag at or below 0 °C and thunderstorm codes as a weak hail proxy. These are planning heuristics.

PM₂.₅ at or above 35 µg/m³ triggers an internal episode layout, not a regulatory daily threshold. No dominant pollutant is inferred. The writer retains the previous run, pending six-hour lead forecasts and up to 168 paired model errors per grid point. After 24 matches, the score shows mean absolute temperature revision and snow occurrence agreement (>0 cm) against the later estimate. These are model revisions, not measured accuracy. No season records are asserted without a climate archive.

With MAUSAM_TILES=1 the private radar writer stores only the fixed Web Mercator tile z7/x90/y51 covering Srinagar and Jammu, reuses common frames and drops frames outside the manifest. The server returns 503 for missing images, never follows arbitrary client URLs and never fetches on read. [Universal Blue scheme 2](https://www.rainviewer.com/api/color-schemes.html) uses separate rain and snow swatches at 20, 40 and 50 dBZ. dBZ is radar reflectivity, not mm per hour. The time divider is the present, with no future radar layer. Transparent, blank or unavailable tiles are not evidence of clear weather.


## Freshness, privacy and safety

The phone and browser fetch snapshots by place ID from the configured server. The writer uses fixed reference coordinates. Neither the demo nor the private client requests GPS, an account or analytics consent. Server access logs can contain IPs and requested place IDs. Treat the server as private. The app stores selection, units, language and the per-place snapshot locally. The iPhone can also request the same private snapshots in the background for up to three towns with enabled reminders. Presets and cooldowns stay local. The website answers questions in the browser. The iPhone asks once before a typed question leaves it. With permission, `POST /ask` receives the question, place, language and units, and sends them with the stored forecast to Anthropic, without an address or identifier. The server does not log or store the question. Anthropic's own retention terms apply. The person can withdraw permission in Ask. Without permission, or when the service fails, the iPhone answers on the device. Declare typed questions in the store privacy answers before a public release. The iPhone passes a reduced forecast to the App Group and paired Watch. A typed indoor reading stays in view memory. System sharing and opening external links leave the app only by user action.

The pilot issue hour ends at the next IST hour boundary. The freshness label changes to stale 30 minutes after retrieval, then expired at the boundary even if the last download was recent. Never extend expiry on a failed fetch. The pack is a saved forecast for reference, not a guarantee of current travel conditions. The fictional sample uses its own fixed clock. Sample notifications are disabled.

Safety information, including the model visibility outlook, links to official warnings, air guidance and all reminder presets, is free. No SACHET CAP, IMD observations or CPCB observations are ingested. Only a permissioned CPCB source such as data.gov.in with a key could support observed India NAQI. Official alert intake would need district filtering, update and cancellation handling and attribution before deployment.


### Dated writer check

In a single private refresh on 29 December 2026, the forecast writer retrieved Srinagar at 18:39:05 IST and Jammu at 18:39:06 IST. The CAMS products arrived at 18:39:06 and 18:39:07 IST respectively. Both model snapshots represent 18:00 IST and expired at 19:00 IST. These are historical provider examples, excluded from fixtures and tests.

| Grid forecast | Rain, preceding hour | Snow, preceding hour | Freezing height | CAMS PM₂.₅ |
| --- | ---: | ---: | ---: | ---: |
| Srinagar | 0.0 mm | 0.0 cm | 2,050 m | 65.2 µg/m³ |
| Jammu | 0.0 mm | 0.0 cm | 2,090 m | 78.7 µg/m³ |

Open-Meteo and CAMS via Open-Meteo, CC BY 4.0, values rounded. CAMS model estimate, not a CPCB station. Weather data by RainViewer. The manifest retrieved at 18:39:08 IST held 13 past frames through 18:30 IST and expired at 18:49:08 IST. Tiles were disabled. This validates the response structure only.


### Regional writer check

On 30 December 2026 the private writer validated weather at eight town points and two upper Gulmarg points between 00:07:52 and 00:07:57 IST. All ten snapshots contained 25 aligned timestamps for each point. The issue hour began at 00:00 IST and expired at 01:00 IST. Values below are historical, rounded Open-Meteo estimates under CC BY 4.0.

| Grid forecast | Retrieved IST | Rain ending 00:00 | Snow ending 00:00 | Freezing height | CAMS PM₂.₅ |
| --- | --- | ---: | ---: | ---: | ---: |
| Srinagar | 00:07:52 | 0.0 mm | 0.0 cm | 1,030 m | 120.1 µg/m³ |
| Jammu | 00:07:53 | 0.0 mm | 0.0 cm | 2,350 m | 87.1 µg/m³ |

The first pass published weather with air unavailable. A writer retry for these two cities at 00:08:14 IST exposed a continuous three-day payload starting at the previous midnight. The values above were recovered by revalidating those responses after correcting the matching logic. CAMS model estimate, not a CPCB station. No other regional air readings were verified in this run.

Weather data by RainViewer. The manifest retrieved at 00:07:57 IST held 13 past frames through 00:00 IST with expiry at 00:17:57 IST. Tiles remained off and local coverage remains unverified.

## Stored forecast and radar contracts

A stored estimate is returned with HTTP 200 even after expiry, with `X-Forecast-Expired: true` and the original `X-Valid-Until`. Only dated, stale window references may survive the issue hour. They describe the full original interval, never the remaining amount. Rebuild old pilot files with the writer after upgrading. Unverifiable cards, including old schema versions, return 503. The store reader checks the decision derivation and presentation against the same inputs. Regional points may differ by one issue hour within a batch. Each point uses its own time axis, retrieval and one-hour validity. Coverage counts exclude Kongdoori and Apharwat. The separate elevation count includes them. Fictional mountain totals use an illustrative 10:1 snow-to-water depth ratio.

The writer retries transient requests twice with exponential delays. Long Retry-After responses suspend the origin in the writer process. Failed air and tile requests have ten- and five-minute negative caches respectively. A failed radar product makes a one-shot refresh unsuccessful while retaining weather. The local health file records completion time and failures. Status returns HTTP 503 with a diagnostic body when either primary city lacks an unexpired forecast or the heartbeat is missing or older than 25 minutes. Optional radar and air have separate availability.

Radar `tiles_available` requires a decoded, validated local PNG with at least one nontransparent pixel. Only these frames enter `tile_times`. Fully transparent PNGs are reused until they leave the manifest, with controls hidden when none are displayable. The latest manifest frame age is in seconds at read time. This flag says nothing about echoes or local coverage. The light, moderate and heavy labels are approximate reflectivity guides only. Missing images, transparent pixels and low reflectivity do not establish that it is dry. Weather data by RainViewer.

The interface uses English and timestamps in IST. Visibility categories describe a local model outlook with no agency severity scale. CAMS uses the original retrieval time even when weather refreshes independently.

## Local planning rules

All planning cards inherit the named place, retrieval, issue window and attribution of their snapshot. A secondary place carries its own time. The demo is synthetic, including the daily game. None of these screens predicts an authority's decision. Scores are planning preferences without statistical calibration.

- **Home** uses the lowest remaining hourly temperature between 18:00 and 06:00 IST. At or below −3 °C it shows pipe and heater precautions. This is a reminder threshold, not a pipe temperature. See [Red Cross frozen pipes](https://www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/winter-storm/frozen-pipes.html) and [CDC carbon monoxide prevention](https://www.cdc.gov/carbon-monoxide/prevention/index.html). Keep burning charcoal outdoors. Symptoms warrant fresh air and emergency help.
- **Gulmarg** uses current model 10 m wind at the two upper points. The 35 km/h flag is an internal screening value. No operator cutoff or operating feed is available. The cloud-base proxy estimates a lifted condensation level using the Magnus dew point from hourly Open-Meteo relative humidity (%) and temperature. Add 125 m per °C of spread to the town elevation and round to 100 m. The view score gives one point per 100 m visibility with a 40-point penalty above that proxy. Carry-chain advice is precautionary when snow or freezing temperatures are expected. Verify requirements locally. The share action requires a 10 AM issue with regional data.
- **Dal Lake** counts the longest consecutive sub-zero air-temperature run in 24 Srinagar readings. Six hours flags cold exposure only. Wind, depth, currents and water temperature are unknown. Do not walk on lake ice. The seasonal calendar counts to 21 December or through 29 January.
- **Clothing** uses apparent temperature, a 25 km/h wind layer and the same particle threshold as the air card. The episode morning screen runs from 05:00 to 10:59 IST for PM₂.₅ ≥35 µg/m³. It counts that flag plus feels-like ≤5 °C and humidity <35%. It is separate from AQI and provides no medical diagnosis.
- **Light** uses [NOAA solar equations](https://gml.noaa.gov/grad/solcalc/calcdetails.html), flat horizon and five-minute rounding. Sunrise and sunset use −0.833°, golden light −4° to +6° and blue light −6° to −4°. Mountains may shift these substantially. From 100 subtract cloud percentage distance from 30, 0.4 times precipitation probability and one point per 250 m visibility shortfall below 10 km. The opted-in local reminder requires at least 80 and an event within two hours. Feedback on the previous day's saved outlook stays on-device.
- **School** reports the largest 07:00–09:00 IST hourly precipitation chance tomorrow, with snow, visibility below 1 km and cold flags. The model has no closure labels. School closure probabilities are unavailable. Walking and picnic ranks prefer lower daily precipitation probability plus two penalty points per degree away from a daily high of 18 or 23 °C respectively.
- **Daily guess** compares 23:00 IST forecast temperatures for two available towns, including ties. Only a correct guess advances the streak. One skipped day is forgiven. This checks the forecast at the time of play, never observations. The answer and streak stay on-device.
- **NH-44** samples named town points on an example itinerary starting one hour after issue with offsets of 0, 3, 5 and 8 hours. The Patnitop point is a weather reference, not routing via the pass. Missing points are listed. The refreeze screen looks for above-zero precipitation followed by ≤0 °C within eight hours. Its one-hour review lead does not imply a safe departure or measured road ice.
- **Aasmaan** ranks remaining evening and overnight hours using 100 minus 0.65 times cloud percentage, 0.2 times approximate lunar illumination and one point per 500 m of visibility deficit below 10 km. The mean synodic period is 29.53059 days from the 6 January 2000 new moon at 18:14 UTC. Moon altitude and terrain are unknown. Scores are clamped to 0–100.

## Comparing forecasts and planning trips

Forecast changes compare consecutive available issues on the same grid and elevation over 24 matching future hours. The change in first snow time uses the start of the first hour with a positive snowfall amount. An arrow compares issues. A span between runs only describes the difference between those two forecasts. No meteorological cause is inferred. The optional snow-change reminder needs a change of at least 1 cm and rearms below 0.5 cm. Quiet hours and the shared town cooldown still apply.

Date pins stay local. The first seven daily rows supply the largest hourly precipitation probability for the selected day. The rain backup prompt starts at 40%. Outside that range the pin waits for coverage. There are no climatological odds. The comparison uses the next complete 20:00–23:00 and 07:00–10:00 IST windows. Lower total precipitation wins, then higher minimum visibility. Trip layers group available Jammu, Srinagar and Gulmarg point hours by local date using minimum temperature, issue wind and precipitation. No future air quality is assumed.

Atlas cumulative snow sums completed forecast intervals since each point’s issue. The Sonamarg comparison only appears if both forecasts exist and Sonamarg has more expected snow over the next 24 hours. This gives no indication of ski quality, route safety, avalanche conditions or access. J&K radar coverage remains unverified. Successful image downloads alone cannot validate local echoes.

## Checking a temperature

The default city screens are fictional. Only compare pilot data for the same place, elevation, time zone, valid hour and variable. A station, a grid cell and a phone's location can be kilometres apart. Even adjacent elevations can share a grid cell. Temperature at 2 m, apparent temperature and daily highs answer different questions. The dial rounds to whole degrees. Readings keeps the provider's decimal temperature, wind direction and issue details. Thresholds use unrounded Celsius where supplied.

The [Open-Meteo forecast API](https://open-meteo.com/en/docs) provides both hourly forecasts and an optional current model sample of temperature and apparent temperature. The writer checks units and accepts the latter only within its 900-second interval. It can be interpolated. The writer still refreshes hourly, so check the sample time. A difference between those two values measures neither error nor independent agreement. Existing Open-Meteo attribution, CC BY 4.0 and non-commercial limits apply to the ensemble as well. Refresh the writer after upgrading to populate optional fields.

With `MAUSAM_METAR=1`, the writer checks [NOAA Aviation Weather Center METAR](https://aviationweather.gov/data/api/) for VISR and VIJU. It accepts the latest matching temperature within 90 minutes, with station coordinates within 0.08° on each axis of the expected airport. Only this separate station reading is recorded. It cannot replace city weather or indicate airport operations. Missing reports mean no comparison. There is no Google or Apple data feed. To evaluate bias, collect paired forecasts and observations at the same station, retain issue and valid times, stratify by lead time and report sample size, signed error and mean absolute error. The app has no such validated accuracy score yet.

## Field guide

- **Out & back** checks two one-hour intervals at one point, with the second starting 2, 4 or 6 hours after departure. Amounts belong to the hour ending at the selected endpoint. Visibility uses the lower of the two endpoints. Nearby alternatives within two hours screen for worse visibility bands (200, 500 and 1,000 m), storms, freezing and snow before comparing precipitation, probability and time. No route or safety guarantee follows.
- **By elevation** aligns forecast hours by timestamp. Shared horizontal grids can have different elevation corrections. Snowfall is new accumulation in cm over the preceding hour. Missing samples stay gaps.
- **Home** counts hourly air temperatures at or below freezing and below 7°C in a 24-sample window. These are short-term proxies. First sunlight uses the existing solar calculation and a hypothetical eastern horizon of 0–30° in 5° steps, rounded to five minutes. Terrain and cloud obstruction are unknown. Saved plans and previous views use local storage. A family check uses town weather only.
- **Forecast stability** compares the same six upcoming hours across two to six retained hourly issues from the past day at the same grid and elevation. The spread and wet-run count describe revisions. Runs are correlated.
- **Snow scenarios** require `MAUSAM_ENSEMBLE=1`. The [Open-Meteo ensemble API](https://open-meteo.com/en/docs/ensemble-api) supplies ECMWF IFS 0.25° members, cached for six hours. Sum each complete upcoming 24-hour snowfall series, including zeros. Require at least 46 of 51 members for the 10th, 50th and 90th percentiles and count reaching 1 cm. These are uncalibrated scenarios at coarse resolution.
- **Satellite history** requires `MAUSAM_GIBS=1`. The writer stores dated NASA [GIBS](https://nasa-gibs.github.io/gibs-api-docs/access-basics/) MODIS Terra daily NDSI snow cover PNGs (EPSG:3857, tile 7/90/51). The file-only endpoint `/pilot/snow/{day}.png` returns 404 for missing images. Use UTC acquisition dates and the [product colour table](https://gibs.earthdata.nasa.gov/colormaps/v1.0/MODIS_NDSI_Snow_Cover.xml). Clouds and missing pixels can obscure snow. No depth or current conditions can be inferred. Credit NASA EOSDIS GIBS and MODIS. No NASA endorsement is implied.

On 31 December 2026 at 14:00 IST, the private writer returned hourly / shorter-interval estimates of −1.0 / −1.2°C for Srinagar and 15.5 / 15.5°C for Jammu. Both airports lacked matching reports. All ten regional forecasts validated, including 51 members per point. The newest satellite image returned was dated 1 December. This check establishes ingestion and display behaviour only.
