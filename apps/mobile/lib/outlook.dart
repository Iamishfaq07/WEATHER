import 'weather.dart';
import 'language.dart';

enum Topic {
  overview('The next 24 hours'),
  compare('Compare departures'),
  trip('Trip layers'),
  air('Air quality'),
  timing('Timing windows'),
  precipitation('Rain & snow'),
  dryWindow('Time outside'),
  temperature('Temperature'),
  packing('What to pack'),
  changes('What changed?'),
  wind('Wind'),
  sunlight('UV index'),
  visibility('Fog & visibility'),
  snow24('Regional snow'),
  freezing('Freezing level'),
  orchard('Frost & apple chill'),
  gulmarg('Gulmarg elevations'),
  verification('Model revisions'),
  unsupported('Outside this forecast');

  const Topic(this.title);
  final String title;
}

bool wet(Hour h) => switch (h.sky) {
  Sky.rain || Sky.snow || Sky.storm || Sky.drizzle || Sky.freezing => true,
  _ => false,
};

final _wholeHour = RegExp(
  r'\b(1[0-2]|[1-9])(?::00)?\s*(am|pm)\b',
  caseSensitive: false,
);

// Free text chooses a topic. Only the validated snapshot supplies facts.
Topic routeQuestion(String input, Forecast data, {String? model}) {
  final q = input.toLowerCase().replaceAll('nh-44', 'nh44');
  bool mentions(String pattern) =>
      RegExp('\\b(?:$pattern)\\b', caseSensitive: false).hasMatch(q);
  final foreign = RegExp(r'\b(?:in|at|near|for)\s+([a-z]+)\b')
      .allMatches(q)
      .map((m) => m[1]!)
      .where(
        (word) => ![
          data.id,
          'the',
          'this',
          'a',
          'an',
          'my',
          'me',
          'today',
          'now',
          'tonight',
          'rain',
          'snow',
          'walk',
          'sun',
          'evening',
          'morning',
          'night',
          'afternoon',
          'outside',
          'next',
          'us',
          'school',
          'frost',
          'apple',
          'fog',
          'home',
          'visibility',
          'work',
        ].contains(word),
      );
  final rest = q
      .replaceAll('nh44', '')
      .replaceAll('pm2.5', '')
      .replaceFirst(_wholeHour, '');
  if (RegExp(r'[\d۰-۹०-९]|\b(?:before|after|by|within|between)\b')
          .hasMatch(rest) ||
      (data.id != 'jammu' && RegExp('जम्मू|جموں').hasMatch(q)) ||
      (data.id != 'srinagar' && RegExp('श्रीनगर|سرینگر').hasMatch(q)) ||
      (data.id != 'gulmarg' && RegExp('गुलमर्ग|گلمرگ').hasMatch(q)) ||
      RegExp('दिल्ली|دہلی|मुंबई|ممبئی').hasMatch(q)) {
    return Topic.unsupported;
  }
  final check = _wholeHour.firstMatch(q);
  if (check != null && mentions('today')) {
    final hour = int.parse(check[1]!) % 12 + (check[2] == 'pm' ? 12 : 0);
    if (hour < data.asOf.hour) return Topic.unsupported;
  }
  if (q.trim().isEmpty ||
      foreign.isNotEmpty ||
      mentions(
        'kargil|pulwama|anantnag|baramulla|kathua|rajouri|doda|samba|london|dubai|leh|delhi|mumbai|flight|airport|cancelled|delayed|open|status|blocked|clearance|diverted|cpcb|naqi|official|minutes?|danger|safety|safe|risk|flood|avalanche|emergency|warning|alert|closed|closure|road|travel|drive|driving|landslide|yesterday|next week|tomorrow|weekend',
      ) ||
      RegExp('चेतावनी|बंद|सुरक्षित|अलर्ट|कल|خطر|محفوظ|بند|کل|الرٹ|پرواز')
          .hasMatch(q) ||
      region.any((p) => p != data.id && mentions(p))) {
    return Topic.unsupported;
  }
  if (mentions('aqi|pm2|pollution|air quality|smog') ||
      RegExp('हवा|प्रदूषण|آلودگی|ہوا کا معیار').hasMatch(q)) {
    return Topic.air;
  }
  if (mentions('fog|visibility|mist|dhund|dhundh') ||
      RegExp('कोहरा|धुंध|دھند').hasMatch(q)) {
    return Topic.visibility;
  }
  if (mentions('school|nh44')) return Topic.unsupported;
  if (mentions('freezing level|freezing height|snow line|snowline')) {
    return Topic.freezing;
  }
  if (mentions('frost|chill hours|orchard|apples?|hail|pala') ||
      RegExp('पाला|सेब|پالا|سیب').hasMatch(q)) {
    return Topic.orchard;
  }
  if (mentions('gondola|elevations|apharwat|kongdoori')) return Topic.gulmarg;
  if (mentions('regional snow|most snow|snowiest|snow totals|snow ranking')) {
    return Topic.snow24;
  }
  if (mentions('verification|accuracy|model error|revisions')) {
    return Topic.verification;
  }
  if (RegExp('बारिश|बर्फ|برف|بارش').hasMatch(q)) return Topic.timing;
  if (mentions('window|windows|peak|heaviest|dry gap')) return Topic.timing;
  if (mentions('pack|wear|clothes|clothing|jacket|coat|layers')) {
    return Topic.packing;
  }
  if (model != null) {
    return Topic.values.where((t) => t.name == model).firstOrNull ??
        Topic.unsupported;
  }
  if (mentions('change|changed|shifted|earlier|later|updated|difference')) {
    return Topic.changes;
  }
  if (mentions('walk|run|outside|outdoors|jog|cycle|ride|dry|laundry|picnic')) {
    return Topic.dryWindow;
  }
  if (mentions(
    'rain|rainy|raining|snow|snowing|wet|umbrella|precipitation|showers|storm|drizzle|barish|baarish|baraf',
  )) {
    return Topic.precipitation;
  }
  if (mentions(
    'warm|warmest|hot|hottest|cold|cool|coldest|temperature|temp|jacket|coat|coolest',
  )) {
    return Topic.temperature;
  }
  if (mentions('wind|breeze|windy')) return Topic.wind;
  if (mentions('uv|sunburn|sunscreen|ultraviolet')) return Topic.sunlight;
  if (mentions('forecast|weather|today|outlook|summary|brief|mausam')) {
    return Topic.overview;
  }
  return Topic.unsupported;
}

