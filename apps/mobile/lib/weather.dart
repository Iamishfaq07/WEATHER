import 'dart:convert';

import 'package:flutter/services.dart';

typedef Json = Map<String, dynamic>;
const places = ['srinagar', 'jammu'];
const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// Format the wall clock in IST even on a phone set to a different time zone.
DateTime ist(String time) =>
    DateTime.parse(time).toUtc().add(const Duration(hours: 5, minutes: 30));
String date(DateTime time) =>
    '${time.day} ${months[time.month - 1]} ${time.year}';
String hour(DateTime time) =>
    '${(time.hour + 11) % 12 + 1} ${time.hour < 12 ? 'AM' : 'PM'}';
String clock(DateTime time) =>
    '${(time.hour + 11) % 12 + 1}:${time.minute.toString().padLeft(2, '0')} ${time.hour < 12 ? 'AM' : 'PM'} IST';
String titleCase(String s) => s[0].toUpperCase() + s.substring(1);

enum Sky {
  sunny('Sunny'),
  partly('Partly cloudy'),
  cloudy('Cloudy'),
  rain('Rain');

  final String label;
  const Sky(this.label);
  String describe(bool night) => night && this == Sky.sunny ? 'Clear' : label;
}

class Hour {
  Hour(Json j)
    : time = ist(j['time']),
      temperature = j['temperature'],
      sky = Sky.values.byName(j['condition']);
  final DateTime time;
  final int temperature;
  final Sky sky;
  bool get night => time.hour >= 19 || time.hour < 6;
}

class Day {
  Day(Json j)
    : date = ist(j['start']),
      low = j['low'],
      high = j['high'],
      rain = j['precipitation_probability'],
      sky = Sky.values.byName(j['condition']);
  final DateTime date;
  final int low, high, rain;
  final Sky sky;
}

class Forecast {
  Forecast(Json j)
    : id = j['place_id'],
      asOf = ist(j['as_of']),
      expires = ist(j['valid_until']),
      hours = (j['hourly'] as List).map((v) => Hour(v)).toList(),
      days = (j['daily'] as List).map((v) => Day(v)).toList(),
      changes = (j['comparison']['changes'] as List).cast<Json>(),
      baseline = ist(j['comparison']['baseline']),
      reports = (j['reports'] as List).cast<Json>(),
      history = (j['exercise_history'] as List).cast<Json>(),
      humidity = j['humidity'],
      wind = j['wind'],
      direction = j['direction'],
      feels = j['feels'],
      uv = j['uv'],
      visibility = j['visibility'] {
    if (j['demo'] != true ||
        !places.contains(id) ||
        hours.length != 24 ||
        days.length != 7) {
      throw const FormatException('Expected a complete pilot example');
    }
  }
  final String id, direction;
  final DateTime asOf, expires, baseline;
  final int humidity, wind, feels, uv, visibility;
  final List<Hour> hours;
  final List<Day> days;
  final List<Json> changes, reports, history;
  String get city => titleCase(id);
  String get summary {
    if (changes.isEmpty) return 'No changes in the overlapping hours.';
    final added = changes.where((c) => c['after'] == 'rain');
    final gone = changes.where((c) => c['before'] == 'rain');
    if (added.isNotEmpty && gone.isNotEmpty) {
      final start = ist(added.first['time']);
      final old = ist(gone.first['time']);
      return 'Rain at ${hour(start)} instead of ${hour(old)}.';
    }
    final first = changes.first;
    return '${hour(ist(first['time']))} changed from ${Sky.values.byName(first['before']).label.toLowerCase()} to ${Sky.values.byName(first['after']).label.toLowerCase()}.';
  }

  static Future<List<Forecast>> load() async {
    final json = jsonDecode(await rootBundle.loadString('assets/demo.json'));
    return [for (final id in places) Forecast(json[id])];
  }
}
