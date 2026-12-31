// Opt-in integration check for writer output on disk. No provider requests.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/weather.dart';
import 'package:mausam_jk/field_guide.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('stored pilot can drive the planner without mixing snapshots', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    for (final id in region) {
      final file = File(
        '${const String.fromEnvironment("FIELD_STORE")}/$id.json',
      );
      final raw = jsonDecode(file.readAsStringSync()) as Json;
      final d = Forecast(raw);
      expect(d.demo, isFalse);
      expect(d.id, id);
      expect(d.travel.first.precise, d.hours.first.precise);
      expect(d.guide!['departures'].length, 3);
      expect(d.sites.length, 10);
      if (!d.expired) {
        expect(sinceSeen(d, prefs), isNull);
        expect(
          planQuestion(d, 'Leave at noon and return after 6 hours', false),
          contains('Open-Meteo estimate'),
        );
      }
      raw['travel_hours'][0]['temperature'] += 3;
      expect(() => Forecast(raw), throwsFormatException);
    }
  });
}
