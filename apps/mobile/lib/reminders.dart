import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'weather.dart';
import 'language.dart';
import 'companion.dart';

enum Preset {
  change('Snow forecast changed'),
  morning('Morning check'),
  wet('Rain or snow window'),
  visibility('Low visibility'),
  air('Poor air'),
  powder('Compare Sonamarg'),
  home('Call home'),
  light('Light outlook'),
  frost('Freezing night');

  const Preset(this.label);
  final String label;
}

const reminderPlaces = region;

/// Only an explicit refresh of an unexpired estimate can issue a reminder.
/// Store hysteresis separately per place and preset, but share one cooldown.
String? evaluate(
  Forecast data,
  DateTime now,
  Set<Preset> enabled,
  Json state, {
  bool imperial = false,
}) {
  if (data.demo || now.isBefore(data.asOf) || !now.isBefore(data.expires)) {
    return null;
  }
  final h = data.hours;
  final wet = h.skip(1).take(3);
  final air = data.air?['pm2_5'] as num?;
  final vis = h.take(7).map((v) => v.visibilityM).whereType<int>();
  final night = h.where((v) => v.night);
  final stamp = data.cards
      .where((c) => c['key'] == 'sun')
      .firstOrNull?['light_alert_at'];
  final light = stamp == null ? null : ist(stamp);
  final upcoming =
      light != null &&
      light.isAfter(now) &&
      light.difference(now) <= const Duration(hours: 2);
  final change = data.sites
      .where((s) => s.id == data.id && s.series.first.time == data.asOf)
      .firstOrNull
      ?.snowChange;
  final events = <Preset, (bool, bool, String)>{
    Preset.wet: (
      wet.any(
        (v) =>
            (v.probability ?? 0) >= 50 &&
            ((v.precipitation ?? 0) >= .2 || (v.snow ?? 0) >= 1),
      ),
      wet.every(
        (v) =>
            (v.probability ?? 100) < 40 ||
            ((v.precipitation ?? 1) < .1 && (v.snow ?? 2) < .5),
      ),
      'Precipitation expected within the next 3 h.',
    ),
    Preset.visibility: (
      vis.any((v) => v < 500),
      vis.isNotEmpty && vis.every((v) => v >= 800),
      imperial
          ? 'Visibility below 1640 ft possible within 6 h. Check official travel updates.'
          : 'Visibility below 500 m possible within 6 h. Check official travel updates.',
    ),
    Preset.air: (
      air != null && air >= 35,
      air != null && air < 28,
      'CAMS model estimate, not a CPCB station. PM₂.₅ $air µg/m³.',
    ),
    Preset.frost: (
      night.any((v) => (v.precise ?? v.temperature) <= 0),
      night.isNotEmpty && night.every((v) => (v.precise ?? v.temperature) > 2),
      'Overnight freezing temperatures possible in the next 24 h.',
    ),
    Preset.change: (
      change != null && change.abs() >= 1,
      change != null && change.abs() < 0.5,
      'Snow forecast changed · 24 h · ${(change ?? 0) > 0 ? "+" : ""}${imperial ? ((change ?? 0) / 2.54).toStringAsFixed(2) : (change ?? 0).toStringAsFixed(1)} ${imperial ? "in" : "cm"}',
    ),
    Preset.powder: (
      data.cards.any((c) => c['key'] == 'alternative'),
      !data.cards.any((c) => c['key'] == 'alternative'),
      'Compare Sonamarg',
    ),
    Preset.home: (
      data.cards.any((c) => c['level'] != null) ||
          (air != null && air >= 35) ||
          h.any((r) => (r.precise ?? r.temperature) <= 0),
      data.cards.every((c) => c['level'] == null) &&
          (air == null || air < 28) &&
          h.every((r) => (r.precise ?? r.temperature) > 2),
      air != null && air >= 35
          ? 'Call home · High PM₂.₅ · CAMS model estimate, not a CPCB station · retrieved ${clock(ist(data.air!["retrieved_at"]))}'
          : 'Call home · Check the visibility and cold outlook',
    ),
    Preset.light: (
      upcoming,
      !upcoming,
      light == null ? '' : 'Light outlook · ≥80/100 · ${clock(light)}',
    ),
    Preset.morning: (
      now.hour == 7,
      state['date'] != date(now),
      '${h.first.sky.label} · ${imperial ? '${(h.first.temperature * 1.8 + 32).round()} °F' : '${h.first.temperature} °C'}.',
    ),
  };
  for (final e in events.entries) {
    if (e.value.$2) state.remove(e.key.name);
  }
  final last = DateTime.tryParse(state['last'] ?? '');
  if (now.hour < 7 ||
      now.hour >= 22 ||
      last != null && now.difference(last) < const Duration(hours: 2)) {
    return null;
  }
  for (final e in events.entries) {
    if (!enabled.contains(e.key) || !e.value.$1 || state[e.key.name] == true) {
      continue;
    }
    state[e.key.name] = true;
    state['last'] = now.toIso8601String();
    state['date'] = date(now);
    final source = e.key == Preset.air
        ? clock(ist(data.air!['retrieved_at']))
        : clock(data.retrieved!);
    return tr(
      '${data.city} · ${e.value.$3} Open-Meteo estimate · ${date(now)} · retrieved $source · valid to ${clock(data.expires)}.',
    );
  }
  return null;
}

class Reminders {
  Reminders(this.prefs);
  final SharedPreferences prefs;
  static const key = 'presets-v1';
  Set<String> get enabled => (prefs.getStringList(key) ?? []).toSet();
  Set<String> get towns => enabled
      .map((item) => item.split('/').first)
      .where(region.contains)
      .toSet()
      .take(3)
      .toSet();

  Future<bool> configure({bool pilot = true}) async {
    try {
      final ok =
          await companion.invokeMethod<bool>(
            'configureRefresh',
            pilot && towns.isNotEmpty,
          ) ==
          true;
      await prefs.setBool('refresh-requested', ok && pilot && towns.isNotEmpty);
      return ok;
    } on Exception {
      await prefs.setBool('refresh-requested', false);
      return false;
    }
  }

  Future<bool> toggle(String place, Preset preset, bool on) async {
    final list = enabled;
    final id = '$place/${preset.name}';
    if (!region.contains(place)) return false;
    if (on) {
      if ({place, ...list.map((id) => id.split('/').first)}.length > 3) {
        return false;
      }
      if (await companion.invokeMethod<bool>('authorize') != true) return false;
      list.add(id);
    } else {
      list.remove(id);
    }
    if (!await prefs.setStringList(key, list.toList())) return false;
    await configure();
    return true;
  }

  Future<void> check(Forecast data) async {
    final id = 'last-v1/${data.id}';
    final selected = Preset.values
        .where((p) => enabled.contains('${data.id}/${p.name}'))
        .toSet();
    if (selected.isEmpty) return;
    final Json state = jsonDecode(prefs.getString(id) ?? '{}');
    final now = DateTime.now().toUtc().add(const Duration(minutes: 330));
    final message = evaluate(
      data,
      now,
      selected,
      state,
      imperial: prefs.getBool('fahrenheit') ?? false,
    );
    try {
      if (message != null &&
          await companion.invokeMethod<bool>('notify', message) != true) {
        return;
      }
      await prefs.setString(id, jsonEncode(state));
    } on Exception {
      return;
    }
  }
}
