<h1 align="center">Mausam JK</h1>
<p align="center"><strong>An open-source weather app for Jammu &amp; Kashmir</strong><br>
Find a dry gap in Srinagar, compare snow across the mountains or check the air in Jammu.</p>

<p align="center">
  <a href="apps/mobile/README.md">Run on iPhone</a> ·
  <a href="#web-demo">Try the web demo</a> ·
  <a href="docs/ios/decisions.jpg">View highlights</a> ·
  <a href="docs/wallpapers">Wallpapers</a> ·
  <a href="docs/sources.md">Weather data</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="LICENSE">MIT license</a>
</p>

<p align="center">
  <img src="docs/ios/sky-dial.jpg" width="30%" alt="Srinagar at 10 AM with rain expected around 6 PM">
  <img src="apps/web/public/preview/atlas.jpg" width="30%" alt="Fictional snow forecast for Gulmarg on the eight-town map">
  <img src="docs/ios/story.jpg" width="30%" alt="Fictional morning story comparing Srinagar with Jammu">
  <br><sub>Fictional forecasts · Design previews may show an earlier build · Flutter renders with simulated safe areas · <a href="docs/ios/feed.jpg">Feed card</a></sub>
</p>

## Will it rain before you get home?

In the Srinagar demo, the previous forecast put rain at **8 PM**. The update brings it forward to **6 PM**. [Turn the dial](docs/ios/dial.gif) clockwise to **6 PM**. The sky fills with rain and the temperature falls to 16°C. The strip shows **1.6 mm for 6–7 PM** and a **40% chance**. Conditions show the preceding hour, ending at 6 PM. Tap the temperature to open the detailed chart, or tap **Back to now** to return to the morning.

<details><summary>Earlier design studies and <a href="docs/ios/sky.gif">weather motion preview</a></summary>
<p align="center">
  <img src="docs/ios/dial.jpg" width="29%" alt="The dial turned to 6 PM, with rain and a reading of 16 degrees">
  <img src="docs/ios/assistant.jpg" width="29%" alt="Ask Mausam explains the rain forecast and highlights the relevant hours">
  <img src="docs/ios/outlook.jpg" width="29%" alt="One scale for all seven days with highs, lows and precipitation chances">
</p>
</details>

- **Follow the snow.** Open **JK Live → Across J&K**. Pick Gulmarg and move through the next day, one hour at a time. Compare snow, precipitation, temperature or visibility at eight named towns. The map only shows values where a forecast exists.
- **Compare two cities.** Tap the city name for [both forecasts](docs/ios/locations.jpg). Tap a day to [compare the week](docs/ios/week.jpg).
- **Check what changed.** Compare matching hours across forecasts, with all times shown in IST.
- **See the selected weather.** The iPhone app draws rain, snow, fog, clouds and clear skies. Reduce Motion keeps the effects still.
- **Use it offline.** The demo opens without an account or location access. The iPhone pilot saves the last forecast and marks expired estimates.
- **Check the source.** Find the estimate time and links to official warnings. Weather models and local reports appear separately.