class Outlook {
  Outlook(this.data, this.temp);
  final Forecast data;
  final String Function(int) temp;
  List<Hour> get hours => data.hours;
  String when(Hour h) =>
      h.time.day == data.asOf.day ? hour(h.time) : 'tomorrow ${hour(h.time)}';
  Hour get high =>
      hours.reduce((a, b) => a.temperature >= b.temperature ? a : b);
  Hour get low =>
      hours.reduce((a, b) => a.temperature <= b.temperature ? a : b);
  Hour? get firstWet => hours.where(wet).firstOrNull;
  String get headline {
    final first = firstWet;
    if (first == null) {
      return 'Peak of ${temp(high.temperature)} · ${when(high)}';
    }
    return '${first.sky.label} · ${when(first)}';
  }

  List<Hour> get outside {
    for (var i = 0; i + 1 < hours.length; i++) {
      final pair = hours.sublist(i, i + 2);
      if (pair.every(
        (h) =>
            !h.night &&
            !wet(h) &&
            h.sky != Sky.fog &&
            (h.probability ?? 0) < 30,
      )) {
        return pair;
      }
    }
    return [];
  }

  String get precipitation {
    final first = firstWet;
    final timing = data.cards.where((c) => c['key'] == 'timing').firstOrNull;
    if (timing != null && !data.demo) {
      return "${timing['title']}\n${timing['lines'].join('\n')}";
    }
    if (first == null) {
      return 'No wet symbols in the next 24 hourly readings. Conditions can still change.';
    }
    final run = hours
        .skip(hours.indexOf(first))
        .takeWhile((h) => h.sky == first.sky)
        .toList();
    final chance = first.probability;
    return '${first.sky.label} is forecast at ${when(first)}${run.length == 1 ? "" : " through ${when(run.last)}"}.${chance == null ? "" : " Precipitation chance at that first hour is $chance%."}';
  }

