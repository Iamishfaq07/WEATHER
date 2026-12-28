import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/atmosphere.dart';
import 'package:mausam_jk/weather.dart';

Hour sample(Sky sky, bool night) => Hour({
  'time': '2026-03-27T04:30:00Z',
  'temperature': 4,
  'condition': sky.name,
  'night': night,
});

void main() {
  testWidgets('day, night and missing conditions render with motion disabled', (
    t,
  ) async {
    for (final sky in Sky.values) {
      for (final night in [false, true]) {
        await t.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: WeatherSky(sample(sky, night)),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byKey(ValueKey((sky, night))), findsOneWidget);
        expect(t.binding.transientCallbackCount, 0);
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: WeatherSky(null),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
  });
  testWidgets('rain animates, then stops when Reduce Motion turns on', (
    t,
  ) async {
    final h = sample(Sky.rain, false);
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: WeatherSky(h),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 120));
    expect(t.binding.transientCallbackCount, greaterThan(0));
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: WeatherSky(h),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount, 0);
  });
}
