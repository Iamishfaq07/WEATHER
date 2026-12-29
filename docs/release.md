# Preparing the iPhone demo

Mausam JK is an open-source prototype by [Ishfaq Ahmad Bhat](https://github.com/Iamishfaq07). The default build is a fictional walkthrough. Use this checklist for an internal review. Public distribution needs separate sign-off.

## Draft listing

**Mausam JK**<br>
Weather for Jammu & Kashmir

> Turn the sky dial in Srinagar and watch the evening rain arrive. Compare snow in Gulmarg and Sonamarg, check visibility near Banihal or find a dry stretch for a walk. Ask Mausam shows which hours and readings support each answer.
>
> This preview uses fictional forecasts. Try it offline without an account or location permission. Hindi and Urdu are translation previews. Check IMD and SACHET for official warnings and consult travel authorities for road and flight status.

Use the project tour at `/about` to review the privacy and support copy. Verify any eventual public support and privacy URLs before submission.

## Screenshots and walkthrough

[Watch the silent tour](ios/mausam-tour.mp4) · [See the regional map](../apps/web/public/preview/atlas.jpg)

Run on Linux with Flutter 3.50.4, Python 3, FFmpeg with libx264 and drawtext, and the fonts in the [capture guide](../apps/mobile/README.md#reproduce-the-screenshots). Install Noto Sans Arabic and Noto Sans Devanagari for the translation previews.

```sh
cd apps/mobile
flutter pub get --enforce-lockfile
python3 tool/preview.py
```

The script creates `build/store-drafts/Mausam-JK-iPhone-drafts.zip` and `build/store-drafts/mausam-tour.mp4`. It checks all six PNG sizes and the ZIP contents. Use `--reuse` only to encode frames from a completed capture. The six 1320 × 2868 drafts show the morning dial, evening rain, town map, planning cards, Hindi and Urdu. The 1080 × 1920 silent video animates the actual Flutter controls with fictional inputs. The screenshot harness simulates safe areas and substitutes fonts. Capture final marketing images on the intended Apple device or simulator after native review. The video is a project walkthrough and has no App Store approval.

## Local archive on a Mac

Install Xcode 26 or newer with iOS and watchOS support. Follow the [Apple setup](apple-experience.md#setup-and-verification) to align the four bundle identifiers, team, Watch companion reference and App Group. Set up local signing and provisioning. Run from the repository root.

```sh
bash apps/mobile/tool/archive.sh
```

The script checks Flutter and the Swift card contract, clears the private API build setting, then asks Xcode for a signed local demo archive. It checks the embedded widget, Watch app, complication extension, bundled demo assets and signature. Archives stay under `apps/mobile/build/ios/archive`. There is no IPA export, upload or provisioning update.

## Device review before distribution

- Install a clean build in airplane mode. Check both sample cities, the map, the language notice, VoiceOver order, Dynamic Type, Reduce Motion and the brightest sky. Measure frame times on an iPhone while scrubbing and after switching tabs.
- Test a private build separately. Switch between available and missing towns with the network off. Check expiry while the app is open and asleep. Confirm that the phone, widget and Watch stop calling old information current.
- Test reminders with permission denied, three towns enabled, low power mode, a cold start and the final preset disabled. Confirm that no demo reminders fire. Check quiet hours, cooldown, expiry and cancellation on real devices.
- Test Watch complications, tint and night mode. Check the manual Live Activity, device share sheet, story and feed safe areas. Confirm the local assistant fallback with Apple Intelligence unavailable.
- Have native speakers review Hindi, Urdu and any Kashmiri safety copy before treating translations as final. Review [provider terms and privacy](sources.md), including the plan for commercial use. Public radar claims require verified local coverage and redistribution rights.
