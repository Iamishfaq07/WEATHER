# Source status

| Product | State | Evidence and next requirement |
| --- | --- | --- |
| Forecast | Test only | Synthetic hourly temperatures in °C, wind in km/h, visibility in km, humidity and precipitation chance in percent. The web app and default mobile build use this fixture. |
| Open-Meteo | Noncommercial pilot only | Dated samples retrieved for both cities. Check plan, provenance and reliability before wider use. |
| IMD observations | Disabled | No station identity or sample verified. |
| IMD and SACHET warnings | Links only | No successful check. Require authorised intake, scope validation, update and cancellation replay, rights and fallback review. |
| Traffic orders | Links only | No validated direction, vehicle class or active time window. |
| Local reports | Test only | Fictional records with explicit status. Obtain publisher permission, validate provenance and require human review before any publication. |
| DeepSeek | Disabled | No outbound data. Gate on processing rights and grounding tests. |

## Private Open-Meteo evaluation

The [free API terms](https://open-meteo.com/en/terms) allow private noncommercial evaluation and require fewer than 600 calls per minute, 5,000 per hour and 10,000 per day. This pilot uses one request per city per hourly refresh. Do not enable it for an advertising-supported, subscription, commercial or promotional product. Review the intended use and provider plan before deployment.

Weather data by [Open-Meteo](https://open-meteo.com/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The adapter rounds numerical values, converts visibility from metres to kilometres, maps wind to eight compass directions and groups [WMO condition codes](https://open-meteo.com/en/docs). It retains the hourly numeric codes. The daily probability is the peak hourly precipitation probability. Provider blend, model run time unknown. The hourly model estimate has a distinct retrieval timestamp. No station, nowcast or official warning is inferred.

A capture at 00:00 IST on 28 December 2026 returned the following grid cells. Heights are provider terrain elevations. Coordinates use latitude followed by longitude.

| City | Requested | Returned | Elevation |
| --- | --- | --- | --- |
| Srinagar | 34.0837, 74.7973 | 34.059753, 74.8125 | 1,589 m |
| Jammu | 32.7266, 74.8570 | 32.724075, 74.83517 | 310 m |

The single-writer file store retains the last validated product per city. The phone caches a snapshot for each selected city and API origin. A failed check cannot promote an expired estimate. This test does not establish forecast accuracy, winter reliability, or coverage beyond the pilot. No publisher, official agency or AI ingestion is enabled. Links are for manual verification.
