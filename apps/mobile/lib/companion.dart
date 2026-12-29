import 'dart:convert';

import 'package:flutter/services.dart';

import 'weather.dart';

const companion = MethodChannel('in.mausamjk/companion');

String _symbol(Hour h) => switch (h.sky) {
  Sky.sunny => h.night ? 'moon.stars.fill' : 'sun.max.fill',
  Sky.partly => h.night ? 'cloud.moon.fill' : 'cloud.sun.fill',
  Sky.cloudy => 'cloud.fill',
  Sky.rain => 'cloud.rain.fill',
  Sky.storm => 'cloud.bolt.rain.fill',
  Sky.snow => 'cloud.snow.fill',
  Sky.freezing => 'cloud.sleet.fill',
  Sky.drizzle => 'cloud.drizzle.fill',
  Sky.fog => 'cloud.fog.fill',
};

// The domain model represents IST wall time on a UTC clock. Undo that shift
// so WidgetKit can schedule expiry independently of the device time zone.
int epoch(DateTime wall) =>
    wall.subtract(const Duration(minutes: 330)).millisecondsSinceEpoch ~/ 1000;

String cardPayload(Forecast? data, String Function(int) temp) {
  if (data == null) return '';
  final now = data.hours.first;
  final day = data.days.first;
  return jsonEncode({
    'city': data.city,
    'demo': data.demo,
    'unit': temp(0) == '32°' ? '°F' : '°C',
    'retrieved': epoch(data.retrieved ?? data.asOf),
    'aqi': data.air?['us_aqi'],
    'airSource': data.air == null
        ? null
        : data.demo
        ? 'Fictional'
        : 'CAMS model estimate, not a CPCB station · ${clock(ist(data.air!['retrieved_at']))}',
    'window': data.cards
        .where((v) => v['key'] == 'timing')
        .firstOrNull?['title'],
    'start': epoch(data.asOf),
    'end': epoch(data.expires),
    'stamp': '${date(data.asOf)} · ${clock(data.asOf)}',
    'condition': now.sky.describe(now.night),
    'icon': _symbol(now),
    'temperature': temp(now.temperature),
    'range': 'H: ${temp(day.high)}   L: ${temp(day.low)}',
    'summary': data.summary,
    'hours': [
      for (final h in data.hours)
        {
          'time': hour(h.time),
          'temperature': temp(h.temperature),
          'icon': _symbol(h),
          'probability': h.probability,
          'degrees': h.temperature,
          'amount': h.precipitation,
          'snow': h.snow,
        },
    ],
  });
}

Future<void> syncCard(Forecast? data, String Function(int) temp) async {
  try {
    await companion.invokeMethod<void>('sync', cardPayload(data, temp));
  } on MissingPluginException {
    // No paired Apple surfaces in Flutter widget tests.
  } on PlatformException {
    // A failed sync must never block the forecast.
  }
}
