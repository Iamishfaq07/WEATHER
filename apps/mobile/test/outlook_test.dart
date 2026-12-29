import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/assistant.dart';
import 'package:mausam_jk/companion.dart';
import 'package:mausam_jk/outlook.dart';
import 'package:mausam_jk/weather.dart';
import 'package:mausam_jk/wallpapers.dart';
import 'package:mausam_jk/atmosphere.dart';

import 'pilot_test.dart' show sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Forecast city;
  String temp(int n) => '$n°';
  setUpAll(() async {
    city = (await Forecast.load()).first;
  });
  test('IST epoch, expiry, units and pilot isolation on Apple surfaces', () {
    final card = jsonDecode(
      cardPayload(city, (n) => '${(n * 1.8 + 32).round()}°'),
    );
    expect(card['temperature'], '64°');
    expect(card['hours'].length, 24);
    expect(card['stamp'], '27 Mar 2026 · 10:00 AM IST');
    expect(card['hours'][8]['icon'], 'cloud.rain.fill');
    expect(
      card['start'],
      DateTime.utc(2026, 3, 27, 4, 30).millisecondsSinceEpoch ~/ 1000,
    );
    expect(card['end'] - card['start'], 3600);
    expect(cardPayload(null, temp), '');
    final pilot = jsonDecode(cardPayload(Forecast(sample()), temp));
    expect(pilot['demo'], false);
    expect(pilot.containsKey('reports'), false);
    expect(pilot['hours'][0]['probability'], 90);
  });
  test('local and model topics only select grounded forecast answers', () {
    expect(routeQuestion('Baarish?', city), Topic.precipitation);
    expect(
      routeQuestion('What should I expect?', city, model: 'wind'),
      Topic.wind,
    );
    expect(
      routeQuestion('Is the road safe?', city, model: 'dryWindow'),
      Topic.unsupported,
    );
    expect(routeQuestion('Will it rain in Jammu?', city), Topic.unsupported);
    expect(
      routeQuestion('weather', city, model: 'flood predicted'),
      Topic.unsupported,
    );
    final outlook = Outlook(city, temp);
    expect(outlook.precipitation, contains('6 PM through 7 PM'));
    expect(outlook.outside.map((h) => h.time.hour), [10, 11]);
    expect(outlook.describe(Topic.temperature), contains('22°'));
    expect(outlook.describe(Topic.changes), contains('8 PM'));
  });
  test('decision answers carry provenance and refuse unsupported places', () {
    final out = Outlook(city, temp);
    expect(out.describe(Topic.air), contains('Fictional demo'));
    expect(out.describe(Topic.timing), contains('IST'));
    expect(
      routeQuestion('Snow in Gulmarg?', city, model: 'precipitation'),
      Topic.unsupported,
    );
    expect(routeQuestion('Is the flight cancelled?', city), Topic.unsupported);
  });
  test('no daylight suggestion in snow or above threshold, expired answers withheld', () {
    final source = sample();
    final hourly = source['hourly'] as List;
    for (final h in hourly) {
      h['night'] = false;
    }
    expect(Outlook(Forecast(source), temp).outside, isEmpty);
    for (final h in hourly) {
      h['condition'] = 'sunny';
      h['probability'] = 30;
    }
    final outlook = Outlook(Forecast(source), temp);
    expect(outlook.outside, isEmpty);
    for (final t in Topic.values) {
      expect(outlook.describe(t), contains('expired'));
    }
  });
  test(
    'hour-specific questions respect midnight and packing uses current values',
    () {
      final outlook = Outlook(city, temp);
      expect(outlook.requestedHour('6 pm')?.time.hour, 18);
      expect(outlook.requestedHour('12:00 am')?.time.day, 28);
      expect(
        outlook.describe(
          Topic.precipitation,
          at: outlook.requestedHour('Rain at 6pm?'),
        ),
        contains('Rain, 16°'),
      );
      expect(routeQuestion('What should I wear?', city), Topic.packing);
      expect(outlook.describe(Topic.packing), contains('sun protection'));
    },
  );
  testWidgets(
    'assistant accepts typed questions when Apple Intelligence is unavailable',
    (t) async {
      await t.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(child: AskSheet(Outlook(city, temp))),
        ),
      );
      await t.enterText(find.byType(CupertinoTextField), 'When will it rain?');
      await t.tap(find.byIcon(CupertinoIcons.arrow_up_circle_fill));
      await t.pumpAndSettle();
      expect(find.textContaining('6 PM through 7 PM'), findsOneWidget);
      await t.dragUntilVisible(
        find.text('Time outside'),
        find.byType(ListView),
        const Offset(0, -140),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Time outside'));
      await t.pumpAndSettle();
      expect(find.textContaining('Try 10 AM'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'wallpapers can be selected independently with no pilot estimate',
    (t) async {
      await t.pumpWidget(const CupertinoApp(home: Wallpapers(null)));
      await t.pumpAndSettle();
      expect(find.text('Forecast'), findsNothing);
      await t.tap(find.text('Moonlight'));
      await t.pumpAndSettle();
      expect(t.widget<WallpaperSky>(find.byType(WallpaperSky)).night, isTrue);
      expect(t.takeException(), isNull);
    },
  );
}
