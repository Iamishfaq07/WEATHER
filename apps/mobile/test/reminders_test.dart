import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/weather.dart';
import 'package:mausam_jk/morning.dart';
import 'package:mausam_jk/reminders.dart';

import 'pilot_test.dart' show sample;

Forecast model(int hour, {int probability = 50, num rain = .2, num snow = 0}) {
  final raw = sample();
  String stamp(int i) =>
      DateTime.parse(sample()['as_of'])
          .add(Duration(hours: hour + i))
          .toIso8601String();
  raw['retrieved_at'] = stamp(0);
  raw['as_of'] = stamp(0);
  raw['valid_until'] = stamp(1);
  for (final (i, h) in (raw['hourly'] as List).indexed) {
    h['time'] = stamp(i);
    h['probability'] = probability;
    h['precipitation_mm'] = rain;
    h['snowfall_cm'] = snow;
  }
  return Forecast(raw);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('rain thresholds, quiet hours, cooldown and hysteresis', () {
    final state = <String, dynamic>{};
    String? check(Forecast f) => evaluate(f, f.asOf, {Preset.wet}, state);
    expect(check(model(6)), isNull);
    expect(check(model(7, probability: 49)), isNull);
    expect(check(model(7, rain: .19)), isNull);
    expect(check(model(7)), isNotNull);
    expect(check(model(8, probability: 20)), isNull);
    expect(check(model(8)), isNull);
    expect(check(model(9, snow: 1, rain: 0)), isNotNull);
    expect(check(model(10, probability: 48)), isNull);
    expect(check(model(12)), isNull);
    expect(check(model(13, rain: 0)), isNull);
    expect(check(model(22)), isNull);
    final m = model(17);
    expect(evaluate(m, m.expires, {Preset.morning, Preset.wet}, state), isNull);
  });
  test('morning and frost are independent presets', () {
    final f = model(7);
    expect(evaluate(f, f.asOf, {Preset.morning}, {}), contains('°C'));
    expect(evaluate(f, f.asOf, {Preset.frost}, {}), contains('freezing'));
  });
  test('fictional demo stays silent and share sizes match', () async {
    final cities = await Forecast.load();
    final f = cities.first;
    expect(evaluate(f, f.asOf, Preset.values.toSet(), {}), isNull);
    expect(matching(f, cities.last), true);
    expect(matching(f, model(10)), false);
    expect(caption(f), contains('Fictional'));
    for (final story in [true, false]) {
      final png = ByteData.sublistView(
        await morning(f, cities.last, story: story),
      );
      expect(png.getUint32(16), 1080);
      expect(png.getUint32(20), story ? 1920 : 1350);
    }
  });
}
