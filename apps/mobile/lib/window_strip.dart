import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

/// The dot at time t selects the interval (t, t+1]. The amount stamped at t
/// belongs to the previous interval, even if the condition is already rain.
typedef Brief = ({String headline, String detail, int start, int end});

String intervalLabel(DateTime from, DateTime to) {
  final samePeriod = from.day == to.day && from.hour ~/ 12 == to.hour ~/ 12;
  final suffix = from.day == to.day ? '' : ' (+1 day)';
  return "${samePeriod ? hour(from).split(' ').first : hour(from)}–${hour(to)}$suffix";
}

Brief? weatherBrief(Forecast data, int index, bool imperial) {
  if (data.expired || data.travel.length < 25 || index < 0 || index > 23) {
    return null;
  }
  final now = data.travel[index];
  final next = data.travel[index + 1];
  String amount(num n, bool snow) => imperial
      ? '${(n / (snow ? 2.54 : 25.4)).toStringAsFixed(2)} in'
      : '$n ${snow ? "cm" : "mm"}';
  final first = data.hours.first;
  final timing = data.cards.where((c) => c['key'] == 'timing').firstOrNull;
  final wet = data.windows.where((w) => w['kind'] != 'dry').firstOrNull;
  final ending =
      (first.precipitation ?? 0) > 0 ||
      (first.snow ?? 0) > 0 ||
      (first.rain ?? 0) > 0;
  if (index == 0 && ending) {
    final snow = (first.snow ?? 0) > 0;
    final total = (first.precipitation ?? 0) > 0
        ? first.precipitation!
        : first.rain ?? 0;
    return (
      headline: snow
          ? 'Snow · ${amount(first.snow!, true)}'
          : 'Precipitation · ${amount(total, false)}',
      detail: 'Hour ending ${hour(first.time)} · ${first.probability}% chance',
      start: 0,
      end: 0,
    );
  }
  if (index == 0 &&
      wet != null &&
      (first.probability ?? 0) < 30 &&
      !wetSignal(first.sky)) {
    final start = ist(wet['start']), end = ist(wet['end']);
    return (
      headline:
          '${titleCase(wet["kind"])} expected · ${intervalLabel(start, end)}${wet["continues"] == true ? " or later" : ""}',
      detail:
          '${amount(wet["amount"], wet["unit"] == "cm")} total · ${wet["probability"]}% peak chance',
      start: start.difference(data.asOf).inHours,
      end: end.difference(data.asOf).inHours,
    );
  }
  if (index == 0 &&
      wet == null &&
      data.windows.any(
        (w) =>
            w['kind'] == 'dry' &&
            ist(w['start']) == data.asOf &&
            ist(w['end']) == data.asOf.add(const Duration(hours: 24)),
      ) &&
      !wetSignal(first.sky) &&
      (first.probability ?? 0) < 30) {
    return (
      headline: 'Dry weather expected',
      detail:
          'Next 24 hours · up to ${data.windows.first["probability"]}% chance',
      start: 0,
      end: 24,
    );
  }
  if (index == 0 && timing != null) {
    return (
      headline:
          (imperial ? timing['imperial_title'] : timing['title']) as String,
      detail: 'Hourly precipitation outlook',
      start: 0,
      end: 0,
    );
  }
  final snow = (next.snow ?? 0) > 0;
  final n = snow ? next.snow : next.precipitation;
  final name = snow
      ? 'Snow'
      : (next.rain ?? 0) > 0 && next.rain == n
      ? 'Rain'
      : 'Precipitation';
  return (
    headline: '$name · ${intervalLabel(now.time, next.time)}',
    detail: [
      if (n != null) amount(n, snow),
      if (next.probability != null) '${next.probability}% chance',
    ].join(' · '),
    start: index,
    end: index + 1,
  );
}

bool wetSignal(Sky sky) => const {
  Sky.rain,
  Sky.snow,
  Sky.storm,
  Sky.drizzle,
  Sky.freezing,
}.contains(sky);

class WindowStrip extends StatelessWidget {
  const WindowStrip(
    this.data,
    this.index,
    this.imperial,
    this.open, {
    super.key,
  });
  final Forecast data;
  final int index;
  final bool imperial;
  final ValueChanged<int> open;
  @override
  Widget build(BuildContext context) {
    final brief = weatherBrief(data, index, imperial);
    if (brief == null) return const SizedBox.shrink();
    final start = data.asOf;
    final tomorrow = start.add(Duration(hours: brief.start)).day != start.day;
    final headline = tomorrow ? 'Tomorrow · ${brief.headline}' : brief.headline;
    final stamp =
        '${data.demo ? "Fictional demo" : "Open-Meteo estimate"} · ${start.day} ${months[start.month - 1]} IST';
    final range = data.travel.skip(1).take(24).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Tap(
        label: '$headline. ${brief.detail}. $stamp. Open hourly forecast',
        onTap: () => brief.start >= 23
            ? details(context, headline, [brief.detail, stamp])
            : open(
                brief.end == brief.start
                    ? index
                    : (brief.start + 1).clamp(0, 23),
              ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: const Color(0x4689dce8)),
            gradient: const LinearGradient(
              colors: [Color(0xf319384f), Color(0xef15223c)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      headline,
                      style: display.copyWith(fontSize: 20, height: 1.2),
                    ),
                  ),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 14,
                    color: aqua,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                brief.detail,
                style: const TextStyle(fontSize: 14, color: aqua),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 20,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, h) in range.indexed)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1.3),
                          height: index > 0 && i == index
                              ? 20
                              : (h.snow ?? 0) > 0
                              ? 16
                              : (h.precipitation ?? 0) > 0
                              ? 12
                              : (h.probability ?? 0) >= 30
                              ? 7
                              : 3,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            color: index > 0 && i == index
                                ? saffron
                                : (h.snow ?? 0) > 0
                                ? white
                                : (h.precipitation ?? 0) > 0
                                ? aqua
                                : const Color(0x779eb7d3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(
                    stamp,
                    style: const TextStyle(fontSize: 12, color: secondary),
                  ),
                  Text(
                    '24 h from ${hour(data.asOf)}',
                    style: const TextStyle(fontSize: 12, color: secondary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
