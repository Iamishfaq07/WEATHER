import 'package:flutter/foundation.dart' show kProfileMode, debugPrint;
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import 'trust.dart';
import 'atlas.dart';
import 'radar.dart';
import 'tools_sheet.dart';
import 'reminders.dart';

import 'dart:async';

import 'pilot.dart';
import 'field_guide.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'atmosphere.dart';
import 'assistant.dart';
import 'outlook.dart';
import 'wallpapers.dart';
import 'components.dart';
import 'companion.dart';
import 'weather.dart';
import 'dashboard.dart';
import 'forecast_header.dart';
import 'sky_dial.dart';
import 'hour_chart.dart';
import 'location_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kProfileMode) {
    int frames = 0, slow = 0;
    SchedulerBinding.instance.addTimingsCallback((batch) {
      for (final f in batch) {
        if (f.buildDuration.inMicroseconds > 16667 ||
            f.rasterDuration.inMicroseconds > 16667) {
          slow++;
        }
        if (++frames == 300) {
          debugPrint(
            'Mausam profile · $slow/300 frames above 16.67 ms on UI or raster thread',
          );
          frames = slow = 0;
        }
      }
    });
  }
  final data = await Forecast.load();
  final prefs = await SharedPreferences.getInstance();
  if (prefs.containsKey('language')) await prefs.remove('language');
  runApp(
    Mausam(
      data,
      prefs,
      pilot: pilotUrl.isEmpty ? null : Pilot(prefs, pilotUrl),
    ),
  );
}

class Mausam extends StatelessWidget {
  const Mausam(this.forecasts, this.prefs, {super.key, this.pilot});
  final Pilot? pilot;
  final List<Forecast> forecasts;
  final SharedPreferences prefs;
  @override
  Widget build(BuildContext context) => CupertinoApp(
    title: 'Mausam JK',
    debugShowCheckedModeBanner: false,
    theme: const CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: white,
      scaffoldBackgroundColor: navy,
    ),
    home: Home(forecasts, prefs, pilot: pilot),
  );
}

class Home extends StatefulWidget {
  const Home(this.forecasts, this.prefs, {super.key, this.pilot});
  final Pilot? pilot;
  final List<Forecast> forecasts;
  final SharedPreferences prefs;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  List<String> get choices => pilot ? region : places;
  late int index = choices
      .indexOf(
        widget.prefs.getString(pilot ? 'pilot-place' : 'place') ?? 'srinagar',
      )
      .clamp(0, choices.length - 1);
  late bool fahrenheit = widget.prefs.getBool('fahrenheit') ?? false;
  int tab = 0;
  Hour? preview;
  final scrub = ValueNotifier<double?>(null);
  final scroll = ScrollController(keepScrollOffset: false);
  final forecasts = <String, Forecast>{};
  final pending = <String>{}, failed = <String>{};
  Timer? timer, expiryTimer;
  bool get pilot => widget.pilot != null;
  String get id => choices[index];
  Forecast get data => forecasts[id] ?? widget.forecasts[pilot ? 0 : index];
  bool get missing => pilot && !forecasts.containsKey(id);

  @override
  void initState() {
    super.initState();

    if (!pilot) {
      unawaited(Reminders(widget.prefs).configure(pilot: false));
      publish();
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    for (final city in choices) {
      final saved = widget.pilot!.cached(city);
      if (saved != null) forecasts[city] = saved;
    }
    publish();
    companion.setMethodCallHandler((call) async {
      if (call.method != 'backgroundRefresh') return null;
      return backgroundRefresh();
    });
    unawaited(Reminders(widget.prefs).configure());
    refresh();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (missing || data.expired)) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    scrub.dispose();
    scroll.dispose();
    timer?.cancel();
    expiryTimer?.cancel();
    if (pilot) companion.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void publish() {
    scheduleExpiry();
    unawaited(
      syncCard(
        missing ? null : data,
        temp,
        saved: missing ? null : widget.prefs.getString(tripKey(data)),
      ),
    );
  }

  void scheduleExpiry() {
    expiryTimer?.cancel();
    if (missing || !pilot || data.expired) return;
    final remaining = data.expires.difference(
      DateTime.now().toUtc().add(const Duration(minutes: 330)),
    );
    expiryTimer = Timer(remaining, () {
      if (!mounted) return;
      setState(() => preview = null);
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        refresh();
      }
    });
  }

