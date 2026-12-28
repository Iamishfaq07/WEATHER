<h1 align="center">Mausam JK</h1>
<p align="center"><strong>An open-source weather app for Jammu &amp; Kashmir</strong><br>
Explore the next 24 hours in Srinagar and Jammu. Watch the sky change as you drag through the forecast.</p>

<p align="center">
  <a href="apps/mobile/README.md">Run on iPhone</a> ·
  <a href="#web-demo">Try the web demo</a> ·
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

In the Srinagar demo, the previous forecast put rain at **8 PM**. The update brings it forward to **6 PM**. Tap the change summary to see which hours shifted, then tap **Now** and drag the chart to 6 PM. Rain starts falling behind the forecast. Keep going to midnight for clear skies.

<p align="center">
  <img src="docs/ios/hourly-chart.jpg" width="29%" alt="Rain at 6 PM on the interactive temperature chart">
  <img src="docs/ios/jammu.jpg" width="29%" alt="Sunny Jammu with hourly temperatures and seven-day ranges">
  <img src="docs/ios/night.jpg" width="29%" alt="Jammu at night with a crescent moon and stars">
</p>

- **Check what changed.** Compare matching hours across forecasts, with all times shown in IST.
- **See the selected weather.** The iPhone app draws rain, snow, fog, clouds and clear skies. Reduce Motion keeps the effects still.
- **Use it offline.** The demo opens without an account or location access. The iPhone pilot saves the last forecast and marks expired estimates.
- **Check the source.** Find the estimate time and links to official warnings. Weather models and local reports appear separately.

**The default app uses fictional data.** The sample forecasts, reports and alert exercises are for exploration only. For travel and safety decisions, consult [IMD](https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php) and [NDMA SACHET](https://sachet.ndma.gov.in/).

## iPhone first

The Flutter prototype targets iOS 15+. On a Mac with Flutter, Xcode and an iOS simulator installed, run the following from a checkout.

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

[Design research](docs/ios-design.md) · [Screenshots](docs/ios) · [Sharing image](docs/social-preview.jpg) · [13-second demo video](docs/mausam-jk.mp4)

## License and weather data

Copyright © 2026 Ishfaq Ahmad Bhat. The code is available under the [MIT License](LICENSE). Keep the copyright and permission notice with copies or substantial portions of the software.

The optional pilot uses [Open-Meteo](https://open-meteo.com/) data under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See [source notes](docs/sources.md) for transformations, provider terms and coverage.
