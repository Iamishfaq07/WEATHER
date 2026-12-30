import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/main.dart';
import 'package:mausam_jk/atmosphere.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> start(
    WidgetTester tester, {
    double width = 393,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    SharedPreferences.setMockInitialValues({});
    final forecasts = (await tester.runAsync(Forecast.load))!;
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(Mausam(forecasts, prefs));
    await tester.pumpAndSettle();
  }

  test('IST rendering and matching-hour comparisons', () async {
    final data = await Forecast.load();
    expect(clock(data.first.asOf), '10:00 AM IST');
    expect(data.first.summary, 'Rain at 6 PM instead of 8 PM.');
    expect(data.last.summary, '6 PM changed from rain to cloudy.');
    expect(data.first.days.first.date.hour, 0);
    expect(data.first.hours.last.time.day, 28);
  });

  testWidgets(
    'inspect changes, switch place and unit, read local and alert tabs',
    (tester) async {
      await start(tester);
      expect(find.text('Srinagar'), findsOneWidget);
      Future<void> tap(String label) async {
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
      }

      await tap('Rain at 6 PM instead of 8 PM.');
      expect(find.textContaining('6 PM · Cloudy → Rain'), findsOneWidget);
      await tap('Done');
      await tap('Srinagar');
      await tap('Jammu');
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pumpAndSettle();
      await tap('Use °F and inches');
      expect(find.text('81°'), findsWidgets);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('place'), 'jammu');
      expect(prefs.getBool('fahrenheit'), true);
      await tap('Map & alerts');
      expect(find.text('Live warnings unavailable'), findsOneWidget);
      expect(find.text('J&K Traffic Police'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Across J&K'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      await tester.dragUntilVisible(
        find.text('Clear skies over the Tawi'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      expect(find.text('Clear skies over the Tawi'), findsOneWidget);
      await tester.dragUntilVisible(
        find.textContaining('Cancel · All areas withdrawn'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(
        find.textContaining('Cancel · All areas withdrawn'),
        findsOneWidget,
      );
      await tap('Weather');
      await tester.dragFrom(const Offset(10, 620), const Offset(0, -180));
      await tester.pumpAndSettle();
      await tap('Now');
      expect(find.textContaining('Hourly demo forecast'), findsOneWidget);
      await tap('Done');
      await tap('3 PM');
      expect(find.textContaining('3 PM · Friday'), findsOneWidget);
    },
  );

  testWidgets('dial tracks a drag and resets on demand and on city change', (
    t,
  ) async {
    await start(t);
    Hour? shown() => t.widget<WeatherSky>(find.byType(WeatherSky)).hour;
    final ring = find.byKey(const ValueKey('sky-dial'));
    final firstPoint = t.getCenter(find.text('2pm'));
    final end = t.getCenter(find.text('6pm'));
    final top = t.getTopLeft(ring);
    final gesture = await t.startGesture(firstPoint);
    await gesture.moveTo(Offset.lerp(firstPoint, end, .5)!);
    await t.pump();
    await gesture.moveTo(end);
    await gesture.up();
    await t.pump(const Duration(milliseconds: 500));
    expect(shown()?.sky, Sky.rain);
    expect(shown()?.time.hour, 18);
    expect(t.getTopLeft(ring), top);
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
    expect(shown()?.time.hour, 10);
    await t.tapAt(t.getCenter(find.text('10pm')));
    await t.pumpAndSettle();
    expect(shown()?.time.hour, 22);
    await t.tap(find.text('Srinagar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Jammu'));
    await t.pumpAndSettle();
    expect(shown()?.time.hour, 10);
    expect(find.text('Back to now'), findsNothing);
  });

  testWidgets(
    'all 24 dial marks resolve to their own forecast including midnight',
    (t) async {
      await start(t);
      final rect = t.getRect(find.byKey(const ValueKey('sky-dial')));
      final center = rect.topLeft + Offset(rect.width / 2, rect.width / 2);
      final hours = (await t.runAsync(Forecast.load))!.first.hours;
      for (int i = 0; i < 24; i++) {
        final angle = (138 + 264 * i / 23) * math.pi / 180;
        await t.tapAt(center + Offset.fromDirection(angle, rect.width * .315));
        await t.pump(const Duration(milliseconds: 500));
        final shown = t.widget<WeatherSky>(find.byType(WeatherSky)).hour!;
        expect(shown.time, hours[i].time);
        expect(shown.sky, hours[i].sky);
      }
      await t.tap(find.text('Back to now'));
      await t.pumpAndSettle();
      expect(find.text('Back to now'), findsNothing);
    },
  );

  testWidgets('turning slowly from the first mark leaves the page in place', (
    t,
  ) async {
    await start(t);
    final dial = find.byKey(const ValueKey('sky-dial'));
    final rect = t.getRect(dial);
    final center = rect.topLeft + Offset(rect.width / 2, rect.width / 2);
    Offset point(double i) =>
        center +
        Offset.fromDirection(
          (138 + 264 * i / 23) * math.pi / 180,
          rect.width * .315,
        );
    final finger = await t.startGesture(point(0));
    for (int i = 1; i <= 32; i++) {
      await finger.moveTo(point(i / 4));
      await t.pump(const Duration(milliseconds: 67));
    }
    await finger.up();
    expect(t.getRect(dial), rect);
    expect(t.widget<WeatherSky>(find.byType(WeatherSky)).hour?.time.hour, 18);
    expect(find.text('1.6 mm · 40% chance'), findsOneWidget);
    expect(find.text('92%'), findsWidgets);
    expect(find.text('UV index'), findsNothing);
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
  });

  testWidgets('scrub to rain and dismiss to restore the current sky', (
    t,
  ) async {
    await start(t);
    Sky? shown() => t.widget<WeatherSky>(find.byType(WeatherSky)).hour?.sky;
    expect(shown(), Sky.partly);
    await t.ensureVisible(find.text('Now'));
    await t.pumpAndSettle();
    await t.tap(find.text('Now'));
    await t.pumpAndSettle();
    expect(find.text('Cloud cover'), findsOneWidget);
    expect(find.text('Precipitation'), findsOneWidget);
    expect(find.textContaining('5% chance of precipitation'), findsOneWidget);
    final chart = t.getRect(find.byKey(const ValueKey('hour-chart')));
    await t.tapAt(Offset(chart.left + chart.width * 8 / 23, chart.center.dy));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(shown(), Sky.rain);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(shown(), Sky.partly);
  });

  testWidgets(
    'switch day in the weekly sheet and return to the original forecast',
    (t) async {
      await start(t);
      await t.dragUntilVisible(
        find.text('Today'),
        find.byType(ListView).first,
        const Offset(0, -200),
      );
      await t.ensureVisible(find.text('Today'));
      await t.pumpAndSettle();
      await t.tap(find.text('Today'));
      await t.pumpAndSettle();
      expect(find.text('Friday, 27 Mar 2026'), findsOneWidget);
      await t.tap(find.text('28'));
      await t.pumpAndSettle();
      expect(find.text('Saturday, 28 Mar 2026'), findsOneWidget);
      expect(find.text('Sunny'), findsOneWidget);
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView).first, const Offset(0, 2000));
      await t.pumpAndSettle();
      expect(find.text('Partly cloudy'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'compact phone, large type and rotation keep controls reachable',
    (t) async {
      await start(t, width: 320, scale: 1.5);
      t.view.physicalSize = const Size(320, 568);
      await t.pumpAndSettle();
      await t.tap(find.text('Srinagar'));
      await t.pumpAndSettle();
      expect(find.text('Locations'), findsOneWidget);
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(844, 390);
      t.view.padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
      await t.pumpAndSettle();
      await t.tap(find.text('Map & alerts'));
      await t.pumpAndSettle();
      expect(find.text('Live warnings unavailable'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('small screen and text scale $scale', (tester) async {
      await start(tester, width: 320, scale: scale);
      await tester.drag(find.byType(ListView).first, const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