  // Cold launches, the resume callback and iOS refresh can overlap. Share one
  // future so each town evaluates hysteresis and publishes its cards once.
  final running = <String, Future<bool>>{};

  Future<bool> update(String city) => running.putIfAbsent(
    city,
    () => loadTown(city).whenComplete(() {
      running.remove(city);
    }),
  );

  Future<bool> loadTown(String city) async {
    if (!mounted || !pilot) return false;
    setState(() => pending.add(city));
    try {
      final result = await widget.pilot!.refresh(city);
      if (!mounted) return false;
      if (forecasts[city]?.retrieved != result.retrieved) {
        forecasts[city] = result;
        if (city == id) preview = null;
      }
      failed.remove(city);
      if (city == id) {
        scheduleExpiry();
        await syncCard(
          result,
          temp,
          saved: widget.prefs.getString(tripKey(result)),
        );
      }
      await Reminders(widget.prefs).check(result);
      return !result.expired;
    } catch (_) {
      failed.add(city);
      return false;
    } finally {
      pending.remove(city);
      if (mounted) setState(() {});
    }
  }

  Future<bool> backgroundRefresh() async {
    if (!pilot || !mounted) return false;
    final targets = Reminders(widget.prefs).towns;
    if (targets.isEmpty) return false;
    final results = await Future.wait(targets.map(update));
    return results.any((ok) => ok);
  }

  Future<void> refresh() async {
    if (!pilot) return;
    final targets = {id, ...Reminders(widget.prefs).towns};
    await Future.wait(targets.map(update));
  }

  String temp(int c) => '${fahrenheit ? (c * 1.8 + 32).round() : c}°';

  void pickCity() async {
    final next = await showCupertinoModalPopup<int>(
      context: context,
      builder: (_) => LocationSheet(
        forecasts: pilot
            ? [for (final place in choices) forecasts[place]]
            : widget.forecasts,
        current: index,
        temp: temp,
        pilot: pilot,
      ),
    );
    if (next != null && mounted) {
      setState(() {
        if (next != index && scroll.hasClients) scroll.jumpTo(0);
        index = next;
        preview = null;
      });
      publish();
      refresh();
      await widget.prefs.setString(pilot ? 'pilot-place' : 'place', id);
    }
  }

  Future<void> setUnit(bool next) async {
    setState(() => fahrenheit = next);
    publish();
    await widget.prefs.setBool('fahrenheit', next);
  }

  /// Everything that is not today's weather lives behind one button.
  void more() async {
    void push(Widget page) =>
        Navigator.of(context)
            .push(CupertinoPageRoute<void>(builder: (_) => page));
    final action = await showCupertinoModalPopup<VoidCallback>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          for (final (label, run) in <(String, VoidCallback)>[
            if (!missing)
              (
                'Reminders & sharing',
                () => push(
                  ToolsSheet(
                    data,
                    pilot
                        ? forecasts[index == 0 ? 'jammu' : 'srinagar']
                        : widget.forecasts[1 - index],
                    widget.prefs,
                  ),
                ),
              ),
            if (!missing && data.guide != null)
              (
                'Check the readings',
                () =>
                    push(FieldPage(data, widget.prefs, fahrenheit, initial: 3)),
              ),
            if (!missing)
              ('Offline & sources', () => push(Trust(data, widget.pilot))),
            (
              'Sky wallpapers',
              () => push(
                Wallpapers(missing || data.expired ? null : data.hours.first),
              ),
            ),
            (
              fahrenheit ? 'Use °C, mm and cm' : 'Use °F and inches',
              () => setUnit(!fahrenheit),
            ),
            ('About this forecast', about),
          ])
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, run),
              child: Text(label),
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

