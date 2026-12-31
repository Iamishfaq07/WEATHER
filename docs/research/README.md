# Mausam JK · Weather for the way home

**Product research and design study · baseline [55bd7f2](https://github.com/Iamishfaq07/WEATHER/commit/55bd7f2) · iPhone first**

[Try the interactive study](field-study.html) · [Current source policy](../sources.md) · [Current iPhone design](../ios-design.md)

**Build a way to choose a time before adding another weather screen.** Most of the necessary data is already on the phone. Give the user one action under the existing sky dial, **Plan my return**. On the Gulmarg card, let the same gesture answer a second question, **What changes higher up?** Keep the home screen the same length.

## 1. Try it in under a minute

Open the HTML in a modern browser. Both studies are offline and English-only. Every number comes from the fictional 27 March 2026 IST fixture or is a planning choice. The study contains no live data, outside requests, AI calls, analytics, accounts or location access.

1. **Srinagar.** Leave at noon. Start back six hours later. The first walk has 0 mm and 5% chance. The return from 6 to 7 PM has 1.6 mm and 40% chance. A temperature chart alone hides that contrast.
2. **Tap the alternative.** The 10 AM option moves both walks into lower-chance hours. It ties 11 AM for total millimetres but wins on peak hourly chance. The 11 AM option returns from 5 to 6 PM, with 0 mm and 40% chance. Both values are useful.
3. **Move to 1 PM.** The outward walk ends at a sample with only 350 m of visibility. The warning takes priority over the rain headline. No road status is implied.
4. **By elevation.** At 7 PM, Gulmarg, Kongdoori and Apharwat show 1.5, 2.5 and 3.5 cm of new snow respectively for the preceding hour. Move back to 5 PM. The hourly amount drops to zero, and visibility changes too. No claim about snow on the ground follows.

These flows are prototypes. The production app, contracts and provider integrations are unchanged.

## 2. What is already strong, and what is missing

| Repo evidence | What it means for the next release |
|---|---|
| [Forecast strip](../../apps/mobile/lib/window_strip.dart) and [timing logic](../../backend/decisions.py) | Already gives the next event and two-hour dry gaps. Add a personal time constraint before adding more charts. |
| [Compare departures](../../backend/planning.py) | Compares the next complete evening and morning blocks by precipitation and visibility. It does not test both legs of an outing or the risk of waiting. |
| [Pilot](../../backend/pilot.py) and [point series](../../backend/decisions.py) | 48 city hours, 24 main display hours, 25 timestamps per regional point. Regional rows lack hourly wind and probability. Do not carry the issue-time wind into a future gondola forecast. |
| [Gulmarg, Dal, orchard and light rules](../sources.md#local-planning-rules) | A cloud-base proxy, cold-air streak and flat-horizon sunrise already exist. Better evidence would help more than another score out of 100. |
| [Weather painter](../../apps/mobile/lib/atmosphere.dart) | The existing seeded rain and snow have depth, a particle cap and motion controls. Wind slant is decorative. Keep it decorative unless the matching hour has direction and speed. |
| [Ask service](../../backend/ask.py) | A prompt and a final script/length check cannot verify the numbers in free text. Also, the app is English-only but the backend question schema still accepts other languages. Decide whether to retire those API values during a versioned change. |
| [Snapshot validation](../../backend/pilot.py) | Reads re-derive cards and compare them with stored output. Changing card algorithms in place can make old snapshots fail with 503. Ship a compatible reader or stage a fresh store before switching. |

## 3. Product comparisons

These are observations from first-party documentation, listings and project material, not hands-on speed tests or user-retention data. Product descriptions establish interactions, not accuracy in J&K.

| Reference | Useful pattern | Original application in Mausam JK |
|---|---|---|
| [Apple Weather](https://support.apple.com/guide/iphone/check-the-weather-iph1ac0b35f/ios) | Swipe through hours. Air quality moves up when elevated. | Maintain a stable dial. Replace the line beneath it with the pressing concern and keep its source attached. |
| [Weathergraph](https://weathergraph.app/) | Different chart zooms on phone, widget and Watch. | Let a widget remember the next outing, while Watch shows only the next relevant hour. |
| [Flowx](https://flowx.io/) | Scrubbing time across maps and graphs. | One thumb moves all three elevation rows. Never reset the selected hour when opening a detail. |
| [Ventusky](https://www.ventusky.com/help) | Separate model, playback, wind animation and interpolation controls. | Give Atlas an explicit frame step and clock. A missing frame is a gap, never a tweened storm. |
| [Windy.app Compare](https://windy.app/features/compare-mode.html) | Multiple model traces share an axis. | Offer a single disagreement sentence before an optional chart. Keep the traces named. |
| [OpenSnow](https://opensnow.com/) | Saved mountains and local expert reports alongside snow tools. | Pin the three Gulmarg points together. A local human note needs an author, issue time and expiry. |
| [Mountain-Forecast](https://www.mountain-forecast.com/) | Elevation-specific forecasting. | Use separately sampled points. Show when multiple elevations resolve to the same model grid. |
| [CARROT Weather](https://www.meetcarrot.com/weather/) | Custom layouts, personality, widgets and complications. | Let a user pin one question. Avoid humor in health, travel or warning copy. |
| [IMD MAUSAM](https://play.google.com/store/apps/details?id=com.imd.masuam) | Observations, official forecasts, warnings and radar in one service. | Give the official check a persistent one-tap destination. Keep Mausam JK’s model guidance visually distinct. |
| [IMD MausamGram](https://mausamgram.imd.gov.in/) | Pincode and Gram Panchayat search. Hourly, three-hourly and six-hourly horizons. | Let users find a village locally and identify the actual forecast point and distance, never rename a city forecast as a village forecast. |
| [Meghdoot](https://play.google.com/store/apps/details?id=com.aas.meghdoot) and [SKUAST-Kashmir](https://skuastkashmir.ac.in/) | Agricultural advice is contextual to place, crop and bulletin date. | Give orchard owners a link to the dated local bulletin alongside the frost window. Avoid spray or pesticide directives. |

### Signals from public feedback

A few public reports are useful design tests, not a representative survey. Reviews visible in the [MAUSAM listing](https://play.google.com/store/apps/details?id=com.imd.masuam) mention loading friction and locations with missing readings. The following GitHub issues are design references, regardless of whether the original app subsequently fixed them.

- [Rain #88](https://github.com/darkmoonight/Rain/issues/88) and the listing above suggest testing a cold launch in airplane mode. Immediately paint the last saved issue with its age, or explain exactly what is missing.
- [Breezy #2465](https://github.com/breezy-weather/breezy-weather/issues/2465) raises an icon versus forecast mismatch. Test a wet sky and zero preceding accumulation. Show both intervals in words.
- [Breezy #252](https://github.com/breezy-weather/breezy-weather/issues/252) asks for a rolling 24-hour widget. Show a day boundary and hours remaining before expiry.
- [Breezy #2305](https://github.com/breezy-weather/breezy-weather/issues/2305), [#3052](https://github.com/breezy-weather/breezy-weather/issues/3052) and [#2798](https://github.com/breezy-weather/breezy-weather/issues/2798) motivate tests for overlapping scale labels, large text and non-swipe navigation. Provide previous/next and an adjustable VoiceOver action.

## 4. Open-source engineering references

Reviewed READMEs, selected source files and licenses. No external source, icons or artwork were copied. Check the exact dependency version and license before any adoption. An MIT app cannot assume every public repo is MIT.

| Repository | What to study | How to apply it |
|---|---|---|
| [SyedShabi/Kashmir-weather](https://github.com/SyedShabi/Kashmir-weather) | Small Kashmir-specific Android app, cached last result and no location permission. | Use a low-memory Android target later. Its IMD access does not confer permission here. |
| [thoughtbot/Tropos](https://github.com/thoughtbot/Tropos) | Same hour yesterday as a human reference. | Compare matched model snapshots with explicit issue times. Reserve “recorded” for station data. |
| [bmaroti9/Overmorrow](https://github.com/bmaroti9/Overmorrow) | Flutter, source choice, offline reading, widgets. GPLv3 license file. | Give saved places a clear stale state. Avoid importing its UI code. |
| [darkmoonight/Rain](https://github.com/darkmoonight/Rain) | Per-location timezones, city ordering, AQ indices and cached data. MIT. | Test what happens to a saved Kashmir time when the phone travels overseas. |
| [breezy-weather/breezy-weather](https://github.com/breezy-weather/breezy-weather) | Extensive source support and detailed charts. LGPLv3 license file. | Implement a per-variable availability table before adding another provider. |
| [bizz84/open_weather_example_flutter](https://github.com/bizz84/open_weather_example_flutter) | Typed entities and a repository boundary. | Replace free-form timing maps in new code with checked, nullable fields. Keep the current FastAPI writer as the only provider caller. |
| [SpicyChair/pluvia_weather_flutter](https://github.com/SpicyChair/pluvia_weather_flutter) | Weather and time-driven animation. | Keep weather legible in a still frame and test transitions with motion disabled. |
| [xiaweizi/flutter_weather_bg](https://github.com/xiaweizi/flutter_weather_bg) | Cross-fades when weather types change. | Cross-fade tints only. Never interpolate a measured amount or a warning. |
| [RainViewer’s example](https://github.com/rainviewer/rainviewer-api-example) | A tile layer cache and different image sizes. | Follow the interaction principle only. Keep the app’s fixed, writer-cached tile and use its real validated dimensions. |
| [anees-noor/kashmir-weather-analysis](https://github.com/anees-noor/kashmir-weather-analysis) | Exploratory CSV and seasonal analysis. | Require original station metadata, rights, units and missingness before using any such dataset for normals. |

## 5. The next three releases

### First release · Use existing snapshots

**Out and back.** Put a clock action inside the timing strip. Use a bottom sheet with one departure slider and a return interval. In production allow a user-chosen walk length rather than assuming the prototype’s one hour. Keep the planned time on-device. If a new issue changes the return leg, offer a quiet update such as “Your return hour now has rain.” Do not reschedule without a tap.

**Gulmarg by height.** Open directly from the existing snow summary. At a shared timestamp show three point rows and let the user scrub. Mark a missing point in place. Any amount is new snow for a named interval, not powder quality, depth, safe passage or gondola status.

**Since I looked.** Save one compact copy of the last forecast the user actually saw. Offer a single change sentence comparing the same place and time, even if the writer has refreshed several times. If the hour can no longer be matched, show “The previous window has passed.” Keep this distinct from the existing consecutive-writer comparison.

**Other low-cost experiments.** A school pickup reminder that separately checks pickup and drop-off, a dry clothesline interval with a buffer before the next wet signal, a family-town check-in when an opted-in threshold changes, and a one-tap explanation of why a 40% chance can accompany zero total. No new top-level tabs.

### Second release · Better evidence

**Forecast stability.** Keep six comparable issues for one chosen window. Label how many moved the onset by more than an hour and how much the total changed. Never call a stable forecast accurate. If only retrieval times are known, label these as saved updates, not independent model runs.

**Mountain daylight.** Compare ordinary astronomical sunrise against an estimated terrain horizon. A camera user wants the time sunlight might reach a viewpoint. The sun can clear a ridge while the valley remains cloudy. Keep those two facts separate.

**Orchard morning.** Integrate a user-supplied minimum-temperature reading and its time as a private, device-only note. Keep screen-height model temperature, orchard sensor and official station separate. Start with forecast-versus-my-sensor history, not automatic bias correction.

**Shared planning.** Export a small change card for one event window. Include date, town, issue, expiry, source and a prominent fictional stamp. No automatic messaging. A family can see what changed without installing the app.

### Third release · Requires external proof

**Snow range from members**, **official CAP updates and cancellations**, **CPCB station comparison**, **satellite snow-cover history** and **post-event verification**. These are separate launches. Failure of one must not suppress normal weather or silently switch to fictional values.

## 6. Algorithms worth implementing

### A. Find a better departure without inventing a safety score

For a leg from t to t + d, collect exactly d hourly amounts with timestamps in (t, t + d]. Include both endpoints when screening instantaneous visibility. Keep the maximum hourly precipitation chance separate. Never add probabilities, multiply hourly complements as if independent, or call the largest chance the probability of getting wet on the trip.

For each candidate departure within two hours, evaluate outbound and return legs. The prototype orders candidates by the following tuple, smallest first.

1. Number of legs with a sampled visibility below 1,000 m. This is an internal screen, not a legal driving limit.
2. Total precipitation in mm across the two legs.
3. Largest hourly precipitation probability.
4. Distance from the requested time, then earlier departure.

In production, add a hard veto against a worse visibility category or new thunder, freezing precipitation or snow hazard. If every alternative trades one concern for another, describe both choices instead of declaring a winner. Reject missing hours, missing units, expired issues and zero-length legs. Use a single place and model cycle throughout. For a route, each segment needs its own point, estimated traversal interval and uncertainty buffer.

**Important edge case.** [Open-Meteo](https://open-meteo.com/en/docs) defines precipitation probability relative to more than 0.1 mm in the preceding hour. Check the product actually requested. A wet symbol, a probability and an amount describe different things. Total precipitation already includes frozen water equivalent. Do not add rain and snowfall to it.

### B. Compare mountain points on a common clock

Join series by UTC timestamp, then format Asia/Kolkata. Never join by row index in the pilot because point issues may be an hour apart. Use the shared valid intersection. To compare a six-hour sum, require six complete hourly endpoints at each point. A missing timestamp is unknown, never zero. Record requested coordinates, returned grid coordinates, model elevation and reference elevation per point before claiming independent mountain detail.

The current comparison can show temperature, visibility and snowfall without extrapolating a continuous mountain surface. The next writer change should preserve hourly wind direction, gusts and low cloud where supplied. Avoid deriving upper-station wind from the town.

### C. Estimate uncertain snow amounts

[Ensemble API](https://open-meteo.com/en/docs/ensemble-api) exposes individual members and can interpolate native model steps to hours. First verify a specific global model’s snow field, expected member count, time convention and coverage over both valley and upper sites. Store model ID, initialisation, control-member policy, valid times and units. An hourly output interval does not create hourly independent evidence.

- For each complete member, sum new snowfall in cm over the same future 24 hours. Compute the 10th, 50th and 90th percentiles **after** summing. Adding hourly percentiles gives a different result.
- Show the share of complete members reaching a stated threshold, for example 1 cm. Use the label “share of model scenarios”, not a calibrated local probability. Set an explicit completeness gate before the trial, such as at least 90% of expected members and at least 20 complete members. Show the denominator and missing count.
- Retain zeros in the distribution. A zero median with a snowy upper tail is informative. Do not mix models or silently discard dry members. Report snow occurrence separately from an amount conditional on snow.
- [Jennings et al., Nature Communications](https://www.nature.com/articles/s41467-018-03629-7) found considerable geographic variation in the rain–snow transition and advantages from humidity-aware methods. A freezing level is not the ground snow line. Use disagreement between provider phase, temperature and humidity as an uncertainty flag. Train no local phase classifier without local labels.

### D. Verify before advertising accuracy

[Previous Runs](https://open-meteo.com/en/docs/previous-runs-api) provides fixed lead-time offsets. [Single Runs](https://open-meteo.com/en/docs/single-runs-api) selects exact model initialisations. [Historical Forecast](https://open-meteo.com/en/docs/historical-forecast-api) is useful for context. They answer different questions and none is a station observation.

Archive the original forecast before the event. Match an authorised station by ID, units, elevation, accumulation period, QC flag and valid hour. Keep temperature MAE and signed bias by lead time and season. For precipitation use the [Brier score and reliability diagrams](https://www.cawcr.gov.au/projects/verification/), with the same event threshold as the provider. Compare against a seasonal baseline. For snow onset show missed events, false alarms and onset error for matched events separately. Block validation by storm and season to avoid counting adjacent hours as independent events. Publish sample size and missing data. The existing model-to-model comparison remains a consistency check.

### E. Local light and cold air

Use [NOAA solar geometry](https://gml.noaa.gov/grad/solcalc/calcdetails.html) for solar elevation and azimuth. For a fixed viewpoint, precompute a horizon by finding the maximum vertical angle to surrounding terrain along each azimuth. Find the earliest crossing of solar elevation above that horizon. [Copernicus DEM](https://registry.opendata.aws/copernicus-dem/) is a surface model with license conditions and gaps in 30 m coverage. Verify the actual tile, coordinate datum, observer height and horizon against field photos. A nearby tree or building can dominate. Show a rough window only after testing.

For cold exposure, show duration below a chosen temperature and the coldest hour. If adding chill portions, use a validated horticultural model with continuous seasonal history and expert review. Today’s count below 7°C is a forecast window, not accumulated orchard dormancy.

## 7. Data and permission decisions

| Product | Next experiment | Public release condition |
|---|---|---|
| [Open-Meteo forecast](https://open-meteo.com/en/docs) | Retain more of the already-fetched hourly direction and apparent temperature. Evaluate gusts and low cloud with mock payloads, then a private writer trial. | Validate units, missingness, time support and point identity. [Free use](https://open-meteo.com/en/pricing) is non-commercial, with 600/min, 5,000/hour and 10,000/day limits. More than ten variables can count as multiple calls. Budget weighted calls, not HTTP requests. Keep CC BY 4.0 attribution and the commercial guard. |
| [CAMS via Open-Meteo](https://open-meteo.com/en/docs/air-quality-api) | Compare broad morning and evening exposure patterns, not individual streets. Show the air issue’s age separately. | Global grid about 45 km, native three-hourly data. “CAMS model estimate, not a CPCB station.” No inferred India NAQI. Require a permitted CPCB feed, station ID and pollutant averaging rules for observed comparison. |
| [IMD API](https://api.imd.gov.in/) | Request documented access and reuse rights. Prioritise Srinagar and Jammu station identity, elevation, observation time and quality control. | Confirm the product and authentication. No scraping the app or republishing bulletin text without permission. Forecast and observation remain separate. |
| [NDMA SACHET](https://sachet.ndma.gov.in/) and [CAP 1.2](https://docs.oasis-open.org/emergency/cap/v1.2/CAP-v1.2-os.html) | Validate an authorised sample. Replay alerts, corrections, duplicates, test messages, expiry and cancellation by sender and referenced identifiers. | Verify rights, district geocodes, clock, feed health and on-call process. Use authorised polling with conditional requests. During an outage show “Official check unavailable” and link out. Never infer an all-clear. |
| [RainViewer terms](https://www.rainviewer.com/api.html) and [manifest docs](https://www.rainviewer.com/api/weather-maps-api.html) | Keep the default closed. Compare timestamped historical echoes against independently verified wet events in each city. Check missing coverage, latency and mountain blockage. | Personal/educational or eligible small-community use, no SLA, past radar only. Confirm public eligibility. Display “Weather data by RainViewer” on-map. A valid tile or a blank frame proves nothing about local rain. |
| [NASA GIBS](https://nasa-gibs.github.io/gibs-api-docs/access-basics/) and [MODIS MOD10A1](https://nsidc.org/data/mod10a1/versions/61) | Prototype a dated snow-cover comparison using quality-screened daily 500 m snow data. Use GIBS only for imagery available in its actual catalog. | Confirm product-specific citation and redistribution terms. Report cloud, unknown pixels, acquisition date and visible area. No conversion to snowfall or depth. |
| [ISRO MOSDAC](https://www.mosdac.gov.in/) | Explore INSAT cloud imagery with the official catalog and permissions. | Verify product timing, rights and georeferencing before use. Clouds are neither radar nor proof of surface precipitation. |

No provider availability or J&K radar coverage was inferred from this documentation review. All new network access belongs in the writer. Continue serving stored snapshots only. Keep the current safety features and all official links free.

## 8. Visual design and motion

### One screen, one question

Keep the sky dial as the visual anchor. In the resting state, the line under it shows the next event. After a user saves an outing, that same space shows the return window. Expose “Why?” as a sheet containing timestamps, amounts, source and limitations. Show the city, date and data kind beside the answer even when a screenshot is cropped.

Use the existing warm cream, ice blue and saffron. Reserve amber for the selected time and text-labelled concerns. Keep a solid navy backing behind all small text. Use digits with a stable width for moving values. At large text sizes stack each place above its values. No horizontal ticker. Do not put scenery behind the forecast.

### Motion storyboard

| Moment | Proposed motion | Still or accessible equivalent |
|---|---|---|
| Move through time | A single cursor tracks the finger. Sky hue blends between hours. Amounts snap to actual interval boundaries. | Step buttons, a screen-reader timestamp and a spoken interval. |
| See a wet return | Let a few rain streaks appear at the trailing edge. Keep both leg values still. | Outward and return figures stay visible with a rain label. |
| Compare elevations | Keep points fixed in elevation order. Update values in place. Tie particle drift only to a supported wind sample. | A three-row comparison with the same clock and no particle motion. |
| Review a revision | Show the old and new onset on the same axis, fading the old marker over a proposed 180 ms. | A text pair with both issue times and an explicit earlier/later label. |
| Missing or expired data | Stop motion and remove unsupported predictions. Keep the saved timestamp visible. | Persistent age badge, no pulsing or false live indicator. |
| Open satellite history | Manual step between dated acquisitions. Show cloud mask as a hatch. | Label date, coverage and unknown area. Never morph one acquisition into another. |

The standalone study uses a small canvas with 58 decorative particles and no animated map. Its dry and fog states are still. A production Flutter implementation should reuse the existing painter, isolate repainting, precompute paths, cap particle count and pause offscreen. If a shader is needed, reuse the program and uniforms as described in the [Flutter shader guide](https://docs.flutter.dev/ui/design/graphics/fragment-shaders). Avoid extra full-screen opacity layers and per-card blur per [Flutter performance guidance](https://docs.flutter.dev/perf/best-practices).

**Profile before release.** On the oldest supported physical iPhone and a newer device, record a 30-second dial scrub, ten transitions, scrolling, app backgrounding and Reduce Motion. Report p50/p95 UI and raster time, missed frames and memory. At 60 Hz the frame interval is 16.7 ms. This is a target, not a measured result. Check the brightest sky at 4.5:1 text contrast, VoiceOver order, 44 pt controls, enlarged type and widget truncation.

## 9. AI that can be checked

Prefer an intent selector with deterministic calculation for recurring questions. Example request — “If I leave at noon and come back six hours later?” Map the city and two hours to a plan, return the exact row IDs, and render the two numbers with the ordinary UI formatter. No model call is needed.

1. Keep suggested comparisons on-device, including “one hour earlier”, “what changed?” and “higher up?”.
2. With consent, allow the existing language service to choose among supported intents. Validate place, unit, interval and snapshot revision server-side. Generate all numbers and times from those facts. Fall back to a deterministic sentence on unknown IDs, stale data or contradictory output.
3. Never let generated wording establish a warning, cause, road opening, flight cancellation, health diagnosis or avalanche risk. Retain emergency routing and refusal tests. Keep the language contract aligned with the English-only product.
4. Test adversarial and ambiguous questions, including “Is school closed?”, “Snow in 12 minutes?”, “Is the lake safe?” and a question crossing midnight on a phone abroad. Count unsupported numeric claims and status claims. Either category blocks release.

## 10. Delivery and validation

**First pull request, when authorised.** Port the outing comparison as a pure function. Prefer one canonical implementation in the backend that precomputes supported plans in the writer. Keep client selection local. Add an optional versioned product to the contract, regenerate demo assets and OpenAPI types, and support old snapshots without the product. If storage overhead is excessive, run the calculation locally in each client against the same shared, versioned test vectors. Do not add a provider request on slider movement.

**Second change.** Add the synchronised elevation sheet and link it from Atlas. Validate per-site time intersection, stale sites, missing levels, and identical returned grids. Add a widget entry showing only a saved departure, return concern and source. A stale glance must never look like a current warning.

**Third change.** Trial ensemble data under a disabled-by-default flag. Keep acquisition, licensing and measurement separate from the design release. When changing card derivations, build the replacement store privately, validate all snapshots against the new reader and atomically switch. Retain a compatible rollback store.

**Research with people.** Recruit a Srinagar commuter, a Jammu parent, an orchard worker, a Gulmarg visitor and a low-vision participant for an initial qualitative round. Ask them to identify which hour is wet, whether a second option is better, which height the snow value belongs to, and whether the data is official. Measure unaided time and misunderstandings, not app opens. Revise if anyone mistakes a forecast for a closure, assumes 0 mm means zero chance, or confuses new snow with snow depth. These sessions have not been conducted.

**Prototype checks.** The offline study was exercised in Chromium with the supplied fictional data. Checks cover 25 departure/return combinations, 12 elevation hours across three points, the suggested alternative, motion start/stop, widths of 320, 390, 768 and 1,280 CSS pixels and root text sizes of 16, 24 and 32 px. The width check catches horizontal overflow. It does not certify VoiceOver, text legibility, Safari rendering, contrast, battery or device frame rate.

**Method and limits.** Review of source files at the baseline commit, official product and scientific documentation, public repository material, issue titles and a small number of visible reviews. No market-share ranking, provider accuracy ranking or assertion of user demand. No live refresh, permissions test or station verification. The companion study is an independent design experiment, not a port of another app.
