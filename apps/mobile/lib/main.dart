import 'package:flutter/foundation.dart' show kProfileMode, debugPrint;
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import 'language.dart';
import 'trust.dart';
import 'atlas.dart';
import 'radar.dart';
import 'tools_sheet.dart';
import 'reminders.dart';

import 'dart:async';

import 'pilot.dart';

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
  await loadLanguages();
  language.value = (prefs.getInt('language') ?? 0).clamp(0, 2);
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
    language.addListener(publish);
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
    language.removeListener(publish);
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
    unawaited(syncCard(missing ? null : data, temp));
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
        await syncCard(result, temp);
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
  String get unit => fahrenheit ? 'F' : 'C';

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

  void settings() async {
    final next = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Temperature and precipitation'),
        message: const Text('Celsius uses mm and cm. Fahrenheit uses inches.'),
        actions: [
          for (final f in [false, true])
            CupertinoActionSheetAction(
              isDefaultAction: fahrenheit == f,
              onPressed: () => Navigator.pop(ctx, f),
              child: Text(f ? 'Fahrenheit (°F)' : 'Celsius (°C)'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (next != null && mounted) {
      setState(() => fahrenheit = next);
      publish();
      await widget.prefs.setBool('fahrenheit', next);
    }
  }

  void about() => pilot
      ? details(context, 'Forecast source', [
          'Open-Meteo · CC BY 4.0. Hourly provider blend. Conditions grouped and values rounded. No station observation.',
          if (!missing)
            'Retrieved ${date(data.retrieved!)} at ${clock(data.retrieved!)}. Estimate valid until ${date(data.expires)} at ${clock(data.expires)}. Grid elevation ${data.elevation} m.',
          'Sky effects reflect the selected model hour. Verify warnings with the agencies in Alerts.',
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
                        data: data,
                        pilot: pilot,
                        missing: missing,
                        unit: unit,
                        city: pickCity,
                        source: about,
                        settings: settings,
                        wallpapers: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => Wallpapers(
                              missing || data.expired ? null : data.hours.first,
                            ),
                          ),
                        ),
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
                        const SizedBox(height: 20),
                        if (pilot)
                          Tap(
                            onTap: refresh,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xa0092748),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      pending.contains(id)
                                          ? 'Refreshing…'
                                          : '${data.expired
                                                ? 'Expired · ${date(data.asOf)}'
                                                : failed.contains(id)
                                                ? 'Saved · ${data.ageLabel}'
                                                : data.ageLabel} · ${clock(data.asOf)}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(CupertinoIcons.refresh, size: 15),
                                ],
                              ),
                            ),
                          ),
                        if (pilot && failed.contains(id))
                          const Panel(
                            child: Text(
                              'Refresh failed. Showing the last saved forecast.',
                            ),
                          ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          children: [
                            Tap(
                              onTap: () => Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) => Trust(data, widget.pilot),
                                ),
                              ),
                              child: const Text(
                                'Sources & offline',
                                style: TextStyle(color: aqua, fontSize: 15),
                              ),
                            ),
                            Tap(
                              onTap: () => Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) => ToolsSheet(
                                    data,
                                    pilot
                                        ? forecasts[index == 0
                                              ? "jammu"
                                              : "srinagar"]
                                        : widget.forecasts[1 - index],
                                    widget.prefs,
                                  ),
                                ),
                              ),
                              child: const Text(
                                'Day planner',
                                style: TextStyle(color: aqua, fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                        Dashboard(
                          key: ValueKey(data.id),
                          preview: preview,
                          data,
                          temp,
                          onPreview: choose,
                        ),
                      ] else ...[
                        const SizedBox(height: 24),
                        if (tab == 1) ...live() else ...alerts(),
                      ],
                      if (pilot)
                        Panel(
                          child: Column(
                            children: [
                              agency(
                                'Weather by Open-Meteo',
                                'https://open-meteo.com/',
                              ),
                              agency(
                                'CC BY 4.0 · Rounded and grouped',
                                'https://creativecommons.org/licenses/by/4.0/',
                              ),
                              Tap(
                                onTap: about,
                                child: const Text('Forecast source and timing'),
                              ),
                            ],
                          ),
                        )
                      else
                        Tap(
                          onTap: about,
                          child: Text(
                            'Demo · ${date(data.asOf)} · ${clock(data.asOf)}\nFictional demo · Source information',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: secondary,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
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
                        'JK Live',
                        'Alerts',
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
                                      CupertinoIcons
                                          .antenna_radiowaves_left_right,
                                      CupertinoIcons.bell,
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
                        Expanded(child: AskButton(Outlook(data, temp))),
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

  List<Widget> live() => [
    if (!missing)
      Atlas(data, imperial: fahrenheit, key: ValueKey((id, data.retrieved))),
    if (pilot) RadarView(widget.pilot!),
    if (pilot)
      const Panel(
        child: Text(
          'Local reports are unavailable. No publisher feed is connected.',
        ),
      ),
    if (!pilot)
      for (final r in data.reports)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle(
                CupertinoIcons.antenna_radiowaves_left_right,
                'JK Live · Sample report',
              ),
              Text(
                r['title'],
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 23,
                ),
              ),
              const SizedBox(height: 10),
              Text(r['text']),
              const SizedBox(height: 16),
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
          const SectionTitle(CupertinoIcons.car_fill, 'NH44 travel'),
          const Text(
            'Current traffic status unavailable. No live traffic order has been checked.',
          ),
          agency('J&K Traffic Police', 'https://trafficpolice.jk.gov.in/'),
        ],
      ),
    ),
  ];

  Widget agency(String name, String url) => Tap(
    onTap: () async {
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
    },
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            style: const TextStyle(color: aqua, fontWeight: FontWeight.w600),
          ),
        ),
        const Icon(CupertinoIcons.arrow_up_right, size: 18, color: aqua),
      ],
    ),
  );

  List<Widget> alerts() => [
    Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalCards(
            (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionTitle(CupertinoIcons.bell_fill, tr('Official alerts')),
                Text(
                  tr('Live warnings unavailable'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(tr('Check IMD and SACHET directly.')),
                LanguagePicker(key: ValueKey(language.value)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          agency('NDMA SACHET', 'https://sachet.ndma.gov.in/'),
          hairline,
          agency(
            'IMD district warnings',
            'https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php',
          ),
        ],
      ),
    ),
    if (!pilot)
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle(
              CupertinoIcons.clock,
              'Fictional exercise history',
            ),
            const Text(
              'Strong winds · Cancelled',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            for (final n in data.history.reversed)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  '${titleCase(n['action'])} · ${(n['places'] as List).isEmpty ? 'All areas withdrawn' : (n['places'] as List).map((v) => titleCase(v)).join(', ')}\n${date(ist(n['issued']))} · ${clock(ist(n['issued']))}',
                  style: const TextStyle(fontSize: 15, height: 1.45),
                ),
              ),
          ],
        ),
      ),
  ];
}