**The default app uses fictional data.** The sample forecasts, reports and alert exercises are for exploration only. For travel and safety decisions, consult [IMD](https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php) and [NDMA SACHET](https://sachet.ndma.gov.in/).

## Why does my temperature look different?

**The default app and website show a fictional day.** In the private pilot, open **Readings** to compare the hourly estimate with a more recent model sample when available. Check the time, model grid and elevation before comparing another app. The dial rounds to whole degrees. A separate airport observation appears only when a matching report is available.

**Out & back** checks both walks before you leave. **By elevation** lines up Gulmarg, Kongdoori and Apharwat at the same hour. **Home** shows orchard cold and first sunlight behind a ridge. See the [field guide methods and optional feeds](docs/sources.md#field-guide) for assumptions, licensing and setup flags.

## Plan the day

Choose **Driver** for the next six hours of visibility and official travel links. **Tourist** compares the three Gulmarg elevations when those forecasts are available. **Farmer** focuses on frost and apple chill hours. **Student** shows the timing of rain and air quality. Everyone sees the same safety information for free.

The [condition tiles](docs/ios/conditions.jpg) show wind, visibility, cloud cover and precipitation. Open the [hourly chart](docs/ios/hourly-chart.jpg) to switch between temperature and precipitation chance.

**Highlights** opens with short weather headlines. Tap any row for its chart, numbers and sources. **Show all** restores every report, including **Forecast vs later model**. **Calm** keeps the main reading and active risks in view.

- **Plan a cold night.** See pipe and heater precautions, layers for the morning and a sub-zero outlook for Dal Lake. No ice safety, flight, school, road or gondola status is inferred.
- **Plan a trip.** Compare morning and evening departures, check the example NH-44 itinerary, or pin a date for rain backup guidance inside the seven-day outlook. Pins stay on this device.
- **Pick a window.** Compare walking and picnic days, morning and evening light or tonight’s sky. See [the scoring rules and limitations](docs/sources.md#local-planning-rules).
- **Make a guess.** Choose the warmer city at 11 PM IST. The streak measures guesses against the model and allows one missed day.
- **Read the evidence.** A wet window includes a peak and a total. The snow table covers the next 24 hours or seven days. Two different runs for the same period can give a range. It describes a change in the forecast.
- **Check the air.** The private pilot uses CAMS model estimates, not a CPCB station. It shows US and European AQI separately. The indoor comparison stays on your device.
- **Save before leaving.** Sources & offline holds 48 hourly estimates per saved place. An expired pack stays dated for reference. It cannot trigger a new reminder.
- **English only.** The phone, web demo, alerts and glances use English.

## From your phone to your wrist

| Feature | Try it |
| --- | --- |
| **Ask Mausam** | Ask “Rain at 6 PM?” or “What should I pack?” Listen to the answer or check the hourly readings behind it. Supported iPhones use Apple Intelligence to identify the topic. Common questions and all topic buttons work without the model. |
| **Widgets** | Small, medium and large Home Screen layouts plus circular, inline and rectangular accessories. The large layout includes a 24-hour temperature curve, precipitation bars and US AQI when available. |
| **Apple Watch** | Check current conditions, the forecast change summary and twelve hourly estimates from the paired iPhone. Circular, inline and rectangular complications share the same expiry. |
| **Day planner** | Export an attributed story or feed card. Choose reminders for up to three towns in the private pilot. iOS decides when background checks run. Start a departure countdown manually on supported iPhones. |
| **Sky wallpapers** | Export a still of your selected sky, or [download six wallpapers](docs/wallpapers) for free. |

[Screenshot drafts and release checks](docs/release.md) · [Apple platform setup, research and limitations](docs/apple-experience.md) · [Source availability](docs/sources.md)

## iPhone first

The Flutter prototype targets iOS 15+. On a Mac with Flutter, Xcode 26 or later and the iOS and watchOS platforms installed, run the following from a checkout.

```sh
cd apps/mobile
flutter pub get --enforce-lockfile
open -a Simulator
flutter run
```

For real hourly model forecasts, follow the [private Open-Meteo setup](apps/mobile/README.md#private-forecast-pilot). The private writer defaults to two cities. [Regional and radar settings](docs/development.md) are for personal, noncommercial testing. Native Apple additions still need Xcode and device verification. The iPhone app is in development. Android is planned next.

## Web demo

With Docker Compose installed, run the following and open [localhost:3000](http://localhost:3000). Select **6 PM** on the hourly forecast to preview rain, then choose **Back to now**.

```sh
git clone https://github.com/Iamishfaq07/WEATHER.git
cd WEATHER
docker compose up --build
```

[![Mausam JK web demo showing the Srinagar forecast, hourly chart and seven-day outlook](docs/web.jpg)](docs/web.jpg)

Open [the project tour](http://localhost:3000/about) for iPhone screens, privacy and source notes. Try **Ask Mausam** under **Plan the day** with “Rain at 7 PM?” or “Visibility for school?” The answer uses the selected forecast. Your question stays in the browser.

The web demo uses Next.js and FastAPI. See [local setup and tests](docs/development.md) for a Docker-free workflow, API documentation and offline checks.

## Contributors

- [Ishfaq Ahmad Bhat](https://github.com/Iamishfaq07) (@Iamishfaq07) — project specification and product direction

Help test the app on iPhone, improve accessibility or suggest a location with a reliable forecast source. See [how to contribute](CONTRIBUTING.md) or [open an issue](https://github.com/Iamishfaq07/WEATHER/issues/new).

[Design research](docs/ios-design.md) · [Screenshots](docs/ios) · [Sharing image](docs/social-preview.jpg) · [Watch the dial in motion](docs/mausam-jk.mp4)

## License and weather data

Copyright © 2026 Ishfaq Ahmad Bhat. The code is available under the [MIT License](LICENSE). Keep the copyright and permission notice with copies or substantial portions of the software.

The iPhone app bundles [Fraunces](https://github.com/undercasetype/Fraunces) under the [SIL Open Font License](apps/mobile/fonts/OFL.txt).

The optional pilot uses [Open-Meteo](https://open-meteo.com/) data under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). CAMS via Open-Meteo supplies the air model. Weather data by RainViewer for past radar only. Local coverage is unverified. The free services have use restrictions and the MIT license covers code only. See [source notes](docs/sources.md) for transformations, provider terms and coverage.
