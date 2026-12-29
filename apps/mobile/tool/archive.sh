#!/usr/bin/env bash
# Local signed archive only. No provisioning updates, export or upload.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
  echo "A signed iPhone archive requires macOS and Xcode." >&2
  exit 1
fi
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun --sdk watchos --show-sdk-version
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
mkdir -p build/ios/archive
swiftc ios/Glances/ForecastCard.swift test/card_check.swift -o build/ios/card_check
build/ios/card_check

# Prepare a demo build explicitly, even after a private pilot session.
flutter build ios --release --config-only --no-codesign --dart-define=WEATHER_API=
archive="$PWD/build/ios/archive/MausamJK-$(date -u +%Y%m%dT%H%M%SZ).xcarchive"
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" archive
app="$archive/Products/Applications/Runner.app"
test -x "$app/PlugIns/ForecastWidget.appex/ForecastWidget"
test -x "$app/Watch/MausamWatch.app/MausamWatch"
test -x "$app/Watch/MausamWatch.app/PlugIns/WatchForecast.appex/WatchForecast"
for asset in demo.json phrases.json clouds.webp overcast.webp sunbreak.webp; do
  cmp "assets/$asset" "$app/Frameworks/App.framework/flutter_assets/assets/$asset"
done
codesign --verify --deep --strict --verbose=2 "$app"
echo "Verified local fictional demo archive at $archive"
