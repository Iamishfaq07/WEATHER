# Contributing to Mausam JK

Start with the bundled demo. It works without API keys or location permission.

## Try a small test

- In Srinagar, open the hourly chart, drag to 6 PM and check that rain appears. Dismiss the chart and verify that the original sky returns.
- Enable Reduce Motion and repeat. Check the text against bright clouds and the dark sky with a larger font size.
- Switch to Jammu, choose Fahrenheit and reopen offline. Check that both preferences survive.

[Report a problem](https://github.com/Iamishfaq07/WEATHER/issues/new) with the app version or commit, device, OS, city, demo or pilot mode, steps, expected behavior and what happened. Crop private information from screenshots. For a new place, include its local name, district and a link to a suitable data source.

## Submit a change

1. Fork the repo and create a branch for one change.
2. Follow the [Flutter setup](apps/mobile/README.md) or [web and API setup](docs/development.md). Keep sample forecasts fictional and distinguish model estimates from agency information.
3. Run the checks for the area you changed. For Flutter, run `flutter analyze` and `flutter test`. For shared data, regenerate fixtures and contracts as described in the web guide.
4. Open a pull request with the reason for the change, your test results and screenshots for visual changes. Leave out credentials, local pilot data and build outputs.

By contributing, you agree to make your contribution available under the [MIT License](LICENSE). For data or assets from others, document the source and reuse terms.
