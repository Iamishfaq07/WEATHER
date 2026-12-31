import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'atmosphere.dart';
import 'components.dart';
import 'companion.dart';
import 'pilot.dart';
import 'reminders.dart';
import 'weather.dart';

String stamp(DateTime t) => '${t.day} ${months[t.month - 1]} · ${hour(t)}';
String deg(num c, bool us) =>
    '${(us ? c * 1.8 + 32 : c).toStringAsFixed(1)} °${us ? "F" : "C"}';
String qty(num n, bool us, {bool snow = false}) => us
    ? '${(n / (snow ? 2.54 : 25.4)).toStringAsFixed(2)} in'
    : '$n ${snow ? "cm" : "mm"}';
String visibility(int m, bool us) => us
    ? '${(m / 1609.344).toStringAsFixed(2)} mi'
    : m < 1000
    ? '$m m'
    : '${m / 1000} km';

String legText(Forecast d, int i, bool us) {
  final a = d.travel[i], b = d.travel[i + 1];
  final v = math.min(a.visibilityM!, b.visibilityM!);
  return '${stamp(a.time)} – ${hour(b.time)} · ${qty(b.precipitation!, us)} · ${b.probability}%\n${visibility(v, us)} visibility${(b.snow ?? 0) > 0 ? " · ${qty(b.snow!, us, snow: true)} snow" : ""}';
}

String? planQuestion(Forecast d, String input, bool us) {
  if (d.expired || d.guide == null) return null;
  final m = RegExp(
    r'^(?:if i )?leave (?:at )?(noon|(?:1[0-2]|[1-9]) ?[ap]m)[, ]+(?:and )?(?:come back|return) (?:after )?([246]) (?:hours|h)(?: later)?[?.]?$',
    caseSensitive: false,
  ).firstMatch(input.trim());
  if (m == null) return null;
  final s = m[1]!.toLowerCase(), gap = int.parse(m[2]!);
  final hour = s == 'noon'
      ? 12
      : int.parse(s.replaceAll(RegExp('[^0-9]'), '')) % 12 +
            (s.endsWith('pm') ? 12 : 0);
  final i = (hour - d.asOf.hour + 23) % 24 + 1;
  return '${d.demo ? "Fictional demo" : "Open-Meteo estimate"} · ${d.city} · next occurrence, IST · one hour each way\nOut · ${legText(d, i, us)}\nReturn · ${legText(d, i + gap, us)}';
}

String? sinceSeen(Forecast d, SharedPreferences prefs) {
  if (d.demo || d.expired) return null;
  final key = 'last-view-v1:${d.id}:${d.grid}:${d.elevation}';
  try {
    final old = jsonDecode(prefs.getString(key) ?? '{}') as Json;
    final current = d.retrieved!.toIso8601String();
    if (old['at'] == current) return old['note'];
    if (old['at'] != null && DateTime.parse(old['at']).isAfter(d.retrieved!)) {
      return null;
    }
    String? note;
    for (final h in d.travel.skip(1).take(24)) {
      final before = old['hours']?[h.time.toIso8601String()];
      if (before == null) continue;
      if (before != h.sky.name) {
        note =
            'Since ${stamp(DateTime.parse(old['at']))} IST · ${stamp(h.time)} IST changed from ${Sky.values.byName(before).label} to ${h.sky.label}';
        break;
      }
    }
    unawaited(
      prefs.setString(
        key,
        jsonEncode({
          'at': current,
          'note': note,
          'hours': {
            for (final h in d.travel) h.time.toIso8601String(): h.sky.name,
          },
        }),
      ),
    );
    return note;
  } catch (_) {
    return null;
  }
}

class FieldEntry extends StatefulWidget {
  const FieldEntry(this.data, this.prefs, this.us, {super.key});
  final Forecast data;
  final SharedPreferences prefs;
  final bool us;
  @override
  State<FieldEntry> createState() => _Entry();
}

