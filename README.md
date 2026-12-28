<h1 align="center">Mausam JK</h1>
<p align="center"><strong>An open-source weather app for Jammu &amp; Kashmir</strong><br>
Turn the dial to see the next 24 hours in Srinagar and Jammu.</p>

<p align="center">
  <a href="apps/mobile/README.md">Run on iPhone</a> ·
  <a href="#web-demo">Try the web demo</a> ·
  <a href="docs/wallpapers">Wallpapers</a> ·
  <a href="docs/sources.md">Weather data</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="LICENSE">MIT license</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/ios/sky.jpg">
    <img src="docs/ios/sky.gif" width="920" alt="Three Flutter previews of Srinagar showing falling rain, a partly cloudy day and drifting snow">
  </picture>
  <br><sub>Flutter previews with sample conditions and simulated phone frames · <a href="docs/ios/sky.jpg">Still image</a></sub>
</p>

## Will it rain before you get home?

In the Srinagar demo, the previous forecast put rain at **8 PM**. The update brings it forward to **6 PM**. [Turn the dial](docs/ios/dial.gif) clockwise to **6 PM**. The sky fills with rain, the temperature falls to 16° and the point on the curve moves with you. Tap the temperature to open the detailed chart, or tap **Back to now** to return to the morning.

<p align="center">
  <img src="docs/ios/dial.jpg" width="29%" alt="The dial turned to 6 PM, with rain and a reading of 16 degrees">
  <img src="docs/ios/assistant.jpg" width="29%" alt="Ask Mausam explains the rain forecast and highlights the relevant hours">
  <img src="docs/ios/outlook.jpg" width="29%" alt="One scale for all seven days with highs, lows and precipitation chances">
</p>

- **Compare two cities.** Tap the city name for [both forecasts](docs/ios/locations.jpg). Tap a day to [compare the week](docs/ios/week.jpg).
- **Check what changed.** Compare matching hours across forecasts, with all times shown in IST.
- **See the selected weather.** The iPhone app draws rain, snow, fog, clouds and clear skies. Reduce Motion keeps the effects still.
- **Use it offline.** The demo opens without an account or location access. The iPhone pilot saves the last forecast and marks expired estimates.
- **Check the source.** Find the estimate time and links to official warnings. Weather models and local reports appear separately.

**The default app uses fictional data.** The sample forecasts, reports and alert exercises are for exploration only. For travel and safety decisions, consult [IMD](https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php) and [NDMA SACHET](https://sachet.ndma.gov.in/).

## From your phone to your wrist

| Feature | Try it |
| --- | --- |
| **Ask Mausam** | Ask “Rain at 6 PM?” or “What should I pack?” Listen to the answer or check the hourly readings behind it. Supported iPhones use Apple Intelligence to identify the topic. Common questions and all topic buttons work without the model. |
| **Widgets** | Add a small or medium forecast to the Home Screen, or an inline or rectangular widget to the Lock Screen. The phone supplies the city, units and timestamp. |
| **Apple Watch** | Check current conditions, the forecast change summary and twelve hourly estimates from the paired iPhone. Expired estimates prompt a refresh on the phone. |
| **Sky wallpapers** | Export a still of your selected sky, or [download six wallpapers](docs/wallpapers) for free. |

[Apple platform setup, research and limitations](docs/apple-experience.md) · [Source availability](docs/sources.md)

## iPhone first

The Flutter prototype targets iOS 15+. On a Mac with Flutter, Xcode 26 or later and the iOS and watchOS platforms installed, run the following from a checkout.

```sh
cd apps/mobile
flutter pub get --enforce-lockfile
open -a Simulator
flutter run
```

For real hourly model forecasts, follow the [private Open-Meteo setup](apps/mobile/README.md#private-forecast-pilot). This two-city pilot is for personal, noncommercial testing. The iPhone app is in development. Android is planned next.

## Web demo

With Docker Compose installed, run the following and open [localhost:3000](http://localhost:3000). Select **6 PM** on the hourly forecast to preview rain, then choose **Back to now**.

```sh
git clone https://github.com/Iamishfaq07/WEATHER.git
cd WEATHER
docker compose up --build
```

[![Mausam JK web demo showing the Srinagar forecast, hourly chart and seven-day outlook](docs/web.jpg)](docs/web.jpg)

The web demo uses Next.js and FastAPI. See [local setup and tests](docs/development.md) for a Docker-free workflow, API documentation and offline checks.

## Contributors

- [Ishfaq Ahmad Bhat](https://github.com/Iamishfaq07) (@Iamishfaq07) — project specification and product direction

Help test the app on iPhone, improve accessibility or suggest a location with a reliable forecast source. See [how to contribute](CONTRIBUTING.md) or [open an issue](https://github.com/Iamishfaq07/WEATHER/issues/new).

[Design research](docs/ios-design.md) · [Screenshots](docs/ios) · [Sharing image](docs/social-preview.jpg) · [Watch the dial in motion](docs/mausam-jk.mp4)

## License and weather data

Copyright © 2026 Ishfaq Ahmad Bhat. The code is available under the [MIT License](LICENSE). Keep the copyright and permission notice with copies or substantial portions of the software.

The iPhone app bundles [Fraunces](https://github.com/undercasetype/Fraunces) under the [SIL Open Font License](apps/mobile/fonts/OFL.txt).

The optional pilot uses [Open-Meteo](https://open-meteo.com/) data under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See [source notes](docs/sources.md) for transformations, provider terms and coverage.
