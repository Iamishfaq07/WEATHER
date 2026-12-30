# Mausam JK on iPhone

See the [follow-up study of widgets, the Watch, AI and wallpapers](apple-experience.md).

## Research and product decisions

Reviewed the following first-party guides, product pages and App Store descriptions. This is desk research. On-device usability testing is still needed.

| Reference | What stood out | Decision for J&K |
| --- | --- | --- |
| [Apple Weather on iPhone](https://support.apple.com/guide/iphone/check-the-weather-iph1ac0b35f/ios) | Swipe across hours, tap for details, adjust units. Feature availability varies by region. | Place the current temperature inside a dial spanning 24 hours. Use seven supported daily intervals. Hide unsupported minute rain, radar and station readings. |
| [Apple charts](https://developer.apple.com/design/human-interface-guidelines/charts) and [layout](https://developer.apple.com/design/human-interface-guidelines/layout) | State the takeaway first and keep related information together. | One rain window below the dial with the total, peak chance and source. |
| [Met Office forecast guide](https://www.metoffice.gov.uk/weather/guides/what-does-this-forecast-mean) | Chance and amount answer different questions. | Separate the two and name the interval. |
| [Apple materials](https://developer.apple.com/design/human-interface-guidelines/materials) | Glass is intended for navigation and controls. Standard materials separate content. | Anchor navigation on a dark gradient. Dim the sky as the chart scrolls into view. Avoid repeated expensive blur effects on every row. |
| [Apple accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) | Default 44 pt control size, scalable type, meaningful contrast and alternatives to color. | Use large tap areas, explicit condition names for assistive technology, numeric range labels and adaptable layouts. Check contrast in all sky states on hardware before release. |
| [CARROT](https://www.meetcarrot.com/weather/) and [App Store](https://apps.apple.com/us/app/carrot-weather-alerts-radar/id961390574) | Current, hourly and daily conditions are easily scanned, with deeper information on tap. | Tap the change summary for the actual revised hours. Keep the first view short. Do not rely on humor for safety information. |
| [Weathergraph](https://weathergraph.app/) and [App Store](https://apps.apple.com/us/app/weathergraph-weather-widget/id1501958576) | A shared time axis shows patterns like the end of a rain event. | Align hourly times, conditions and temperatures. Show a common temperature scale across days. Avoid depicting an unsupported rain intensity or precise stop time. |
| [Windy](https://apps.apple.com/us/app/windy-com-weather-radar/id1161387262) | Forecast model comparison and station observations are distinct. | Give the estimate a visible source and date. Never present sample data as a reading or compare two revisions as independent models. |

## Why the local experience differs

The opening view should answer when rain moves, whether an official instruction applies, and where to check it. The Srinagar sample shifts rain from 8 PM to 6 PM. The Jammu sample removes that rain window. Neither scenario establishes road status. Separate local reports and official links, and keep cancellation history out of active warnings.

The sky follows the selected forecast hour. The pilot uses the provider’s day and night flag. The demo uses a fixed 6 AM to 7 PM daylight window in IST. The dashboard interpolates a vector sky using local time. Chinar leaves, mist, warm steam and reflected light respond to the forecast. First light and blue hour describe palettes, not computed sunrise or sunset. Three generated textures are retained for wallpapers. Flutter draws the moon, stars, precipitation and clear-day sun. The effects illustrate condition categories. Particle speed and density are decorative.

Use a static frame when Reduce Motion is enabled and a neutral background when pilot data is missing or expired. Dismiss the hourly chart to return to the current hour. The two pilot places are manual selections. Default use needs no permissions. Only enabling a reminder requests notification permission.

## Reading the forecast

The dial starts with the first forecast hour at the lower left. Move clockwise through 24 groups of marks. The gap at the bottom separates the two ends so the last hour cannot wrap into the first. Tap the outer marks to jump directly to an hour. The center opens a larger chart. The list still scrolls from the center and outside the ring.

The marks suggest the forecast condition. Saffron and lilac distinguish clearer days and nights, cyan indicates wet weather and violet indicates thunderstorms. The dial also shows icons and names the selected condition in text. The embroidery-inspired rosette on the Ask button reappears in the phone and watch icons. [Fraunces](../apps/mobile/fonts/OFL.txt) is bundled for offline use.

The strip reads from left to right, one mark per upcoming hour. The heights distinguish low chance, possible precipitation, measurable precipitation and snow. They do not encode volume. A tall amber cursor marks the selected interval. The summary gives the actual model amount and probability in text. Selecting 6 PM shows 6–7 PM in the strip. The conditions panel and hourly detail show the hour **ending** at 6 PM. Only readings available for that hour appear.

The temperature curve below the dial covers all 24 estimates. The points and labels adapt to the selected hour and text size. Both charts use the same interpolation, bounded by adjacent estimates. The fine lines below the curve are decoration. They carry no additional forecast information.

The city picker uses a still sky for each location. In the private pilot it only shows a temperature when that city has a current estimate. The seven-day sheet uses the same temperature range across the week, so switching days keeps the comparison scale fixed.

## Device checks before beta

- Test a small iPhone and a Dynamic Island model at default and large text sizes. Run VoiceOver, Increase Contrast, Reduce Motion and Reduce Transparency. Check screen edges and the software home indicator.
- On a device set to a non-Indian time zone, verify that the 6 PM change still renders at 6 PM IST. Test offline launch and city persistence.
- Verify bulletin scope and original agency destinations before enabling any live notice. Review both place names and weather descriptions with residents.
