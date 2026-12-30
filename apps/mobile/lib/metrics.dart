import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

class Conditions extends StatelessWidget {
  const Conditions(this.data, this.temp, {super.key});
  final Forecast data;
  final String Function(int) temp;
  @override
  Widget build(BuildContext context) {
    final us = temp(0) == "32°";
    final current = data.travel.firstOrNull ?? data.hours.first;
    final diff = data.feels - data.hours.first.temperature;
    final level = switch (data.uv) {
      <= 2 => 'Low',
      <= 5 => 'Moderate',
      <= 7 => 'High',
      <= 10 => 'Very high',
      _ => 'Extreme',
    };
    return LayoutBuilder(
      builder: (context, c) {
        final wide =
            c.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 310;
        Widget tile(IconData icon, String title, String value, Widget detail) =>
            SizedBox(
              width: wide ? (c.maxWidth - 12) / 2 : c.maxWidth,
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(icon, title),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DefaultTextStyle.merge(
                      style: const TextStyle(fontSize: 13, color: secondary),
                      child: detail,
                    ),
                  ],
                ),
              ),
            );
        return Wrap(
          spacing: 12,
          children: [
            tile(
              CupertinoIcons.thermometer,
              'Feels like',
              temp(data.feels),
              Text(
                diff == 0
                    ? 'Matches the air temperature.'
                    : diff > 0
                    ? 'Feels warmer than the air.'
                    : 'Feels cooler than the air.',
              ),
            ),
            tile(
              CupertinoIcons.wind,
              'Wind',
              us
                  ? '${(data.wind / 1.609344).toStringAsFixed(1)} mph'
                  : '${data.wind} km/h',
              Row(
                children: [
                  Transform.rotate(
                    angle:
                        math.pi +
                        const [
                              'N',
                              'NE',
                              'E',
                              'SE',
                              'S',
                              'SW',
                              'W',
                              'NW',
                            ].indexOf(data.direction) *
                            math.pi /
                            4,
                    child: const Icon(
                      CupertinoIcons.location_north_fill,
                      color: aqua,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('From ${data.direction} · downwind arrow'),
                  ),
                ],
              ),
            ),
            tile(
              CupertinoIcons.drop_fill,
              'Humidity',
              '${data.humidity}%',
              _Meter(data.humidity / 100, '0%', '100%', const [
                Color(0xffadeccf),
                aqua,
                Color(0xff3683ff),
              ]),
            ),
            tile(
              CupertinoIcons.sun_max,
              'UV index',
              '${data.uv}',
              _Meter(data.uv / 11, level, '11+', const [
                Color(0xff6fed89),
                yellow,
                Color(0xffff873e),
                Color(0xffff525d),
                Color(0xffc091ff),
              ]),
            ),
            tile(
              CupertinoIcons.eye,
              'Visibility',
              us
                  ? '${(data.visibility / 1.609344).toStringAsFixed(2)} mi'
                  : '${data.visibility} km',
              Text(data.demo ? 'Fictional demo' : 'Open-Meteo estimate'),
            ),
            if (current.clouds != null)
              tile(
                CupertinoIcons.cloud,
                'Cloud cover',
                '${current.clouds}%',
                _Meter(current.clouds! / 100, 'Clear', 'Overcast', const [
                  aqua,
                  secondary,
                ]),
              ),
            if (current.rain != null && current.snow != null)
              tile(
                CupertinoIcons.cloud_rain,
                'Rain',
                us
                    ? '${(current.rain! / 25.4).toStringAsFixed(2)} in'
                    : '${current.rain} mm',
                Text(
                  us
                      ? 'Snow · ${(current.snow! / 2.54).toStringAsFixed(2)} in'
                      : 'Snow · ${current.snow} cm',
                ),
              ),
            tile(
              CupertinoIcons.clock,
              'Local time',
              hour(data.asOf),
              Text('${date(data.asOf)} · IST'),
            ),
          ],
        );
      },
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.position, this.low, this.high, this.colors);
  final double position;
  final String low, high;
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => Semantics(
    label: "$low · $high",
    excludeSemantics: true,
    child: Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 6,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Align(
              alignment: Alignment(2 * position.clamp(0.0, 1.0) - 1, 0),
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: white,
                  border: Border.all(color: navy, width: 2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text(low)),
            const SizedBox(width: 4),
            Flexible(child: Text(high, textAlign: TextAlign.end)),
          ],
        ),
      ],
    ),
  );
}
