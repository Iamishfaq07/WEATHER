import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

class Dashboard extends StatelessWidget {
  const Dashboard(this.data, this.temp, {super.key});
  final Forecast data;
  final String Function(int) temp;
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final railWidth = MediaQuery.sizeOf(context).width.clamp(0, 620) - 46;
    final hourWidth =
        railWidth / (railWidth / (56 * scale)).floor().clamp(1, 9);
    final wide = MediaQuery.sizeOf(context).width / scale >= 340;
    return Column(
      children: [
        Panel(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Tap(
                  onTap: () => details(context, 'Forecast changes', [
                    'Sample forecasts for ${date(data.asOf)}\n${clock(data.baseline)} → ${clock(data.asOf)}',
                    for (final c in data.changes)
                      '${hour(ist(c['time']))} · ${Sky.values.byName(c['before']).label} → ${Sky.values.byName(c['after']).label}',
                  ]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Icon(
                          data.hours.any((h) => h.sky == Sky.rain)
                              ? CupertinoIcons.cloud_rain_fill
                              : CupertinoIcons.cloud_fill,
                          color: aqua,
                          size: 25,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            data.summary,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.28,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          CupertinoIcons.chevron_right,
                          size: 16,
                          color: secondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 9),
                child: hairline,
              ),
              SizedBox(
                height: scale > 1.1 ? 60 + 76 * scale : 52 + 55 * scale,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  itemCount: data.hours.length,
                  itemBuilder: (context, i) {
                    final h = data.hours[i];
                    return SizedBox(
                      width: hourWidth,
                      child: Tap(
                        label:
                            '${i == 0 ? 'Now' : hour(h.time)}, ${h.sky.describe(h.night)}, ${temp(h.temperature)}',
                        onTap: () => details(context, clock(h.time), [
                          '${weekdays[h.time.weekday - 1]}, ${date(h.time)}',
                          '${h.sky.describe(h.night)} · ${temp(h.temperature)}',
                          'Hourly demo forecast for ${data.city}',
                        ]),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Text(
                              i == 0 ? 'Now' : hour(h.time),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SymbolView(h.sky, night: h.night, size: 30),
                            Text(
                              temp(h.temperature),
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 6),
          child: Column(
            children: [
              const SectionTitle(CupertinoIcons.calendar, '7-day forecast'),
              for (final (i, d) in data.days.indexed) ...[
                hairline,
                Tap(
                  label:
                      '${weekdays[d.date.weekday - 1]}, ${d.sky.label}, low ${temp(d.low)}, high ${temp(d.high)}, ${d.rain}% chance of precipitation',
                  onTap: () => details(context, weekdays[d.date.weekday - 1], [
                    date(d.date),
                    d.sky.label,
                    'High ${temp(d.high)} · Low ${temp(d.low)}',
                    '${d.rain}% chance of precipitation',
                  ]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: scale > 1.25
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                weekdays[d.date.weekday - 1],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Wrap(
                                spacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SymbolView(d.sky, size: 27),
                                  Text('${d.rain}%'),
                                  Text('${temp(d.low)} – ${temp(d.high)}'),
                                ],
                              ),
                              RangeBar(
                                d,
                                data.days,
                                current: i == 0
                                    ? data.hours.first.temperature
                                    : null,
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  i == 0
                                      ? 'Today'
                                      : weekdays[d.date.weekday - 1].substring(
                                          0,
                                          3,
                                        ),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Column(
                                children: [
                                  SymbolView(d.sky, size: 25),
                                  if (d.rain >= 30)
                                    Text(
                                      '${d.rain}%',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: aqua,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Text(
                                temp(d.low),
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: secondary,
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: RangeBar(
                                    d,
                                    data.days,
                                    current: i == 0
                                        ? data.hours.first.temperature
                                        : null,
                                  ),
                                ),
                              ),
                              Text(
                                temp(d.high),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
        LayoutBuilder(
          builder: (ctx, c) => Wrap(
            spacing: 12,
            children: [
              for (final (name, value, icon) in [
                ('Feels like', temp(data.feels), CupertinoIcons.thermometer),
                (
                  'Wind',
                  '${data.wind} km/h ${data.direction}',
                  CupertinoIcons.wind,
                ),
                ('Humidity', '${data.humidity}%', CupertinoIcons.drop_fill),
                (
                  'UV index',
                  '${data.uv} · ${data.uv < 6 ? 'Moderate' : 'High'}',
                  CupertinoIcons.sun_max,
                ),
                ('Visibility', '${data.visibility} km', CupertinoIcons.eye),
                ('Station', 'Unavailable', CupertinoIcons.location),
              ])
                SizedBox(
                  width: wide ? (c.maxWidth - 12) / 2 : c.maxWidth,
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionTitle(icon, name),
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
