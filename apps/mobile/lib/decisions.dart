import 'language.dart';
import 'trend.dart';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'components.dart';
import 'weather.dart';

const modes = ['Student', 'Driver', 'Tourist', 'Farmer'];

class DecisionsView extends StatefulWidget {
  const DecisionsView(this.data, {super.key, this.inches = false});
  final Forecast data;
  final bool inches;
  @override
  State<DecisionsView> createState() => _DecisionState();
}

class _DecisionState extends State<DecisionsView> {
  String audience = 'Student';
  bool week = false;
  double? indoor;
  DateTime? measured;
  @override
  Widget build(BuildContext context) {
    return LocalCards((context) => content(context));
  }

  Widget content(BuildContext context) {
    final data = widget.data;
    if (data.expired || data.cards.isEmpty) {
      return Panel(
        child: Text(
          data.expired
              ? 'This forecast expired. Refresh for decision cards.'
              : 'Decision cards unavailable.',
        ),
      );
    }
    final list = data.cards
        .where((c) => c['key'] != (week ? 'snow24' : 'snow7'))
        .toList();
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
        Text(tr('Plan the day'), style: display.copyWith(fontSize: 26)),
        LanguagePicker(key: ValueKey(language.value)),
        Wrap(
          spacing: 8,
          children: [
            for (final name in modes)
              Semantics(
                selected: audience == name,
                child: Tap(
                  onTap: () => setState(() => audience = name),
                  child: Text(
                    tr(name),
                    style: TextStyle(
                      fontFamilyFallback: const [
                        'NotoSansArabic',
                        'NotoSansDevanagari',
                      ],
                      color: audience == name ? saffron : secondary,
                      decoration: audience == name
                          ? TextDecoration.underline
                          : null,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final c in sorted)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c['level'] != null)
                  Text(
                    '${data.city} · ${tr(c['level']).toUpperCase()}',
                    style: TextStyle(
                      color: switch (c['level']) {
                        'red' => const Color(0xffffa6a1),
                        'yellow' => const Color(0xffffe389),
                        _ => saffron,
                      },
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(tr(c['title']), style: display.copyWith(fontSize: 22)),
                if (c['key'].startsWith('snow'))
                  Wrap(
                    spacing: 16,
                    children: [
                      for (final v in [false, true])
                        Semantics(
                          selected: week == v,
                          child: Tap(
                            onTap: () => setState(() => week = v),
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
                if (c['key'] == 'air' && data.air != null)
                  Trend(data, 'air', false),
                if (c['key'] == 'timing') ...[
                  Trend(data, 'wet', widget.inches),
                  if (data.hours.any((h) => (h.snow ?? 0) > 0))
                    Trend(data, 'snow', widget.inches),
                ],
                for (final line in c[widget.inches ? 'imperial' : 'lines'])
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      tr(line),
                      style: const TextStyle(fontSize: 16, height: 1.35),
                    ),
                  ),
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
                if (c['key'] == 'visibility')
                  Wrap(
                    spacing: 16,
                    children: [
                      for (final link in {
                        'NH-44 traffic': 'https://trafficpolice.jk.gov.in/',
                        'Airport': 'https://www.aai.aero/en/airports/srinagar',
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
                const SizedBox(height: 16),
                Text(
                  tr(c['source']),
                  style: const TextStyle(
                    color: secondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
