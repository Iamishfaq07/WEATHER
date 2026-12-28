import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'daily_sheet.dart';
import 'weather.dart';

/// All seven spans use the week's extremes, including when displayed in °F.
class WeekPlot extends StatelessWidget {
  const WeekPlot(this.data, this.temp, {super.key});
  final Forecast data;
  final String Function(int) temp;
  @override
  Widget build(BuildContext context) {
    final low = data.days.map((d) => d.low).reduce(math.min);
    final high = data.days.map((d) => d.high).reduce(math.max);
    double position(int value) =>
        high == low ? 45 : 90 * (high - value) / (high - low);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 16),
            child: Text(
              'The week ahead',
              style: display.copyWith(fontSize: 25),
            ),
          ),
          LayoutBuilder(
            builder: (context, c) {
              final width = math.max(c.maxWidth / 7, 45 * scale);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, day) in data.days.indexed)
                      SizedBox(
                        width: width,
                        child: Tap(
                          label:
                              '${weekdays[day.date.weekday - 1]}, ${day.sky.label}, low ${temp(day.low)}, high ${temp(day.high)}, ${day.rain}% chance of precipitation',
                          onTap: () => showCupertinoModalPopup<void>(
                            context: context,
                            builder: (_) => DailySheet(data, temp, i),
                          ),
                          child: Column(
                            children: [
                              Text(
                                i == 0
                                    ? data.dayLabel
                                    : weekdays[day.date.weekday - 1].substring(
                                        0,
                                        3,
                                      ),
                                style: TextStyle(
                                  color: i == 0 ? saffron : secondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SymbolView(day.sky, size: 24),
                              const SizedBox(height: 6),
                              Text(
                                '${day.rain}%',
                                style: const TextStyle(
                                  color: aqua,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 106 + 50 * scale,
                                child: Stack(
                                  alignment: Alignment.topCenter,
                                  children: [
                                    Positioned(
                                      top: position(day.high),
                                      child: Column(
                                        children: [
                                          Text(
                                            temp(day.high),
                                            style: const TextStyle(
                                              color: paper,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Container(
                                            width: 7,
                                            height:
                                                position(day.low) -
                                                position(day.high) +
                                                6,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              gradient: const LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  saffron,
                                                  Color(0xffc4b6ee),
                                                  aqua,
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            temp(day.low),
                                            style: const TextStyle(
                                              color: secondary,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