  Hour? requestedHour(String? question) {
    if (question == null) return null;
    final match = _wholeHour.firstMatch(question);
    if (match == null) return null;
    final target =
        int.parse(match[1]!) % 12 + (match[2]!.toLowerCase() == 'pm' ? 12 : 0);
    return hours.firstWhere((h) => h.time.hour == target);
  }

  String describe(Topic topic, {Hour? at}) {
    if (language.value != 0) {
      final review = tr('Review');
      if (data.expired) return '${tr("Expired estimate")} · $review';
      final name = switch (topic) {
        Topic.precipitation || Topic.dryWindow => 'timing',
        _ => topic.name,
      };
      final card = data.cards.where((e) => e['key'] == name).firstOrNull;
      final us = temp(0) == '32°';
      final source =
          card?['source'] ??
          '${data.city} · ${data.demo ? "Fictional demo" : "Open-Meteo estimate"} · ${date(data.asOf)} ${clock(data.asOf)} · valid to ${clock(data.expires)}';
      String answer;
      if (topic == Topic.unsupported) {
        answer = 'Outside this forecast';
      } else if (at != null) {
        answer = topic == Topic.precipitation
            ? _describe(Topic.timing, at: at)
            : _describe(topic, at: at);
      } else if (card != null) {
        answer = [
          card[us ? 'imperial_title' : 'title'],
          ...card[us ? 'imperial' : 'lines'],
        ].join('\n');
      } else {
        answer = switch (topic) {
          Topic.sunlight => 'UV · ${data.uv}',
          Topic.wind =>
            'Wind · ${us ? '${(data.wind / 1.609344).toStringAsFixed(1)} mph' : '${data.wind} km/h'} · ${data.direction}',
          Topic.changes => 'Model revisions · ${data.changes.length}',
          Topic.temperature || Topic.overview =>
            '${hours.first.sky.label} · ${temp(hours.first.temperature)} · ${temp(low.temperature)}–${temp(high.temperature)} °${us ? "F" : "C"}',
          _ => 'Outside this forecast',
        };
      }
      return '${tr(answer)}\n${tr(source)}\n$review';
    }
    if (data.expired) {
      return 'This estimate has expired. Refresh the forecast to ask about the next 24 hours.';
    }
    final source =
        '${data.demo ? "Fictional demo" : "Open-Meteo estimate"} · ${data.city} · ${date(data.asOf)} ${clock(data.asOf)} · valid to ${date(data.expires)} ${clock(data.expires)} · ${temp(0) == '32°' ? '°F' : '°C'}';
    final review = language.value == 0
        ? ''
        : '\nTranslation preview · needs native review';
    return '${_describe(topic, at: at)}\n\n$source$review';
  }

