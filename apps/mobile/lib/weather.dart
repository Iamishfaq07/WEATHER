import 'dart:convert';

import 'package:flutter/services.dart';

typedef Json = Map<String, dynamic>;
const region = [
  'srinagar',
  'jammu',
  'gulmarg',
  'sonamarg',
  'pahalgam',
  'patnitop',
  'banihal',
  'kupwara',
];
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
  rain('Rain'),
  snow('Snow'),
  fog('Fog'),
  drizzle('Drizzle'),
  freezing('Freezing precipitation'),
  storm('Thunderstorm');

  final String label;
  const Sky(this.label);
  String describe(bool night) => night && this == Sky.sunny ? 'Clear' : label;
}

class Hour {
  Hour(Json j)
    : precise = j['temperature_c'],
      wind = j['wind_kmh'],
      bearing = j['wind_from_deg'],
      apparent = j['apparent_c'],
      clouds = j['cloud_cover'],
      rain = j['rain_mm'],
      snow = j['snowfall_cm'],
      precipitation = j['precipitation_mm'],
      visibilityM = j['visibility_m'],
      time = ist(j['time']),
      temperature = j['temperature'],
      probability = j['probability'],
      daylightNight = j['night'],
      sky = Sky.values.byName(j['condition']);
  final DateTime time;
  final int temperature;
  final Sky sky;
  final num? precise, wind, bearing, apparent;
  final int? probability;
  final num? rain, snow, precipitation;
  final int? visibilityM, clouds;
  final bool? daylightNight;
  bool get night => daylightNight ?? (time.hour >= 19 || time.hour < 6);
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

class PointReading {
  final num? wind;
  PointReading(Json h)
    : wind = h['wind_kmh'],
      time = ist(h['time']),
      temperature = h['temperature'],
      visibilityM = h['visibility_m'],
      snow = h['snowfall_cm'],
      precipitation = h['precipitation_mm'];
  final DateTime time;
  final int temperature, visibilityM;
  final num snow, precipitation;
}

class SiteSeries {
  final String id;
  final double lat, lon;
  final List? grid;
  final int? elevation;
  final DateTime retrieved;
  final List<PointReading> series;
  final num? snowChange;
  SiteSeries(Json s)
    : grid = s['grid_point'],
      elevation = s['elevation_m'],
      snowChange =
          s['previous_issue'] != null &&
              s['previous24'] != null &&
              s['snow24'] != null
          ? (s['snow24'] as num) - (s['previous24'] as num)
          : null,
      id = s['place'],
      lat = s['latitude'].toDouble(),
      lon = s['longitude'].toDouble(),
      retrieved = ist(s['retrieved_at']),
      series = [for (final j in s['series']) PointReading(j)];
}

class Forecast {
  final Json? guide, recent, scenarios, airport;
  final List<Json> images;
  final List? grid, point;
  Forecast(Json j, {Forecast? previous})
    : airport = j['airport'],
      images = (j['snow_images'] as List? ?? []).cast<Json>(),
      guide = j['field_guide'],
      recent = j['recent'],
      scenarios = j['snow_scenarios'],
      grid = j['grid_point'],
      point = j['requested_point'],
      windows = (j['decisions']?['windows'] as List? ?? []).cast<Json>(),
      sites = [
        for (final s in j['decisions']?['sites'] ?? [])
          if (s['series'] != null) SiteSeries(s),
      ],
      cards = (j['cards'] as List? ?? []).cast<Json>(),
      air = j['air_quality'],
      travel = (j['travel_hours'] as List? ?? []).map((v) => Hour(v)).toList(),
      id = j['place_id'],
      demo = j['demo'],
      elevation = j['elevation_m'],
      retrieved = j['retrieved_at'] == null ? null : ist(j['retrieved_at']),
      asOf = ist(j['as_of']),
      expires = ist(j['valid_until']),
      hours = (j['hourly'] as List).map((v) => Hour(v)).toList(),
      days = (j['daily'] as List).map((v) => Day(v)).toList(),
      changes = j['demo']
          ? (j['comparison']['changes'] as List).cast<Json>()
          : [],
      baseline = j['demo'] ? ist(j['comparison']['baseline']) : null,
      reports = j['demo'] ? (j['reports'] as List).cast<Json>() : [],
      history = j['demo'] ? (j['exercise_history'] as List).cast<Json>() : [],
      humidity = j['humidity'],
      wind = j['wind'],
      direction = j['direction'],
      feels = j['feels'],
      uv = j['uv'],
      visibility = j['visibility'] {
    if (!region.contains(id) || hours.length != 24 || days.length != 7) {
      throw const FormatException('Incomplete city forecast');
    }
    if (guide != null) {
      final choices = guide!['departures'] as List;
      if (travel.length != 48 ||
          choices.length != 3 ||
          guide!['morning'].length != 7 ||
          travel.any(
            (h) =>
                h.probability == null ||
                h.snow == null ||
                h.precipitation == null ||
                h.visibilityM == null,
          ) ||
          ![2, 4, 6].every(
            (g) => choices.any(
              (c) =>
                  c['delay'] == g &&
                  c['suggested'].length == 24 &&
                  (c['suggested'] as List).indexed.every(
                    (e) =>
                        e.$2 is int &&
                        e.$2 >= 1 &&
                        e.$2 <= 24 &&
                        (e.$2 - e.$1 - 1).abs() <= 2,
                  ),
            ),
          )) {
        throw const FormatException('Invalid planner');
      }
    }
    if (demo) return;
    for (final site in sites) {
      if (site.series.length != 25 ||
          site.series.first.time.difference(asOf).abs() >
              const Duration(hours: 1) ||
          site.retrieved.isBefore(site.series.first.time) ||
          !site.retrieved.isBefore(
            site.series.first.time.add(const Duration(hours: 1)),
          ) ||
          site.series.indexed.any(
            (e) =>
                e.$2.time != site.series.first.time.add(Duration(hours: e.$1)),
          ) ||
          site.lat < 32.4 ||
          site.lat > 34.85 ||
          site.lon < 74.05 ||
          site.lon > 75.65) {
        throw const FormatException('Invalid regional data');
      }
    }
    if (j['source_id'] != 'open-meteo-blend-v1' ||
        j['kind'] != 'model_estimate' ||
        retrieved == null ||
        retrieved!.isBefore(asOf) ||
        !retrieved!.isBefore(expires) ||
        expires.difference(asOf) != const Duration(hours: 1)) {
      throw const FormatException('Invalid model metadata');
    }
    for (final (i, h) in hours.indexed) {
      if (h.time != asOf.add(Duration(hours: i)) ||
          h.probability == null ||
          h.probability! < 0 ||
          h.probability! > 100 ||
          h.daylightNight == null) {
        throw const FormatException('Incomplete hourly forecast');
      }
    }
    for (final (i, d) in days.indexed) {
      if (d.date != DateTime.utc(asOf.year, asOf.month, asOf.day + i) ||
          d.low > d.high ||
          d.rain < 0 ||
          d.rain > 100) {
        throw const FormatException('Invalid daily forecast');
      }
    }
    if (travel.isNotEmpty &&
        (travel.length != 48 ||
            travel.indexed.any(
              (p) => p.$2.time != asOf.add(Duration(hours: p.$1)),
            ))) {
      throw const FormatException('Invalid travel hours');
    }
    if (travel.isNotEmpty &&
        hours.indexed.any((v) {
          final a = v.$2, b = travel[v.$1];
          return a.temperature != b.temperature ||
              a.precipitation != b.precipitation ||
              a.sky != b.sky ||
              a.visibilityM != b.visibilityM ||
              a.snow != b.snow ||
              a.probability != b.probability;
        })) {
      throw const FormatException('Hourly and trip forecasts disagree');
    }
    if (air != null &&
        (air!['kind'] != 'model_estimate' ||
            air!['source_id'] != 'cams-global' ||
            ist(air!['valid_until']) != expires ||
            air!['hourly'].length != 24)) {
      throw const FormatException('Invalid air source');
    }
    for (final card in cards) {
      if (card['source'] is! String ||
          card['lines'] is! List ||
          card['imperial'] is! List ||
          card['audience'] is! List ||
          card['title'] is! String ||
          card['key'] is! String) {
        throw const FormatException('Invalid decision');
      }
    }
    if (previous == null ||
        previous.demo ||
        previous.id != id ||
        previous.elevation != elevation ||
        previous.grid.toString() != grid.toString() ||
        !previous.retrieved!.isBefore(retrieved!)) {
      return;
    }
    final old = {for (final h in previous.hours) h.time: h};
    for (final (i, h) in hours.indexed) {
      final before = old[h.time];
      if (before == null) continue;
      baseline = previous.retrieved;
      if (before.sky == h.sky) continue;
      changes.add({
        'time': j['hourly'][i]['time'],
        'before': before.sky.name,
        'after': h.sky.name,
      });
    }
  }
  final List<Json> windows;
  final List<SiteSeries> sites;
  final List<Json> cards;
  final Json? air;
  final List<Hour> travel;
  final bool demo;
  final num? elevation;
  final DateTime? retrieved;
  DateTime? baseline;
  bool get expired =>
      !demo &&
      !DateTime.now()
          .toUtc()
          .add(const Duration(hours: 5, minutes: 30))
          .isBefore(expires);
  String get ageLabel {
    if (demo) return 'Fictional demo';
    final minutes = DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 330))
        .difference(retrieved!)
        .inMinutes;
    return '${expired
        ? "Expired"
        : minutes >= 30
        ? "Stale"
        : "Fresh"} · ${minutes < 0 ? 0 : minutes} min old · Open-Meteo estimate · CC BY 4.0';
  }

  String get age {
    final minutes = DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 330))
        .difference(retrieved!)
        .inMinutes;
    return minutes < 1 ? 'just now' : '$minutes min ago';
  }

  String get firstLabel => demo ? 'Now' : hour(asOf);
  String get dayLabel =>
      expired ? weekdays[asOf.weekday - 1].substring(0, 3) : 'Today';
  final String id, direction;
  final DateTime asOf, expires;
  final int humidity, wind, feels, uv;
  final num visibility;
  final List<Hour> hours;
  final List<Day> days;
  final List<Json> changes, reports, history;
  String get city => titleCase(id);
  String get summary {
    if (baseline == null) return 'Hourly forecast · ${date(asOf)}';
    if (changes.isEmpty) return 'No change in conditions.';
    if (!demo) {
      final first = changes.first;
      final time = ist(first['time']);
      return '${weekdays[time.weekday - 1].substring(0, 3)} ${hour(time)} · ${Sky.values.byName(first['before']).label} → ${Sky.values.byName(first['after']).label}';
    }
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
