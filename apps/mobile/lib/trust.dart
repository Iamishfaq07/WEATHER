import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'components.dart';
import 'language.dart';
import 'pilot.dart';
import 'weather.dart';

class Trust extends StatefulWidget {
  const Trust(this.data, this.pilot, {super.key});
  final Forecast data;
  final Pilot? pilot;
  @override
  State<Trust> createState() => _TrustState();
}

class _TrustState extends State<Trust> {
  late String selected = widget.data.id;
  String? loading;
  String? failure;
  bool greeting = false;
  late final Timer tick;
  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      loading = selected;
      failure = null;
    });
    try {
      await widget.pilot!.refresh(selected);
    } on Exception {
      failure =
          'Download failed. Any earlier snapshot keeps its original expiry.';
    } finally {
      if (mounted) setState(() => loading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pilot;
    final data = p == null ? widget.data : p.cached(selected);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Sources & offline'),
      ),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  const Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What you’re reading',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Fictional demos are invented. Open-Meteo estimates describe a model grid. No station observations are connected. CAMS model estimate, not a CPCB station. US and European indices are separate from India NAQI.',
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Open-Meteo and CAMS · CC BY 4.0 · rounded, grouped and converted. Weather data by RainViewer · past frames only, local coverage unverified.',
                        ),
                        SizedBox(height: 8),
                        Text(
                          'No analytics or GPS. The private server receives the selected place, not your precise coordinates. Estimates stay on this phone and paired Apple surfaces. External links open separately.',
                        ),
                      ],
                    ),
                  ),
                  for (final link in {
                    'IMD · official warnings': 'https://mausam.imd.gov.in/responsive/districtWiseWarningGIS.php',
                    'SACHET · official alerts': 'https://sachet.ndma.gov.in/',
                    'Open-Meteo': 'https://open-meteo.com/',
                    'CC BY 4.0': 'https://creativecommons.org/licenses/by/4.0/',
                    'RainViewer': 'https://www.rainviewer.com/api.html',
                  }.entries)
                    Tap(
                      onTap: () => launchUrl(Uri.parse(link.value)),
                      child: Text(
                        '↗ ${link.key}',
                        style: const TextStyle(color: aqua),
                      ),
                    ),
                  LocalCards(
                    (_) => LanguagePicker(key: ValueKey(language.value)),
                  ),
                  Tap(
                    onTap: () => setState(() => greeting = !greeting),
                    child: const Text(
                      'Kashmiri greeting · needs native review',
                    ),
                  ),
                  if (greeting)
                    const Text(
                      'آداب',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 27),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Offline travel · 48 hours',
                    style: display.copyWith(fontSize: 24),
                  ),
                  if (p != null) ...[
                    Wrap(
                      spacing: 12,
                      children: [
                        for (final place in region)
                          Tap(
                            onTap: loading != null
                                ? () {}
                                : () => setState(() {
                                    selected = place;
                                    failure = null;
                                  }),
                            child: Text(
                              titleCase(place),
                              style: TextStyle(
                                color: place == selected ? saffron : white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Tap(
                      onTap: loading != null ? () {} : save,
                      child: Text(
                        loading != null
                            ? 'Loading…'
                            : 'Save ${titleCase(selected)} on this phone',
                      ),
                    ),
                    if (failure != null) Text(failure!),
                  ],
                  if (data == null || data.travel.length != 48)
                    const Text(
                      'No stored pack. More towns require the regional writer.',
                    )
                  else ...[
                    Text(
                      '${data.city} · ${data.demo ? 'Fictional demo' : 'Open-Meteo estimate · CC BY 4.0'} · ${data.ageLabel} · ${date(data.asOf)} ${clock(data.asOf)} · valid to ${date(data.expires)} ${clock(data.expires)} · IST',
                      style: const TextStyle(color: saffron),
                    ),
                    if (data.expired)
                      const Text(
                        'Expired. Historical reference only. Refresh before travel.',
                      ),
                    for (final card in data.cards.where(
                      (c) => c['key'] == 'verification',
                    ))
                      Panel(
                        child: Text(
                          "${card['title']}\n${card['lines'].join('\n')}\n${card['source']}",
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (data != null && data.travel.length == 48)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: data.travel.length,
                  itemBuilder: (context, i) {
                    final h = data.travel[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (i == 0 ||
                            date(h.time) != date(data.travel[i - 1].time))
                          Text(
                            date(h.time),
                            style: display.copyWith(fontSize: 22),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '${hour(h.time)} IST · ${h.temperature} °C · ${h.sky.describe(h.night)} · ${h.precipitation ?? "–"} mm · ${h.snow ?? "–"} cm snow · ${h.visibilityM ?? "–"} m visibility',
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