class _Entry extends State<FieldEntry> {
  late final String? note = sinceSeen(widget.data, widget.prefs);
  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final pin = returnGlance(d, widget.prefs.getString(tripKey(d)), widget.us);
    Future<void> show(int i) async {
      await Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) =>
              FieldPage(d, widget.prefs, widget.us, initial: i, note: note),
        ),
      );
      if (mounted) setState(() {});
    }

    return Column(
      children: [
        if (d.recent case final r?)
          Tap(
            onTap: () => show(3),
            child: Text(
              'Model sample · ${clock(ist(r["time"]))} · ${deg(r["temperature_c"], widget.us)}',
              style: const TextStyle(color: paper, fontSize: 14),
            ),
          ),
        if (pin != null)
          Tap(
            onTap: () => show(0),
            child: Text(
              '${d.demo ? "Fictional" : "Open-Meteo estimate"} · $pin',
              style: const TextStyle(color: saffron),
            ),
          ),
        Row(
          children: [
            for (final (i, title) in ['Plan my return', 'By elevation'].indexed)
              Expanded(
                child: Tap(
                  onTap: () => show(i),
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 15, color: aqua),
                  ),
                ),
              ),
          ],
        ),
        if (note != null)
          Tap(
            onTap: () => show(3),
            child: Text(
              'Open-Meteo · $note',
              style: const TextStyle(color: saffron, fontSize: 14),
            ),
          ),
      ],
    );
  }
}

class FieldPage extends StatefulWidget {
  const FieldPage(
    this.data,
    this.prefs,
    this.us, {
    super.key,
    this.initial = 0,
    this.note,
  });
  final Forecast data;
  final SharedPreferences prefs;
  final bool us;
  final int initial;
  final String? note;
  @override
  State<FieldPage> createState() => _FieldState();
}

class _FieldState extends State<FieldPage> {
  Forecast get d => widget.data;
  bool get us => widget.us;
  Json get guide => d.guide!;
  late int tab = widget.initial;
  int offset = 2, gap = 6, level = 9, ridge = 0, days = 1;
  late String family = d.id;
  String? message;
  Timer? expiry;
  @override
  void initState() {
    super.initState();
    final saved = widget.prefs.getString(tripKey(d));
    final savedGap = widget.prefs.getInt('${tripKey(d)}:gap') ?? 6;
    final start =
        d.travel.indexWhere((h) => h.time.toIso8601String() == saved) -
        savedGap;
    if (start >= 1 && start <= 24 && [2, 4, 6].contains(savedGap)) {
      offset = start;
      gap = savedGap;
    }
    if (!d.demo) {
      expiry = Timer(
        d.expires.difference(
          DateTime.now().toUtc().add(const Duration(minutes: 330)),
        ),
        () {
          if (mounted) setState(() {});
        },
      );
    }
  }

  @override
  void dispose() {
    expiry?.cancel();
    super.dispose();
  }