  String get status {
    if (!pilot) {
      return 'Fictional demo · ${date(data.asOf)} · ${hour(data.asOf)} IST';
    }
    if (pending.contains(id)) return 'Refreshing…';
    if (missing) return 'Open-Meteo estimate';
    return [
      if (data.expired) 'Expired',
      if (failed.contains(id)) 'Refresh failed',
      'Open-Meteo estimate',
      data.expired
          ? '${date(data.asOf)}, ${hour(data.asOf)}'
          : '${date(data.asOf)} · ${hour(data.asOf)} IST · ${data.age}',
    ].join(' · ');
  }

  void about() => pilot
      ? details(context, 'Forecast source', [
          'Open-Meteo · CC BY 4.0. Hourly provider blend. Conditions grouped and values rounded. No station observation.',
          if (!missing)
            'Retrieved ${date(data.retrieved!)} at ${clock(data.retrieved!)}. Estimate valid until ${date(data.expires)} at ${clock(data.expires)}. Grid elevation ${data.elevation} m.',
          'Sky effects reflect the selected model hour. Verify warnings with the agencies in Map & alerts.',
        ])
      : details(context, 'Demo mode', [
          'Fictional weather for ${data.city} on ${date(data.asOf)} at ${clock(data.asOf)}. This sample is stored on your phone.',
          'Fictional demo · No station observation. The estimate expired at ${clock(data.expires)}. Sky effects reflect the selected sample hour.',
          'Live warnings have not been checked. Use official sources for safety and travel decisions.',
        ]);

