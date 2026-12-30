import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'components.dart';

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
        middle: Text('Offline & sources'),
      ),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  const Heading('Save 48 hours for travel'),
                  if (p != null) ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final place in region)
                          Choice(
                            titleCase(place),
                            on: place == selected,
                            onTap: loading != null
                                ? () {}
                                : () => setState(() {
                                    selected = place;
                                    failure = null;
                                  }),
                          ),
                      ],
                    ),
                    Tap(
                      onTap: loading != null ? () {} : save,
                      child: Text(
                        loading != null
                            ? 'Loading…'
                            : 'Save ${titleCase(selected)} on this phone',
                        style: const TextStyle(color: aqua),
                      ),
                    ),
                    if (failure != null) Text(failure!),
                  ],
                  if (data == null || data.travel.length != 48)
                    const Text('Nothing saved for this town yet.')
                  else ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        '${data.demo ? 'Fictional demo' : 'Open-Meteo estimate'} · saved ${date(data.retrieved ?? data.asOf)}, ${clock(data.retrieved ?? data.asOf)}',
                        style: const TextStyle(color: secondary, fontSize: 13),
                      ),
                    ),
                    if (data.expired)
                      const Text(
                        'Expired. Historical reference only. Refresh before travel.',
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
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: MergeSemantics(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 2, child: Text(hour(h.time))),
                                Expanded(
                                  flex: 2,
                                  child: Text('${h.temperature} °C'),
                                ),
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    [
                                      h.sky.describe(h.night),
                                      if ((h.precipitation ?? 0) > 0)
                                        '${h.precipitation} mm',
                                      if ((h.snow ?? 0) > 0)
                                        '${h.snow} cm snow',
                                      if (h.precipitation == null ||
                                          h.snow == null)
                                        'rain or snow amount unavailable',
                                      h.visibilityM == null
                                          ? 'visibility unavailable'
                                          : '${h.visibilityM} m visibility',
                                    ].join(' · '),
                                    style: const TextStyle(
                                      color: secondary,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  const Heading('Sources & privacy'),
                  const Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fictional demos are invented. Open-Meteo estimates describe a model grid. No station observations are connected. CAMS model estimate, not a CPCB station. US and European indices are separate from India NAQI.',
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Open-Meteo and CAMS · CC BY 4.0 · rounded, grouped and converted. Weather data by RainViewer · past frames only, local coverage unverified.',
                        ),
                        SizedBox(height: 8),
                        Text(
                          'No analytics or GPS. The server receives the selected place, not your precise coordinates. If you allow it in Ask, your typed question and the town also go through our server to Claude, an AI service by Anthropic. Our server does not save the question. Estimates stay on this phone and paired Apple surfaces. External links open separately.',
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
