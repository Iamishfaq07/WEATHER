import 'language.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'trend.dart';
import 'play.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'components.dart';
import 'weather.dart';

const modes = [
  'Highlights',
  'Show all',
  'Student',
  'Driver',
  'Tourist',
  'Farmer',
];

class DecisionsView extends StatefulWidget {
  const DecisionsView(this.data, {super.key, this.inches = false});
  final Forecast data;
  final bool inches;
  @override
  State<DecisionsView> createState() => _DecisionState();
}

class _DecisionState extends State<DecisionsView> {
  String audience = modes.first;
  final expanded = <String>{};
  String id(Json c) => c['key'].startsWith('snow') ? 'snow' : c['key'];
  bool open(Json c) => expanded.contains(id(c));
  IconData icon(Json c) => switch (id(c)) {
    'air' => CupertinoIcons.wind,
    'visibility' => CupertinoIcons.eye,
    'timing' => CupertinoIcons.cloud_rain,
    'wear' => CupertinoIcons.person,
    'cold' || 'freezing' => CupertinoIcons.thermometer,
    'snow' => CupertinoIcons.snow,
    'route' || 'trip' || 'compare' => CupertinoIcons.car,
    'sun' => CupertinoIcons.sun_max,
    'sky' => CupertinoIcons.moon_stars,
    _ => CupertinoIcons.calendar,
  };
  String? reading(Json c) {
    final data = widget.data;
    final lines = c[widget.inches ? 'imperial' : 'lines'] as List;
    switch (id(c)) {
      case 'visibility':
        final v =
            data.travel
                .take(7)
                .map((h) => h.visibilityM)
                .whereType<int>()
                .toList()
              ..sort();
        if (v.length == 7) {
          return "Lowest over 6 h · ${widget.inches ? '${(v.first / 1609.344).toStringAsFixed(2)} mi' : '${v.first} m'}";
        }
      case 'air':
        if (data.air != null) {
          return "US AQI ${data.air!['us_aqi']} · PM₂.₅ ${data.air!['pm2_5']} µg/m³";
        }
      case 'wear':
      case 'cold':
      case 'snow':
      case 'freezing':
      case 'school':
        return lines.firstOrNull;
    }
    return null;
  }

  /// One line of advice stays visible on rows that need attention.
  String? advice(Json c) => switch (c['level']) {
    'episode' when c['key'] == 'air' => 'Reduce strenuous outdoor activity.',
    'cold' => 'Ventilate heaters. Never sleep with an unvented heater.',
    _ => null,
  };

