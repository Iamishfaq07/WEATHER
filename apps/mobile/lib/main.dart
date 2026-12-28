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
import 'location_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final data = await Forecast.load();
  final prefs = await SharedPreferences.getInstance();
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
  late int index = widget.prefs.getString('place') == 'jammu' ? 1 : 0;
  late bool fahrenheit = widget.prefs.getBool('fahrenheit') ?? false;
  int tab = 0;
  Hour? preview;
  final forecasts = <String, Forecast>{};
  final pending = <String>{}, failed = <String>{};
  Timer? timer;
  bool get pilot => widget.pilot != null;
  String get id => places[index];
  Forecast get data => forecasts[id] ?? widget.forecasts[index];
  bool get missing => pilot && !forecasts.containsKey(id);

  @override
  void initState() {
    super.initState();
    if (!pilot) {
      publish();
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    for (final city in places) {
      final saved = widget.pilot!.cached(city);
      if (saved != null) forecasts[city] = saved;
    }
    publish();
    refresh();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (missing || data.expired)) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void publish() => unawaited(syncCard(missing ? null : data, temp));

  Future<void> refresh() async {
    final city = id;
    if (!pilot || pending.contains(city)) return;
    setState(() => pending.add(city));
    try {
      final result = await widget.pilot!.refresh(city);
      if (!mounted) return;
      if (forecasts[city]?.retrieved != result.retrieved) {
        forecasts[city] = result;
      }
      failed.remove(city);
      if (city == id) publish();
    } catch (_) {
      failed.add(city);
    } finally {
      if (mounted) setState(() => pending.remove(city));
    }
  }

  String temp(int c) => '${fahrenheit ? (c * 1.8 + 32).round() : c}°';
  String get unit => fahrenheit ? 'F' : 'C';

  void pickCity() async {
    final next = await showCupertinoModalPopup<int>(
      context: context,
      builder: (_) => LocationSheet(
        forecasts: pilot
            ? [for (final place in places) forecasts[place]]
            : widget.forecasts,
        current: index,
        temp: temp,
        pilot: pilot,
      ),
    );
    if (next != null && mounted) {
      setState(() => index = next);
      publish();
      refresh();
      await widget.prefs.setString('place', data.id);
    }
  }

  void settings() async {
    final next = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Temperature unit'),
        message: const Text('Saved on this iPhone'),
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
          'Model estimate · No station observation. The estimate expired at ${clock(data.expires)}. Sky effects reflect the selected sample hour.',
          'Live warnings have not been checked. Use official sources for safety and travel decisions.',
        ]);

  @override
  Widget build(BuildContext context) {
    final displayed = preview ?? data.hours.first;
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final height = size.height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CupertinoPageScaffold(
        child: Stack(
          fit: StackFit.expand,
          children: [
            WeatherSky(missing || data.expired ? null : displayed),
            if (tab != 0) const ColoredBox(color: Color(0x58032240)),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: ListView(
                    key: ValueKey('${data.id}-$tab'),
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + safe.bottom),
                    children: [
                      ForecastHeader(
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
                                    : 'No saved forecast for ${data.city}.',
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
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (height * .425 - safe.top - 98).clamp(
                              188,
                              306,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Reading(data, temp, preview),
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
                                                      ? 'Saved estimate'
                                                      : 'Open-Meteo estimate'} · ${clock(data.asOf)}',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          CupertinoIcons.refresh,
                                          size: 15,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 18),
                            ],
                          ),
                        ),
                        if (pilot && failed.contains(id))
                          const Panel(
                            child: Text(
                              'Refresh failed. Showing the last saved forecast.',
                            ),
                          ),
                        Dashboard(
                          data,
                          temp,
                          onPreview: (hour) {
                            if (mounted) setState(() => preview = hour);
                          },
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
                            'Demo · ${date(data.asOf)} · ${clock(data.asOf)}\nModel estimate · Source information',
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
              height: safe.bottom + 103,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00061930), Color(0xf7061930), navy],
                      stops: [0, .62, 1],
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
                      Expanded(
                        child: Panel(
                          navigation: true,
                          padding: const EdgeInsets.all(5),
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
                                      onTap: () => setState(() => tab = i),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            32,
                                          ),
                                          color: i == tab
                                              ? const Color(0x2bffffff)
                                              : null,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              [
                                                CupertinoIcons.cloud_sun_fill,
                                                CupertinoIcons
                                                    .antenna_radiowaves_left_right,
                                                CupertinoIcons.bell_fill,
                                              ][i],
                                              color: i == tab ? aqua : white,
                                              size: 23,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              name,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: i == tab
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                color: i == tab
                                                    ? aqua
                                                    : secondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (!missing && !data.expired) ...[
                        const SizedBox(width: 12),
                        AskButton(Outlook(data, temp)),
                      ],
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
          const SectionTitle(CupertinoIcons.bell_fill, 'Official alerts'),
          const Text(
            'Live warnings unavailable',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          const Text(
            'No successful warning check yet. Check the agencies directly for current notices.',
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
