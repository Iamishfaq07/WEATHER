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
      await tap('°C');
      await tap('Fahrenheit (°F)');
      expect(find.text('81°'), findsWidgets);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('place'), 'jammu');
      expect(prefs.getBool('fahrenheit'), true);
      await tap('JK Live');
      expect(find.text('Clear skies over the Tawi'), findsOneWidget);
      await tap('Alerts');
      expect(find.text('Live warnings unavailable'), findsOneWidget);
      expect(
        find.textContaining('Cancel · All areas withdrawn'),
        findsOneWidget,
      );
      await tap('Weather');
      await tap('Now');
      expect(find.textContaining('Hourly demo forecast'), findsOneWidget);
      await tap('Done');
      await tester.drag(find.byType(ListView).last, const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(find.text('6 PM'), findsOneWidget);
    },
  );

  testWidgets('scrub to rain and dismiss to restore the current sky', (
    t,
  ) async {
    await start(t);
    Sky? shown() => t.widget<WeatherSky>(find.byType(WeatherSky)).hour?.sky;
    expect(shown(), Sky.partly);
    await t.tap(find.text('Now'));
    await t.pumpAndSettle();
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
      await t.tap(find.text('Today'));
      await t.pumpAndSettle();
      expect(find.text('Friday, 27 Mar 2026'), findsOneWidget);
      await t.tap(find.text('28'));
      await t.pumpAndSettle();
      expect(find.text('Saturday, 28 Mar 2026'), findsOneWidget);
      expect(find.text('Sunny'), findsOneWidget);
      await t.tap(find.text('Done'));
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
      await t.tap(find.text('Alerts'));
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