  Widget title(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text, style: display.copyWith(fontSize: 30, height: 1.13)),
  );
  Widget caption(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 14, color: secondary, height: 1.4),
    ),
  );
  Widget row(String name, String detail, {bool warn = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(
            color: warn ? saffron : aqua,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          detail,
          style: const TextStyle(fontSize: 16, height: 1.4, color: paper),
        ),
      ],
    ),
  );
  Widget box(List<Widget> children) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
  Widget steps(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: saffron, fontSize: 18)),
      Row(
        children: [
          CupertinoButton(
            onPressed: value > min ? () => change(value - 1) : null,
            child: const Icon(CupertinoIcons.minus, semanticLabel: 'Previous'),
          ),
          Expanded(
            child: Semantics(
              label: label,
              child: CupertinoSlider(
                value: value.toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: max - min,
                onChanged: (v) => change(v.round()),
              ),
            ),
          ),
          CupertinoButton(
            onPressed: value < max ? () => change(value + 1) : null,
            child: const Icon(CupertinoIcons.plus, semanticLabel: 'Next'),
          ),
        ],
      ),
    ],
  );
  Future<void> pinTrip(String? planned) async {
    final key = tripKey(d);
    if (planned == null) {
      await widget.prefs.remove(key);
    } else {
      await widget.prefs.setInt('$key:gap', gap);
      await widget.prefs.setString(key, planned);
    }
    if (!mounted) return;
    setState(() {});
    if (!d.expired) {
      await syncCard(
        d,
        (c) => '${us ? (c * 1.8 + 32).round() : c}°',
        saved: planned,
      );
    }
  }

  Widget bars(int selected, List<num?> values, String summary) {
    final peak = values.whereType<num>().fold<num>(0, math.max);
    return Semantics(
      label: summary,
      child: SizedBox(
        height: 38,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (j, value) in values.indexed)
              Expanded(
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  margin: const EdgeInsets.symmetric(horizontal: 1.4),
                  height: value == null
                      ? 0
                      : 5 + (peak == 0 ? 0 : 24 * value / peak),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: j == selected - 1
                        ? Border.all(color: white, width: 1.4)
                        : null,
                    color: j == selected - 1
                        ? saffron
                        : value == 0
                        ? const Color(0xff849aae)
                        : aqua,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> trip() {
    final saved = widget.prefs.getString(tripKey(d));
    final planned = d.travel[offset + gap].time.toIso8601String();
    final pinned = returnGlance(d, saved, us);
    final values = [
      for (int i = 1; i <= 24; i++)
        d.travel[i + 1].precipitation! + d.travel[i + gap + 1].precipitation!,
    ];
    final indices = [offset, offset + gap],
        legs = [for (final i in indices) d.travel[i + 1]];
    bool fog(int i) =>
        math.min(d.travel[i].visibilityM!, d.travel[i + 1].visibilityM!) < 1000;
    final next =
        (guide['departures'] as List).firstWhere(
              (s) => s['delay'] == gap,
            )['suggested'][offset - 1]
            as int;
    final wet = legs.where((h) => h.precipitation! > 0);
    final headline = indices.any(fog)
        ? 'Low visibility on the ${fog(offset) ? "way out" : "way back"}.'
        : legs.any((h) => h.snow! > 0)
        ? 'Snow on your walk.'
        : wet.isEmpty
        ? 'No measurable precipitation.'
        : wet.length == 2
        ? 'Precipitation both ways.'
        : legs.last.precipitation! > 0
        ? 'Wet on the way home.'
        : 'Wet on the way out.';
    return [
      title(headline),
      caption(
        'One hour each way at the same point. Visibility uses the lower endpoint.',
      ),
      box([
        for (final (j, i) in indices.indexed) ...[
          if (j == 1) hairline,
          row(
            j == 0 ? 'Outward' : 'Return',
            legText(d, i, us),
            warn: fog(i) || legs[j].precipitation! > 0,
          ),
        ],
      ]),
      bars(
        offset,
        values,
        'Both walks · peak total ${qty(values.reduce(math.max), us)} across 24 departures',
      ),
      caption('Total precipitation for both walks · next 24 departures'),
      steps(
        'Leave · ${stamp(d.travel[offset].time)}',
        offset,
        1,
        24,
        (i) => setState(() => offset = i),
      ),
      caption('Start back after'),
      Wrap(
        spacing: 10,
        children: [
          for (final n in [2, 4, 6])
            CupertinoButton(
              color: gap == n ? aqua : navy,
              onPressed: () => setState(() => gap = n),
              child: Text(
                '$n h',
                style: TextStyle(color: gap == n ? navy : white),
              ),
            ),
        ],
      ),
      if (next != offset)
        CupertinoButton(
          onPressed: () => setState(() => offset = next),
          child: Text(
            'Compare ${stamp(d.travel[next].time)} IST',
            style: const TextStyle(color: aqua),
          ),
        )
      else
        caption('No better option within two hours on this scale.'),
      if (pinned != null) caption(pinned),
      CupertinoButton.filled(
        onPressed: () => pinTrip(saved == planned ? null : planned),
        child: Text(
          saved == planned
              ? 'Remove saved return'
              : 'Save return on this device',
        ),
      ),
      if (saved != planned && pinned != null)
        CupertinoButton(
          onPressed: () => pinTrip(null),
          child: const Text('Remove saved return'),
        ),
      caption(
        'Checks visibility, weather hazards, total precipitation and peak hourly chance. No travel status.',
      ),
    ];
  }

  List<Widget> heights() {
    final t = d.travel[level].time;
    final summit = d.sites.where((s) => s.id == 'apharwat').firstOrNull;
    final amounts = [
      for (final h in d.travel.skip(1).take(24))
        summit?.series.where((r) => r.time == h.time).firstOrNull?.snow,
    ];
    final grids = d.sites
        .where(
          (s) =>
              ['gulmarg', 'kongdoori', 'apharwat'].contains(s.id) &&
              s.grid != null,
        )
        .map((s) => s.grid.toString())
        .toList();
    final points = <Widget>[];
    for (final name in ['apharwat', 'kongdoori', 'gulmarg']) {
      final site = d.sites.where((s) => s.id == name).firstOrNull;
      final h = site?.series.where((r) => r.time == t).firstOrNull;
      if (site == null || h == null || site.elevation == null) {
        points.add(row(titleCase(name), 'Unavailable at this hour'));
        continue;
      }
      final z = us
          ? '${(site.elevation! * 3.28084).round()} ft'
          : '${site.elevation} m';
      points.add(
        row(
          '${titleCase(name)} · $z · ${deg(h.temperature, us)}',
          '${qty(h.snow, us, snow: true)} snow · ${visibility(h.visibilityM, us)} visibility\nRetrieved ${stamp(site.retrieved)} IST',
          warn: h.visibilityM < 1000,
        ),
      );
    }
    final frame = d.images.isEmpty
        ? null
        : d.images[math.min(days, d.images.length) - 1];
    final when =
        frame?['day'] ??
        d.asOf
            .subtract(Duration(days: days))
            .toIso8601String()
            .split('T')
            .first;
    return [
      title('Gulmarg by height'),
      caption(
        'New snow in the hour ending below. No snow depth or gondola status.',
      ),
      if (summit != null) ...[
        bars(level, amounts, 'Hourly snow at Apharwat · selected hour below'),
        caption('Apharwat · new snow per hour · gaps unavailable'),
      ],
      steps(
        'Ending · ${stamp(t)} IST',
        level,
        1,
        24,
        (i) => setState(() => level = i),
      ),
      box(points),
      if (grids.toSet().length < grids.length)
        caption(
          'Some heights share a model grid cell. Elevation adjustment can change the temperature, but these are not independent forecasts.',
        ),
      if (d.images.length != 1)
        steps(
          'Satellite history · $when',
          days,
          1,
          d.images.isEmpty ? 14 : d.images.length,
          (i) => setState(() => days = i),
        ),
      if (frame != null && pilotUrl.isNotEmpty) ...[
        caption(
          'NASA GIBS · MODIS Terra daily snow index · $when UTC · retrieved ${stamp(ist(frame["retrieved_at"]))} IST',
        ),
        Image.network(
          Uri.parse(pilotUrl).resolve('/pilot/snow/$when.png').toString(),
          height: 256,
          fit: BoxFit.contain,
          semanticLabel: 'Regional snow index for $when',
          errorBuilder: (_, _, _) => caption('Satellite image unavailable.'),
        ),
        caption(
          'North up · Kashmir region. Snow index from pale yellow (1) to red (100). Transparent areas include cloud, missing data and zero. This is not a depth map.',
        ),
      ],
      Tap(
        onTap: () => launchUrl(
          Uri.parse(
            'https://worldview.earthdata.nasa.gov/?v=73,32,77,35&t=$when&l=MODIS_Terra_L3_NDSI_Snow_Cover_Daily,MODIS_Terra_CorrectedReflectance_TrueColor',
          ),
        ),
        child: const Text(
          'Open NASA Worldview ↗',
          style: TextStyle(color: aqua),
        ),
      ),
      caption(
        'External imagery · UTC date. Check layer availability and cloud cover. A blank pixel is unknown.',
      ),
    ];
  }

  List<Widget> home() {
    final light = guide['morning'][ridge], cold = ist(guide['coldest_at']);
    final service = Reminders(widget.prefs),
        on = service.enabled.contains('$family/home');
    return [
      title('Orchard morning'),
      box([
        row(
          'Lowest hourly estimate',
          '${deg(guide["low_c"], us)} · ${stamp(cold)} IST',
        ),
        row(
          'Next 24 hourly samples',
          '${guide["freeze_hours"]} h at or below ${us ? "32°F" : "0°C"} · ${guide["chill_hours"]} h below ${us ? "44.6°F" : "7°C"}',
        ),
        caption(
          'Air temperature only. Short-term chill proxy, not seasonal dormancy.',
        ),
        Tap(
          onTap: () => launchUrl(Uri.parse('https://skuastkashmir.ac.in/')),
          child: const Text(
            'SKUAST-Kashmir advisories ↗',
            style: TextStyle(color: aqua),
          ),
        ),
      ]),
      title('First sunlight'),
      steps(
        'Your eastern horizon · ${light["ridge_degrees"]}°',
        ridge,
        0,
        6,
        (i) => setState(() => ridge = i),
      ),
      box([
        row(
          'Approximate light · ${date(ist(light["light_at"]))}',
          '${clock(ist(light["light_at"]))} · Flat horizon ${clock(ist(guide["morning"][0]["light_at"]))}',
        ),
        caption(
          'NOAA solar calculation with your ridge angle. Terrain is not measured. Clouds may block light.',
        ),
      ]),
      title('Family check-in'),
      if (d.demo)
        caption('Pilot only. Fictional data never sends reminders.')
      else ...[
        caption(
          'Send a private reminder to call home during a model outlook. No messages go to relatives. Three towns across all presets.',
        ),
        Wrap(
          children: [
            for (final city in region)
              Tap(
                onTap: () => setState(() => family = city),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    titleCase(city),
                    style: TextStyle(color: city == family ? saffron : aqua),
                  ),
                ),
              ),
          ],
        ),
        CupertinoButton.filled(
          onPressed: () async {
            bool ok = false;
            try {
              ok = await service.toggle(family, Preset.home, !on);
            } on Exception {
              ok = false;
            }
            if (mounted) {
              setState(
                () => message = ok
                    ? 'Preference saved. Delivery requires a fresh town forecast.'
                    : 'Check notification permission and town limit.',
              );
            }
          },
          child: Text('${on ? "Disable" : "Enable"} · ${titleCase(family)}'),
        ),
        if (message != null) caption(message!),
      ],
    ];
  }

  List<Widget> audit() {
    final r = d.recent,
        s = d.scenarios,
        h = d.hours.first,
        b = guide['stability'];
    return [
      title('Check the readings'),
      box([
        if (d.demo)
          caption(
            'Fixed example. Do not compare this sample with live weather.',
          ),
        row(
          'Hourly air · ${clock(d.asOf)}',
          deg(h.precise ?? h.temperature, us),
        ),
        if (r != null)
          row(
            'Model sample · ${clock(ist(r["time"]))}',
            '${deg(r["temperature_c"], us)} · feels like ${deg(r["apparent_c"], us)}',
          ),
        if (!d.demo && d.airport == null)
          caption('No verified airport sample.'),
        if (d.airport case final airport?)
          row(
            '${airport["station"]} airport · recorded ${stamp(ist(airport["recorded_at"]))} IST',
            '${deg(airport["temperature_c"], us)} · ${airport["source"]} · separate airport location · retrieved ${clock(ist(airport["retrieved_at"]))} · valid to ${clock(ist(airport["valid_until"]))}',
          ),
        if (d.grid != null)
          row(
            'Requested → model grid',
            '${d.point} → ${d.grid} · ${d.elevation} m',
          ),
        caption(
          'Compare the same point, elevation, hour and units. The dial rounds air temperature. Other apps may use different models, stations or update times.',
        ),
      ]),
      if (widget.note != null) caption(widget.note!),
      title('Forecast stability'),
      if (b == null)
        caption('Waiting for two comparable updates.')
      else
        box([
          row(
            '${b["count"]} saved updates · ${stamp(ist(b["start"]))} – ${stamp(ist(b["end"]))} IST',
            '${qty(b["minimum_mm"], us)} – ${qty(b["maximum_mm"], us)} total · ${b["wet_updates"]} wet updates',
          ),
          caption('Consistency across updates does not measure accuracy.'),
        ]),
      title('Snow scenarios'),
      if (s == null)
        caption('No validated ensemble for this place.')
      else
        box([
          row(
            '${s["above_one_cm"]} of ${s["complete"]} scenarios reach ${qty(1, us, snow: true)}',
            'Middle 80% · ${qty(s["p10_cm"], us, snow: true)} – ${qty(s["p90_cm"], us, snow: true)}\nMedian · ${qty(s["median_cm"], us, snow: true)}',
          ),
          caption(
            '${s["source"]} · retrieved ${stamp(ist(s["retrieved_at"]))} IST · 24 h from ${stamp(ist(s["start"]))} IST. Scenario share, not calibrated odds.',
          ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final source = d.demo
        ? 'Fictional demo'
        : 'Open-Meteo estimate · CC BY 4.0';
    final expired = d.expired;
    final snowAtTop =
        tab == 1 &&
        !expired &&
        d.sites.any(
          (s) =>
              s.id == 'apharwat' &&
              s.series.any((h) => h.time == d.travel[level].time && h.snow > 0),
        );
    final bg = expired
        ? null
        : tab == 0
        ? d.travel[offset + gap]
        : tab == 1
        ? null
        : d.hours.first;
    return CupertinoPageScaffold(
      backgroundColor: navy,
      navigationBar: CupertinoNavigationBar(
        middle: Text(tab == 1 ? "Gulmarg" : d.city),
      ),
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            WeatherSky(bg),
            if (snowAtTop) const SnowOverlay(),
            const ColoredBox(color: Color(0x99101b34)),
            ListView(
              padding: const EdgeInsets.all(18),
              children: [
                caption(
                  '$source · ${date(d.asOf)} · ${clock(d.asOf)}\nRetrieved ${clock(d.retrieved!)} · valid to ${clock(d.expires)}',
                ),
                if (expired)
                  title('Expired · Refresh to plan.')
                else ...[
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final (i, label) in [
                        'Out & back',
                        'By elevation',
                        'Home',
                        'Readings',
                      ].indexed)
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          color: i == tab ? aqua : navy,
                          onPressed: () => setState(() => tab = i),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 14,
                              color: i == tab ? navy : paper,
                            ),
                          ),
                        ),
                    ],
                  ),
                  ...[trip, heights, home, audit][tab](),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
