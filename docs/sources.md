# Source status

| Product | State | Evidence and next requirement |
| --- | --- | --- |
| Forecast | Test only | Synthetic hourly temperatures in °C, wind in km/h, visibility in km, humidity and precipitation chance in percent. The web app and default mobile build use this fixture. |
| Open-Meteo | Noncommercial pilot only | Dated weather samples retrieved for eight towns and two mountain levels. Check plan, provenance and reliability before wider use. |
| IMD observations | Disabled | No station identity or sample verified. |
| IMD and SACHET warnings | Links only | No successful check. Require authorised intake, scope validation, update and cancellation replay, rights and fallback review. |
| Traffic orders | Links only | No validated direction, vehicle class or active time window. |
| Local reports | Test only | Fictional records with explicit status. Obtain publisher permission, validate provenance and require human review before any publication. |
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

The default API kind is fictional. Its second travel day repeats the sample day. All amounts, regional totals, previous runs and particles in demo mode are invented. The writer requests eight local calendar days to cover a rolling seven days and exposes seven daily rows. Set MAUSAM_REGIONAL=1 to include all eight towns plus Kongdoori and Apharwat. Reference elevations and coordinates in backend/decisions.py are approximate planning references, not surveyed instruments. The Gulmarg profile requests separate grid estimates at three elevations. Coarse grids can coincide. These cannot assess lift operations. If a response only covers seven calendar days, any incomplete rolling week is omitted. Rankings omit unavailable locations and exclude the two upper mountain points. Ranges compare successive run totals for the same time span, never confidence intervals. No observations, climatological normals or record claims are available.

The regional point view uses the reference latitude and longitude for each named town. Each site carries its own retrieval time and inherits the parent forecast kind, source, attribution and deadline. The 25 timestamps span the current hour through +24 hours. Temperature (°C) and visibility (m) apply at the timestamp. Snowfall (cm) and total precipitation (mm) describe the preceding hour. The next-day total excludes the initial accumulation and includes the last one. The writer only groups points for the same issue hour. The grid shows no estimates between points. It supplies neither radar nor administrative boundaries.

A wet window joins consecutive positive hourly amounts of the same kind. Peak is the first contiguous maximum. Dry gaps require two consecutive hours with zero amount, no wet code and less than 30% precipitation chance. Hourly amounts end at the time shown. A city visibility minimum below 1,000/500/200 metres within six hours triggers a yellow/orange/red internal outlook, never an agency alert. Visibility alone cannot establish fog. The freezing comparison uses a ±250 m buffer. Orchard hours count rounded model temperatures below 7 °C, with a frost flag at or below 0 °C and thunderstorm codes as a weak hail proxy. These are planning heuristics.

PM₂.₅ at or above 35 µg/m³ triggers an internal episode layout, not a regulatory daily threshold. No dominant pollutant is inferred. The writer retains the previous run, pending six-hour lead forecasts and up to 168 paired model errors per grid point. After 24 matches, the score shows mean absolute temperature revision and snow occurrence agreement (>0 cm) against the later estimate. These are model revisions, not measured accuracy. No season records are asserted without a climate archive.

With MAUSAM_TILES=1 the private radar writer stores only the fixed Web Mercator tile z7/x90/y51 covering Srinagar and Jammu, reuses common frames and drops frames outside the manifest. The server returns 503 for missing images, never follows arbitrary client URLs and never fetches on read. [Universal Blue scheme 2](https://www.rainviewer.com/api/color-schemes.html) uses separate rain and snow swatches at 20, 40 and 50 dBZ. dBZ is radar reflectivity, not mm per hour. The time divider is the present, with no future radar layer. Transparent, blank or unavailable tiles are not evidence of clear weather.


## Freshness, privacy and safety

The phone and browser fetch snapshots by place ID from the configured server. The writer uses fixed reference coordinates. Neither the demo nor the private client requests GPS, an account or analytics consent. Server access logs can contain IPs and requested place IDs. Treat the server as private. The app stores selection, units, language and the per-place snapshot locally. The iPhone can also request the same private snapshots in the background for up to three towns with enabled reminders. Presets and cooldowns stay local. Questions are processed on the device. The iPhone passes a reduced forecast to the App Group and paired Watch. A typed indoor reading stays in view memory. System sharing and opening external links leave the app only by user action.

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