  String _describe(Topic topic, {Hour? at}) {
    const cardTopics = {
      Topic.compare,
      Topic.trip,
      Topic.air,
      Topic.timing,
      Topic.visibility,
      Topic.freezing,
      Topic.snow24,
      Topic.orchard,
      Topic.gulmarg,
      Topic.verification,
    };
    if (cardTopics.contains(topic)) {
      final card = data.cards.where((e) => e['key'] == topic.name).firstOrNull;
      const unavailable =
          'That interval is unavailable. Check the dated decision card.';
      if (card == null) return unavailable;
      final citation = tr(card['source']);
      if (at != null) {
        final stamp = '${date(at.time)} · ${clock(at.time)}';
        if (topic == Topic.air && data.air != null) {
          final row = (data.air!['hourly'] as List)
              .where((h) => ist(h['time']) == at.time)
              .firstOrNull;
          if (row != null) {
            return '$stamp · PM₂.₅ ${row['pm2_5']} µg/m³ · PM₁₀ ${row['pm10']} µg/m³ · US AQI ${row['us_aqi']}\n$citation';
          }
        }
        if (topic == Topic.visibility && at.visibilityM != null) {
          return '$stamp · ${temp(0) == '32°' ? '${(at.visibilityM! / 1609.344).toStringAsFixed(2)} mi' : '${at.visibilityM} m'} visibility. Fog and travel status are unconfirmed. Check official updates.\n$citation';
        }
        if (topic == Topic.timing &&
            at.precipitation != null &&
            at.snow != null) {
          final imperial = temp(0) == '32°';
          final wet = imperial
              ? '${(at.precipitation! / 25.4).toStringAsFixed(2)} in'
              : '${at.precipitation} mm';
          final snow = imperial
              ? '${(at.snow! / 2.54).toStringAsFixed(2)} in'
              : '${at.snow} cm';
          return 'Hour ending $stamp · $wet total precipitation · $snow snow.\n$citation';
        }
        return unavailable;
      }
      final lines = card[temp(0) == '32°' ? 'imperial' : 'lines'] as List;
      return [
        tr(card['title']),
        for (final l in lines) tr(l),
        citation,
      ].join('\n');
    }
    if (at != null && topic != Topic.unsupported) {
      return '${date(at.time)} at ${clock(at.time)} · ${at.sky.describe(at.night)}, ${temp(at.temperature)}. ${at.probability == null ? "Hourly precipitation probability is unavailable." : "Precipitation chance is ${at.probability}%."}';
    }
    switch (topic) {
      case Topic.compare:
      case Topic.trip:
      case Topic.visibility:
      case Topic.snow24:
      case Topic.orchard:
      case Topic.freezing:
      case Topic.gulmarg:
      case Topic.verification:
      case Topic.timing:
      case Topic.air:
        return 'No estimate available.';
      case Topic.packing:
        final next = hours.take(6);
        final coolest = next
            .map((h) => h.temperature)
            .reduce((a, b) => a < b ? a : b);
        final warmest = next
            .map((h) => h.temperature)
            .reduce((a, b) => a > b ? a : b);
        final wetHour = next
            .where((h) => wet(h) || (h.probability ?? 0) >= 40)
            .firstOrNull;
        final tips = [
          if (coolest <= 12)
            'a warm layer'
          else if (coolest < 20)
            'a light layer',
          if (wetHour != null) 'a waterproof outer layer',
          if (data.uv >= 3 && !hours.first.night) 'sun protection',
          if (warmest >= 27) 'water',
        ];
        return 'Next six hours · ${temp(coolest)} to ${temp(warmest)}. ${tips.isEmpty ? "Choose comfortable layers." : "Consider ${tips.join(", ")}."}${wetHour == null ? "" : " Precipitation is possible at ${when(wetHour)}."}';
      case Topic.overview:
        return '${hours.first.sky.describe(hours.first.night)} and ${temp(hours.first.temperature)} at ${hour(data.asOf)}. Expect a high of ${temp(high.temperature)} at ${when(high)}.\n\n$precipitation';
      case Topic.precipitation:
        return precipitation;
      case Topic.dryWindow:
        final pair = outside;
        if (pair.isEmpty) {
          return 'No two consecutive daylight hours match the filter. It excludes fog and precipitation, and requires less than 30% precipitation chance when available.';
        }
        return 'Try ${when(pair.first)} and ${when(pair.last)}. The forecast shows ${temp(pair.first.temperature)} then ${temp(pair.last.temperature)}, with daylight and no fog or precipitation symbols.\n\n${pair.first.probability == null ? "Hourly probabilities are unavailable in the demo." : "Precipitation chances are ${pair.first.probability}% and ${pair.last.probability}%."} Check official alerts before heading out.';
      case Topic.temperature:
        return 'Over the next 24 hours the warmest reading is ${temp(high.temperature)} (${when(high)}), and the coolest is ${temp(low.temperature)} (${when(low)}). The current estimate feels like ${temp(data.feels)}.';
      case Topic.changes:
        if (data.baseline == null) {
          return 'There is no earlier matching forecast saved for this city.';
        }
        return '${data.summary}\n\nCompared with ${date(data.baseline!)} at ${clock(data.baseline!)}. Only hours shared by both forecasts are compared.';
      case Topic.wind:
        return 'At ${clock(data.asOf)}, the model puts the wind at ${data.wind} km/h from the ${data.direction}. Gusts are unavailable.';
      case Topic.sunlight:
        return 'The UV index at ${clock(data.asOf)} is ${data.uv} (${switch (data.uv) {
          <= 2 => "low",
          <= 5 => "moderate",
          <= 7 => "high",
          <= 10 => "very high",
          _ => "extreme",
        }}). Hourly UV forecasts are unavailable.';
      case Topic.unsupported:
        return 'Ask about the next 24 hours for ${data.city}. For road conditions, warnings and safety decisions, check the official links in Alerts.';
    }
  }
}
