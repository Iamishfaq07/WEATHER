import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/main.dart';
import 'package:mausam_jk/hour_chart.dart';
import 'package:mausam_jk/pilot.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json sample({String city = 'srinagar', int minute = 0}) {
  final start = DateTime.utc(2025, 3, 26, 18, 30);
  String at(int hours) => start.add(Duration(hours: hours)).toIso8601String();
  return {
    'place_id': city,
    'demo': false,
    'source_id': 'open-meteo-blend-v1',
    'kind': 'model_estimate',
    'retrieved_at': start.add(Duration(minutes: minute)).toIso8601String(),
    'as_of': at(0),
    'valid_until': at(1),
    'elevation_m': 1589,
    'humidity': 82,
    'feels': -5,
    'wind': 4,
    'direction': 'S',
    'visibility': 5.2,
    'uv': 0,
    'hourly': [
      for (int i = 0; i < 24; i++)
        {
          'time': at(i),
          'temperature': -2,
          'condition': 'snow',
          'night': true,
          'probability': 90,
        },
    ],
    'daily': [
      for (int i = 0; i < 7; i++)
        {
          'start': at(i * 24),
          'low': -3,
          'high': 1,
          'condition': 'snow',
          'precipitation_probability': 94,
        },
    ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late Pilot source;
  late String body;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    body = jsonEncode(sample());
    source = Pilot(prefs, 'https://test.invalid', fetch: (url) async => body);
  });
  test('city-scoped cache rejects mismatched and older samples', () async {
    await source.refresh('srinagar');
    expect(source.cached('jammu'), isNull);
    await expectLater(source.refresh('jammu'), throwsFormatException);
    final revised = sample(minute: 20);
    revised['hourly'][2]['condition'] = 'fog';
    body = jsonEncode(revised);
    final next = await source.refresh('srinagar');
    expect(next.changes.single['before'], 'snow');
    expect(next.changes.single['after'], 'fog');
    body = jsonEncode(sample());
    await expectLater(source.refresh('srinagar'), throwsFormatException);
    body = '{}';
    await expectLater(source.refresh('srinagar'), throwsA(anything));
    expect(source.cached('srinagar')!.hours[2].sky, Sky.fog);
  });
  test('rejects incomplete or fictional pilot data', () async {
    final incomplete = sample();
    incomplete['hourly'][3]['time'] = incomplete['hourly'][4]['time'];
    body = jsonEncode(incomplete);
    await expectLater(source.refresh('srinagar'), throwsFormatException);
    final demo = jsonDecode(await rootBundle.loadString('assets/demo.json'));
    body = jsonEncode(demo['srinagar']);
    await expectLater(source.refresh('srinagar'), throwsFormatException);
    expect(source.cached('srinagar'), isNull);
  });
  testWidgets(
    'expired samples never appear as current and no exercise mixes with pilot',
    (t) async {
      final forecasts = (await t.runAsync(Forecast.load))!;
      await source.refresh('srinagar');
      body = 'bad';
      await t.pumpWidget(Mausam(forecasts, prefs, pilot: source));
      await t.pumpAndSettle();
      expect(find.textContaining('Expired'), findsOneWidget);
      expect(find.textContaining('Refresh failed'), findsOneWidget);
      expect(find.text('Now'), findsNothing);
      await t.tap(find.text('Alerts'));
      await t.pumpAndSettle();
      expect(find.text('Live warnings unavailable'), findsOneWidget);
      expect(find.text('Strong winds · Cancelled'), findsNothing);
      await t.tap(find.text('JK Live'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Local reports are unavailable'),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'when offline on first launch never show fictional values in pilot',
    (t) async {
      final forecasts = (await t.runAsync(Forecast.load))!;
      body = 'bad';
      await t.pumpWidget(Mausam(forecasts, prefs, pilot: source));
      await t.pumpAndSettle();
      expect(find.textContaining('No saved forecast'), findsOneWidget);
      expect(find.text('18°'), findsNothing);
      body = jsonEncode(sample());
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(find.text('Snow'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('chart supports hour selection and precipitation', (t) async {
    final data = Forecast(sample());
    await t.pumpWidget(CupertinoApp(home: HourChart(data, (n) => '$n°', 0)));
    await t.pumpAndSettle();
    expect(find.textContaining('12 AM · Thursday'), findsOneWidget);
    await t.tap(find.text('Precipitation'));
    await t.pumpAndSettle();
    expect(find.text('90%'), findsOneWidget);
    await t.drag(
      find.byKey(const ValueKey('hour-chart')),
      const Offset(490, 0),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('11 PM · Thursday'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Previous hour'));
    await t.pumpAndSettle();
    expect(find.textContaining('10 PM · Thursday'), findsOneWidget);
  });
}
