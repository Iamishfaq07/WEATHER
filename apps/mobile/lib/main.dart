import 'dart:async';

import 'pilot.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'components.dart';
import 'weather.dart';
import 'dashboard.dart';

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
    if (!pilot) return;
    WidgetsBinding.instance.addObserver(this);
    for (final city in places) {
      final saved = widget.pilot!.cached(city);
      if (saved != null) forecasts[city] = saved;
    }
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
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Jammu & Kashmir'),
        message: Text(pilot ? 'Choose a location' : 'Choose a demo location'),
        actions: [
          for (final (i, place) in widget.forecasts.indexed)
            CupertinoActionSheetAction(
              isDefaultAction: i == index,
              onPressed: () => Navigator.pop(ctx, i),
              child: Text(
                pilot
                    ? place.city
                    : '${place.city}   ${temp(place.hours.first.temperature)}',
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (next != null && mounted) {
      setState(() => index = next);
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
      await widget.prefs.setBool('fahrenheit', next);
    }
  }

  void about() => pilot
      ? details(context, 'Forecast source', [
          'Open-Meteo · CC BY 4.0. Hourly provider blend. Conditions grouped and values rounded. No station observation.',
          if (!missing)
            'Retrieved ${date(data.retrieved!)} at ${clock(data.retrieved!)}. Estimate valid until ${date(data.expires)} at ${clock(data.expires)}. Grid elevation ${data.elevation} m.',
          'Illustrated scenery. Verify warnings with the agencies in Alerts.',
        ])
      : details(context, 'Demo mode', [
          'Fictional weather for ${data.city} on ${date(data.asOf)} at ${clock(data.asOf)}. This sample is stored on your phone.',
          'Model estimate · No station observation. The estimate expired at ${clock(data.expires)}. The landscape is an illustration.',
          'Live warnings have not been checked. Use official sources for safety and travel decisions.',
        ]);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final height = size.height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CupertinoPageScaffold(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              right: 0,
              left: 0,
              height: height * .90,
              child: Image.asset(
                'assets/${data.id}.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, .15),
                gaplessPlayback: true,
                color: pilot && !missing && data.hours.first.night
                    ? const Color(0xff52649d)
                    : null,
                colorBlendMode: BlendMode.modulate,
                excludeFromSemantics: true,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: tab == 0
                      ? [
                          const Color(0x40032858),
                          const Color(0x83042d5c),
                          const Color(0x03002244),
                          const Color(0x0a06244a),
                          navy,
                        ]
                      : [
                          const Color(0x74052345),
                          const Color(0x78052345),
                          const Color(0x66062345),
                          const Color(0x88062345),
                          navy,
                        ],
                  stops: const [0, .33, .43, .49, .9],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: ListView(
                    key: ValueKey('${data.id}-$tab'),
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + safe.bottom),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Tap(
                            onTap: about,
                            label: pilot
                                ? 'Forecast source'
                                : 'Demo mode and sources',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x55062143),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    CupertinoIcons.info_circle,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    pilot ? 'Pilot' : 'Demo',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Tap(
                            onTap: settings,
                            label: 'Temperature unit',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x55062143),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '°$unit',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    CupertinoIcons.slider_horizontal_3,
                                    size: 15,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (tab == 0 && missing) ...[
                        cityTitle(),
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
                            minHeight: (height * .535 - safe.top - 48).clamp(
                              220,
                              470,
                            ),
                          ),
                          child: Column(
                            children: [
                              cityTitle(),
                              Padding(
                                padding: const EdgeInsets.only(left: 22),
                                child: Text(
                                  temp(data.hours.first.temperature),
                                  style: const TextStyle(
                                    fontSize: 100,
                                    height: 1.04,
                                    letterSpacing: -5,
                                    fontWeight: FontWeight.w200,
                                    shadows: shadow,
                                  ),
                                ),
                              ),
                              Text(
                                data.hours.first.sky.describe(
                                  data.hours.first.night,
                                ),
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w500,
                                  shadows: shadow,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'H:${temp(data.days.first.high)}   L:${temp(data.days.first.low)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  shadows: shadow,
                                ),
                              ),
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
                        Dashboard(data, temp),
                      ] else ...[
                        cityTitle(),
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
              height: safe.bottom + 98,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00082849), navy],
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
                                    borderRadius: BorderRadius.circular(32),
                                    color: i == tab
                                        ? const Color(0x38ffffff)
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
                                          color: i == tab ? aqua : white,
                                          fontWeight: FontWeight.w600,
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget cityTitle() => Center(
    child: Tap(
      onTap: pickCity,
      label: 'Change location, ${data.city}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 22),
          Flexible(
            child: Text(
              data.city,
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w500,
                letterSpacing: -1,
                shadows: shadow,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(CupertinoIcons.chevron_down, size: 16),
        ],
      ),
    ),
  );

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