  bool week = false;
  Future<void> choose() async {
    final pin = settings?.getString(pinKey);
    final action = await showCupertinoModalPopup<VoidCallback>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Show plans for'),
        actions: [
          for (final name in modes)
            CupertinoActionSheetAction(
              isDefaultAction: name == audience,
              onPressed: () => Navigator.pop(ctx, () {
                settings?.setString('plannerMode', name);
                setState(() => audience = name);
              }),
              child: Text(name == audience ? '✓ $name' : name),
            ),
          if (settings != null)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(
                ctx,
                pin == null
                    ? pickDate
                    : () async {
                        await settings?.remove(pinKey);
                        if (mounted) setState(() {});
                      },
              ),
              child: Text(pin == null ? 'Pin a date' : 'Remove pinned date'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (mounted) action?.call();
  }

  String get pinKey => 'event-${widget.data.demo}-${widget.data.id}';
  Future<void> pickDate() async {
    final day = widget.data.days.first.date;
    DateTime picked = day;
    final result = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => ColoredBox(
        color: navy,
        child: SafeArea(
          child: SizedBox(
            height: 320,
            child: Column(
              children: [
                Expanded(
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: DateTime(day.year, day.month, day.day),
                    onDateTimeChanged: (v) => picked = v,
                  ),
                ),
                Tap(
                  onTap: () => Navigator.pop(
                    ctx,
                    picked.toIso8601String().substring(0, 10),
                  ),
                  child: Text(tr('Pin a date')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      await settings?.setString(pinKey, result);
      if (mounted) {
        setState(() {});
      }
    }
  }

  SharedPreferences? settings;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance()
        .then((prefs) {
          if (mounted) {
            setState(() {
              settings = prefs;
              final saved = prefs.getString('plannerMode');
              if (saved != null && modes.contains(saved)) audience = saved;
              week = prefs.getBool('snowWeek') ?? week;
            });
          }
        })
        .catchError((_) {});
  }

  double? indoor;
  DateTime? measured;
  @override
  Widget build(BuildContext context) {
    return LocalCards((context) => content(context));
  }

  Widget content(BuildContext context) {
    final data = widget.data;
    if (data.expired) {
      final now = DateTime.now().toUtc().add(const Duration(minutes: 330));
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This forecast has ended. Refresh to plan the day.'),
            for (final w in data.windows)
              if (w['kind'] != 'dry' && ist(w['end']).isAfter(now))
                Text(
                  "${titleCase(w['kind'])} · ${date(ist(w['start']))} ${clock(ist(w['start']))} – ${date(ist(w['end']))} ${clock(ist(w['end']))} · ${widget.inches ? ((w['amount'] as num) / (w['unit'] == 'cm' ? 2.54 : 25.4)).toStringAsFixed(2) : w['amount']} ${widget.inches ? 'in' : w['unit']} over full window",
                ),
          ],
        ),
      );
    }
    if (data.cards.isEmpty) {
      return Panel(
        child: Text(
          data.expired
              ? 'This forecast expired. Refresh for decision cards.'
              : 'Decision cards unavailable.',
        ),
      );
    }
    final pin = settings?.getString(pinKey);
    final event = data.days
        .where((d) => d.date.toIso8601String().substring(0, 10) == pin)
        .firstOrNull;
    final visible = data.cards
        .where(
          (c) =>
              audience == 'Show all' ||
              audience == modes.first && c['key'] == 'wear' ||
              c['audience'].contains(audience) ||
              c['level'] != null ||
              c['key'] == 'ice' && c['title'] == 'Refreeze possible' ||
              const {
                'timing',
                'visibility',
                'air',
                'breathing',
              }.contains(c['key']),
        )
        .where((c) => c['key'] != (week ? 'snow24' : 'snow7'))
        // The line under the dial already says when nothing is coming.
        .where(
          (c) =>
              audience != modes.first ||
              c['title'] != 'No measurable wet window in this run',
        )
        .toList();
    final list = <Json>[];
    for (final card in visible) {
      final key = card['key'];
      if (['outlook', 'gulmarg', 'gondola'].contains(key)) continue;
      final related = visible.where(
        (r) => key == 'visibility'
            ? r['key'] == 'outlook'
            : key.startsWith('snow') &&
                  ['gulmarg', 'gondola'].contains(r['key']),
      );
      final level = card['level'] ?? related.firstOrNull?['level'];
      list.add({...card, 'level': level, 'related': related});
    }
    int rank(Json c) => c['level'] != null
        ? 0
        : c['audience'].contains(audience)
        ? 1
        : 2;
    final sorted = [
      for (final i in [0, 1, 2]) ...list.where((c) => rank(c) == i),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Heading(
          'Plan the day',
          trailing: Tap(
            onTap: choose,
            label: 'Plans for $audience. Change',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    audience,
                    style: const TextStyle(color: aqua, fontSize: 15),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(CupertinoIcons.chevron_down, size: 13, color: aqua),
              ],
            ),
          ),
        ),
        if (pin != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              event == null
                  ? '$pin · Waiting for forecast.'
                  : '${date(event.date)} · ${event.rain}% max precipitation chance · ${event.rain >= 40 ? "Arrange rain backup" : "Check again before travel"}',
              style: const TextStyle(fontSize: 15),
            ),
          ),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, c) in sorted.indexed) ...[
                if (i > 0) hairline,
                const SizedBox(height: 8),
                Semantics(
                  expanded: open(c),
                  child: Tap(
                    onTap: () => setState(() {
                      if (!expanded.remove(id(c))) expanded.add(id(c));
                    }),
                    child: Row(
                      children: [
                        Icon(
                          icon(c),
                          size: 22,
                          color: c['level'] == null ? aqua : saffron,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(
                                  widget.inches
                                      ? c['imperial_title'] ?? c['title']
                                      : c['title'],
                                ),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                ),
                              ),
                              if (reading(c) case final value?)
                                Text(
                                  value,
                                  style: const TextStyle(
                                    color: secondary,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                              if (advice(c) case final value?)
                                Text(
                                  value,
                                  style: const TextStyle(
                                    color: saffron,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          open(c)
                              ? CupertinoIcons.chevron_up
                              : CupertinoIcons.chevron_down,
                          size: 16,
                          color: secondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (c['key'] == 'air' &&
                    !data.demo &&
                    data.air != null &&
                    DateTime.now().toUtc().difference(
                          DateTime.parse(data.air!['retrieved_at']),
                        ) >
                        const Duration(hours: 1))
                  Text("${tr('Stale')} · CAMS"),
                if (open(c)) ...[
                  const SizedBox(height: 4),
                  if (c['key'] == 'freezing')
                    const Text('Freezing height is not the snow line.'),
                  if (guides.containsKey(c['key'])) LayerGuide(c['key']),
                  if (c['key'].startsWith('snow'))
                    Wrap(
                      spacing: 16,
                      children: [
                        for (final v in [false, true])
                          Semantics(
                            selected: week == v,
                            child: Tap(
                              onTap: () {
                                settings?.setBool("snowWeek", v);
                                setState(() => week = v);
                              },
                              child: Text(
                                tr(v ? '7 days' : '24 hours'),
                                style: TextStyle(
                                  color: v == week ? saffron : white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (c['key'] == 'air' && data.air != null) ...[
                    if (!data.demo)
                      Text(
                        "CAMS model estimate, not a CPCB station · ${clock(ist(data.air!['retrieved_at']))}",
                        style: const TextStyle(color: secondary, fontSize: 13),
                      ),
                    Trend(data, 'air', false),
                  ],
                  if (c['key'] == 'timing') ...[
                    Trend(data, 'wet', widget.inches),
                    if (data.hours.any((h) => (h.snow ?? 0) > 0))
                      Trend(data, 'snow', widget.inches),
                  ],
                  if (settings != null &&
                      (c['key'] == 'guess' || c['key'] == 'sun'))
                    Play(
                      data,
                      c,
                      widget.inches,
                      settings!,
                      key: ValueKey((data.id, data.asOf, c['key'])),
                    ),
                  for (final line
                      in (c[widget.inches ? 'imperial' : 'lines'] as List).take(
                        c['key'] == 'guess' ? 1 : c['lines'].length,
                      ))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        tr(line),
                        style: const TextStyle(fontSize: 15, height: 1.4),
                      ),
                    ),
                  for (final r in c['related']) ...[
                    const SizedBox(height: 16),
                    Text(
                      tr(widget.inches ? r['imperial_title'] : r['title']),
                      style: display.copyWith(fontSize: 18),
                    ),
                    for (final line in r[widget.inches ? 'imperial' : 'lines'])
                      Text(tr(line)),
                    if (r['source'] != c['source'])
                      Text(
                        tr(r['source']),
                        style: const TextStyle(color: secondary),
                      ),
                  ],
                  if (c['key'] == 'air' && data.air != null && !data.demo) ...[
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      placeholder: 'Indoor PM₂.₅ now · µg/m³',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (v) => setState(() {
                        indoor = double.tryParse(v);
                        measured = DateTime.now().toUtc().add(
                          const Duration(minutes: 330),
                        );
                      }),
                    ),
                    if (indoor != null && indoor! >= 0 && indoor! <= 5000)
                      Text(
                        'Your monitor · ${clock(measured!)} · ${indoor!.toStringAsFixed(1)} µg/m³ indoors. Outdoor model estimate ${data.air!['pm2_5']} µg/m³. Different sources and averaging periods.',
                      ),
                  ],
                  if (c['key'] == 'visibility' || c['key'] == 'route')
                    Wrap(
                      spacing: 16,
                      children: [
                        for (final link in {
                          'NH-44 traffic': 'https://trafficpolice.jk.gov.in/',
                          'Airport':
                              'https://www.aai.aero/en/airports/srinagar',
                        }.entries)
                          Tap(
                            onTap: () => launchUrl(Uri.parse(link.value)),
                            child: Text(
                              '↗ ${link.key}',
                              style: const TextStyle(color: aqua),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Text(
                    tr(c['source']),
                    style: const TextStyle(
                      color: secondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            data.demo
                ? 'Fictional demo. Not an official warning or travel status.'
                : 'Mausam JK model outlook. Not an official warning or travel status.',
            style: const TextStyle(color: secondary, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
