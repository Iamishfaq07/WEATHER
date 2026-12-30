# Weather on iPhone, Apple Watch and the Lock Screen

## Research findings

This review covers first-party platform documentation and the product pages linked below. It identifies design patterns and technical limits. It does not establish forecast accuracy or report a user study.

| Question | Evidence | Decision for Mausam JK |
| --- | --- | --- |
| What deserves space on the first screen? | [Apple Weather](https://support.apple.com/guide/iphone/check-the-weather-iph1ac0b35f/ios) lets people move from current conditions to individual hours. [Weathergraph](https://weathergraph.app/) helps people find breaks in rain. | Keep temperature prominent. Give the next wet hour or daily peak a shortcut into a briefing. Show the actual neighboring hours with the answer. |
| What belongs on the Lock Screen? | [Weather Up](https://contrast.co/weather-up/) emphasizes interactive Home Screen widgets. [Apple's widget design guide](https://developer.apple.com/design/human-interface-guidelines/widgets) describes different placements, tinting and rendering modes. | Start with a source, city, time and temperature. Use text for the condition in the rectangular family. Use extra width for the twelve-hour forecast band in the medium widget. Avoid communicating urgency through color. |
| How fresh is an offline forecast? | [WidgetKit](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date) budgets reloads dynamically. [WatchConnectivity](https://developer.apple.com/documentation/watchconnectivity/wcsession/updateapplicationcontext(_:)) replaces a previous context with the latest state and can deliver it later. | Send one compact snapshot on launch, selection or refresh. Schedule a separate expiry entry in advance. Check validity on the Watch every minute. Delivery and OS redraw can lag. Never use these surfaces as a warning channel. |
| What is useful on a wrist? | [CARROT](https://www.meetcarrot.com/weather/) offers Watch views and complications. [Apple recommends independent Watch experiences](https://developer.apple.com/documentation/watchos-apps/creating-independent-watchos-apps) when possible. | The two-city pilot depends on an iPhone with a configured source. Keep the paired app readable offline, with the change summary and twelve hourly readings. A standalone feed would need its own provider configuration and refresh tests. |
| How can AI help without changing the forecast? | Apple describes [model availability checks](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models) and [guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation). [DeepSeek JSON output](https://api-docs.deepseek.com/guides/json_mode/) can be blank and a schema alone cannot establish factual accuracy. | On supported devices, use an on-device model to pick one topic. Compute temperatures, times and comparisons directly from the saved forecast. Local matching handles common questions when the model is unavailable. Keep cloud processing disabled until source permissions, validation and budget controls are established. |
| How should a weather wallpaper work? | [Apple's wallpaper guide](https://support.apple.com/en-us/102638) lets people select an image from Photos and customize the Lock Screen. | Export a full-height still through the system share sheet. Keep the clock, app controls, city and data out of the image. Users choose the wallpaper in Settings. |
| How should Flutter and native views coexist? | [Flutter's app extension guide](https://docs.flutter.dev/platform-integration/ios/app-extensions) describes native targets and the order of embedding phases. | The phone renders the main forecast. A small shared Swift model supports WidgetKit and the Watch without starting a Flutter engine in either target. |

## What the assistant can tell you

Try **When will it rain?**, **What changed?**, **What should I pack?**, **Rain at 6 PM?** or **When can I go for a walk?** The selected city and source appear above the answer. Times follow IST, including when the phone is abroad. Exact-hour matching supports whole hours written with AM or PM. The speaker button reads the selected answer aloud and stops on a second tap.

- The demo summary describes the first consecutive run of wet symbols. In the pilot, the timing card groups accumulation intervals and shows the peak. It cannot give minute-level onset or stop times.
- The outdoor suggestion looks for two consecutive daylight readings without fog or wet conditions. It requires precipitation chances below 30% when supplied. The demo uses synthetic hourly probabilities. This is a convenience filter and makes no assessment of travel safety.
- The packing suggestion uses six hourly readings, the current UV index, and a precipitation threshold of 40% where available. The app uses these thresholds as planning preferences. Consult agencies for safety advice.
- With permission, typed questions go to Claude through `POST /ask` and the answer is labelled as written by AI. Otherwise, and whenever that service fails, they stay on the phone. Topic buttons always use the phone. Apple Intelligence requires iOS 26 or later, a supported device and an available on-device model. It can misclassify the question. Tap a topic directly to select it. The model cannot write forecast values or publish alerts.

## Setup and verification

1. Follow [the iPhone build guide](../apps/mobile/README.md). Use Xcode 26 or later with the iOS and watchOS platforms. The phone targets iOS 15+, the widget iOS 16+, and the paired Watch app watchOS 10+.
2. For a signed build, configure the same team for Runner, ForecastWidget, MausamWatch and WatchForecast. Register unique bundle IDs, keep the Watch companion ID aligned with Runner, and enable the same App Group on all four targets. Update the suite in [ForecastCard.swift](../apps/mobile/ios/Glances/ForecastCard.swift) and the [shared entitlements](../apps/mobile/ios/Glances/Mausam.entitlements) together.
3. Launch the phone app and pick a city. Add **Mausam JK** from the widget gallery. Install the companion from the Watch app on the paired iPhone. Open the phone app after pairing to send the latest city, units and forecast.
4. In the private pilot, disconnect just before expiry and confirm that both surfaces stop presenting the estimate as current. Switch cities without a cached estimate and confirm the previous city clears when the new context arrives. The demo always carries a Demo label. Neither surface polls a provider.
5. Check small and large text, tinted widgets, VoiceOver, reduced motion, dark and bright skies, and offline re-entry. Compare **6 PM** in the hourly chart, widget and Watch. Verify spoken output and sharing on hardware. The simulator build alone cannot establish paired-device delivery or model availability.

## Next validation priorities

- Compare rain timing in both cities with dated observations before tuning the outdoor filter.
- Test English questions and local place-name variants with residents. Medical, travel and closure decisions stay outside the assistant.
- Verify all three complication families on paired hardware, including tint, red night display, latency and expiry.

## Reminders and glances

The phone sends 24 hourly rows. Widget colors follow the selected condition until expiry. After expiry the timeline updates the age of the saved issue for up to 23 hours, then asks for a refresh. WidgetKit precomputes current, stale and expiry entries. This contract has only one valid issue hour. The following hours appear in the band, never as refreshed current readings after expiry. No Apple extension contacts a provider. WatchForecast uses shared storage on the watch populated by WatchConnectivity.

In Day planner, notifications require explicit permission and a successful private refresh. Choose presets for up to three towns. Places outside the two-city default require regional data. Each foreground refresh checks those towns. Opting in also requests a BGAppRefreshTask with a 25-minute earliest start. iOS may delay or skip it entirely. The final opt-out cancels pending requests. A task needs the Flutter engine and method channel to become ready before the system deadline. A cold start, force-quit, disabled Background App Refresh or power restrictions can prevent delivery. No push service runs.

The system evaluates the following local rules in IST. A qualifying wet hour among the next three has precipitation chance at least 50% and either 0.2 mm total precipitation or 1 cm snow. Reset requires all hours below 40% chance or below both 0.1 mm and 0.5 cm. The city cooldown is two hours. Quiet hours run from 10 PM to 7 AM IST. Morning runs during the 7 AM hour. Visibility, PM₂.₅ and frost presets have separate release thresholds.

The manual Live Activity requires iOS 16.2+, an enabled device and a countdown ending before forecast expiry. The activity is marked stale at departure. System dismissal can lag. There is no remote update, token server or automatic start. A departure countdown is independent of the estimated weather window.

The story PNG uses 1080 × 1920 with 80 px side insets, 285 px at the top and 350 px reserved at the bottom. The feed PNG uses 1080 × 1350. A second city appears only for the same source mode and issue hour. The iOS share sheet requires a user action.