  @override
  Widget build(BuildContext context) {
    final displayed = preview ?? data.hours.first;

    final safe = MediaQuery.paddingOf(context);
    void choose(Hour? h) {
      if (mounted) setState(() => preview = h);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CupertinoPageScaffold(
        child: Stack(
          fit: StackFit.expand,
          children: [
            TickerMode(
              enabled: ModalRoute.isCurrentOf(context) ?? true,
              child: WeatherSky(
                missing || data.expired ? null : displayed,
                scrub: scrub,
              ),
            ),
            if (tab != 0)
              const ColoredBox(color: Color(0x58032240))
            else
              ListenableBuilder(
                listenable: scroll,
                builder: (context, _) {
                  final offset = scroll.hasClients
                      ? scroll.positions.last.pixels
                      : 0.0;
                  return IgnorePointer(
                    child: ColoredBox(
                      color: navy.withValues(
                        alpha: (offset / 370).clamp(0, .83),
                      ),
                    ),
                  );
                },
              ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: ListView(
                    controller: scroll,
                    key: ValueKey('$id-$tab'),
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + safe.bottom),
                    children: [
                      ForecastHeader(
                        place: titleCase(id),
                        status: status,
                        refreshable: pilot,
                        city: pickCity,
                        onStatus: pilot ? refresh : about,
                        more: more,
                      ),
                      if (tab == 0 && missing) ...[
                        const SizedBox(height: 48),
                        Panel(
                          child: Column(
                            children: [
                              Text(
                                pending.contains(id)
                                    ? 'Checking the forecast…'
                                    : 'No saved forecast for ${titleCase(id)}.',
                              ),
                              if (!pending.contains(id))
                                Tap(
                                  onTap: refresh,
                                  child: const Text('Try again'),
                                ),
                            ],
                          ),
                        ),
                      ] else if (tab == 0) ...[
                        SkyDial(
                          data,
                          temp,
                          preview,
                          choose: choose,
                          scrub: scrub,
                          open: (i) =>
                              showHours(context, data, temp, i, choose),
                        ),
                        if (data.guide != null && !data.expired)
                          FieldEntry(
                            key: ValueKey((data.id, data.retrieved)),
                            data,
                            widget.prefs,
                            fahrenheit,
                          ),
                        const SizedBox(height: 12),
                        Dashboard(
                          key: ValueKey(data.id),
                          preview: preview,
                          data,
                          temp,
                          onPreview: choose,
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
                        ...local(),
                      ],
                      const SizedBox(height: 8),
                      if (pilot)
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          children: [
                            credit(
                              'Weather by Open-Meteo',
                              'https://open-meteo.com/',
                            ),
                            credit(
                              'CC BY 4.0',
                              'https://creativecommons.org/licenses/by/4.0/',
                            ),
                          ],
                        )
                      else
                        const Text(
                          'Fictional demo. Not a real forecast.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: secondary, fontSize: 13),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: safe.bottom + 105,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00101324), Color(0xff101324), navy],
                      stops: [0, .37, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: safe.bottom + 8,
              left: 14,
              right: 14,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Row(
                    children: [
                      for (final (i, name) in [
                        'Weather',
                        'Map & alerts',
                      ].indexed)
                        Expanded(
                          child: Semantics(
                            selected: tab == i,
                            child: Tap(
                              onTap: () => setState(() {
                                if (scroll.hasClients) scroll.jumpTo(0);
                                tab = i;
                                preview = null;
                              }),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    [
                                      CupertinoIcons.compass,
                                      CupertinoIcons.map,
                                    ][i],
                                    color: i == tab ? saffron : secondary,
                                    size: 25,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    name,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: i == tab ? saffron : secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (!missing && !data.expired)
                        Expanded(
                          child: AskButton(
                            Outlook(data, temp),
                            pilot: widget.pilot,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> visit(String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on PlatformException {
      /* offer the address below */
    }
    if (mounted) details(context, 'Unable to open link', [url]);
  }

  Widget credit(String name, String url) => Tap(
    onTap: () => visit(url),
    child: Text(
      '$name ↗',
      style: const TextStyle(color: secondary, fontSize: 13),
    ),
  );

  Widget agency(String name, String detail, String url) => Tap(
    onTap: () => visit(url),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  detail,
                  style: const TextStyle(color: secondary, fontSize: 14),
                ),
              ],
            ),
          ),
          const Icon(CupertinoIcons.arrow_up_right, size: 18, color: aqua),
        ],
      ),
    ),
  );

  List<Widget> local() => [
    const Heading('Official warnings'),
    Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live warnings unavailable',
            style: TextStyle(
              color: saffron,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Warnings and road status are not checked in this app. Open the official pages.',
            style: TextStyle(fontSize: 15, height: 1.35),
          ),
          const SizedBox(height: 8),
          for (final (name, detail, url) in const [
            (
              'IMD',
              'District weather warnings',
              'https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php',
            ),
            ('NDMA SACHET', 'Disaster alerts', 'https://sachet.ndma.gov.in/'),
            (
              'J&K Traffic Police',
              'NH-44 and road status',
              'https://trafficpolice.jk.gov.in/',
            ),
          ]) ...[hairline, agency(name, detail, url)],
        ],
      ),
    ),
    if (!missing) ...[
      const SizedBox(height: 16),
      Atlas(data, imperial: fahrenheit, key: ValueKey((id, data.retrieved))),
    ],
    if (pilot) RadarView(widget.pilot!),
    if (!pilot) ...[
      const SizedBox(height: 16),
      const Heading('Sample reports'),
      for (final r in data.reports)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['title'], style: display.copyWith(fontSize: 19)),
              const SizedBox(height: 6),
              Text(r['text']),
              const SizedBox(height: 8),
              Text(
                'Reviewed demo · ${date(ist(r['issued']))} · ${clock(ist(r['issued']))}',
                style: const TextStyle(fontSize: 13, color: secondary),
              ),
            ],
          ),
        ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Strong winds · Cancelled',
              style: display.copyWith(fontSize: 19),
            ),
            const Text(
              'Fictional exercise history',
              style: TextStyle(fontSize: 13, color: secondary),
            ),
            for (final n in data.history.reversed)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '${titleCase(n['action'])} · ${(n['places'] as List).isEmpty ? 'All areas withdrawn' : (n['places'] as List).map((v) => titleCase(v)).join(', ')}\n${date(ist(n['issued']))} · ${clock(ist(n['issued']))}',
                  style: const TextStyle(fontSize: 15, height: 1.45),
                ),
              ),
          ],
        ),
      ),
    ],
  ];
}
