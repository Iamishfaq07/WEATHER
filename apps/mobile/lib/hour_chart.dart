import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

Future<void> showHours(
  BuildContext context,
  Forecast data,
  String Function(int) temp,
  int index,
  ValueChanged<Hour?> onPreview,
) async {
  onPreview(data.hours[index]);
  try {
    await showCupertinoModalPopup<void>(
      barrierColor: const Color(0x24000000),
      context: context,
      builder: (ctx) => HourChart(data, temp, index, onPreview: onPreview),
    );
  } finally {
    onPreview(null);
  }
}

class HourChart extends StatefulWidget {
  const HourChart(
    this.data,
    this.temp,
    this.initial, {
    super.key,
    this.onPreview,
  });
  final ValueChanged<Hour>? onPreview;
  final Forecast data;
  final String Function(int) temp;
  final int initial;

  @override
  State<HourChart> createState() => _HourChartState();
}

class _HourChartState extends State<HourChart> {
  late int index = widget.initial;
  bool rain = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final hours = data.hours;
    final h = hours[index];
    final available = hours.every((row) => row.probability != null);
    final imperial = widget.temp(0) == '32°';
    final wet = h.precipitation;
    final snow = h.snow;
    final signalOnly =
        wet == 0 &&
        snow == 0 &&
        const {
          Sky.rain,
          Sky.drizzle,
          Sky.snow,
          Sky.freezing,
          Sky.storm,
        }.contains(h.sky);
    final tall = MediaQuery.textScalerOf(context).scale(16) > 22;
    final values = hours
        .map((h) => rain ? h.probability! : h.temperature)
        .toList();
    final low = rain ? 0 : values.reduce(math.min);
    final high = rain ? 100 : values.reduce(math.max);
    String format(int n) => rain ? '$n%' : widget.temp(n);
    final label =
        '${hour(h.time)} · ${weekdays[h.time.weekday - 1]}, ${date(h.time)}';
    void select(int next) {
      if (index == next) return;
      setState(() => index = next);
      widget.onPreview?.call(hours[next]);
    }

    void step(int delta) => select((index + delta).clamp(0, 23));
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .88,
        maxWidth: 600,
      ),
      decoration: sheetSurface,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${data.city} · 24 hours',
                      style: const TextStyle(
                        fontFamily: 'Fraunces',
                        color: paper,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Tap(
                    onTap: () => Navigator.pop(context),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        color: aqua,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (available)
                SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<bool>(
                    groupValue: rain,
                    thumbColor: const Color(0xff3977a4),
                    children: const {
                      false: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('Temperature', textAlign: TextAlign.center),
                      ),
                      true: Text('Precipitation', textAlign: TextAlign.center),
                    },
                    onValueChanged: (v) {
                      if (v != null) setState(() => rain = v);
                    },
                  ),
                ),
              const SizedBox(height: 18),
              Text(
                label,
                style: const TextStyle(fontSize: 14, color: secondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    format(values[index]),
                    style: const TextStyle(
                      fontSize: 46,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -1.5,
                    ),
                  ),
                  SymbolView(h.sky, night: h.night, size: 36),
                  Text(
                    h.sky.describe(h.night),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              if (available)
                Text(
                  rain
                      ? 'Hourly chance of precipitation'
                      : '${h.probability}% chance of precipitation',
                  style: const TextStyle(color: secondary, fontSize: 15),
                ),
              if (wet != null && snow != null)
                Text(
                  signalOnly
                      ? "Possible · no measurable amount through ${clock(h.time)}"
                      : "Hour ending ${clock(h.time)} · ${imperial ? '${(wet / 25.4).toStringAsFixed(2)} in' : '$wet mm'} total · ${imperial ? '${(snow / 2.54).toStringAsFixed(2)} in' : '$snow cm'} snow",
                  style: const TextStyle(color: secondary, fontSize: 14),
                ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        LayoutBuilder(
                          builder: (ctx, c) {
                            void move(Offset position) {
                              final next = (23 * position.dx / c.maxWidth)
                                  .round()
                                  .clamp(0, 23);
                              select(next);
                            }

                            String description(int i) =>
                                '${hour(hours[i].time)}, ${date(hours[i].time)}, ${format(values[i])}';
                            return Semantics(
                              key: const ValueKey('hour-chart'),
                              label: 'Selected hour',
                              increasedValue: description(
                                math.min(23, index + 1),
                              ),
                              decreasedValue: description(
                                math.max(0, index - 1),
                              ),
                              value: '$label, ${description(index)} IST',
                              onIncrease: () => step(1),
                              onDecrease: () => step(-1),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (d) => move(d.localPosition),
                                onHorizontalDragUpdate: (d) =>
                                    move(d.localPosition),
                                child: CustomPaint(
                                  size: Size(c.maxWidth, 155),
                                  painter: _Chart(
                                    values,
                                    index,
                                    low,
                                    high,
                                    rain,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final i in tall ? [0, 23] : [0, 6, 12, 18, 23])
                              Text(
                                hour(hours[i].time),
                                style: const TextStyle(
                                  color: secondary,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 155,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          format(high),
                          style: const TextStyle(
                            color: secondary,
                            fontSize: 13,
                          ),
                        ),
                        if (high != low)
                          Text(
                            format(low),
                            style: const TextStyle(
                              color: secondary,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Tap(
                    label: 'Previous hour',
                    onTap: () => step(-1),
                    child: const Icon(CupertinoIcons.chevron_left),
                  ),
                  const Expanded(
                    child: Text(
                      'Drag to explore · IST',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: secondary, fontSize: 14),
                    ),
                  ),
                  Tap(
                    label: 'Next hour',
                    onTap: () => step(1),
                    child: const Icon(CupertinoIcons.chevron_right),
                  ),
                ],
              ),
              hairline,
              const SizedBox(height: 12),
              Text(
                data.demo
                    ? 'Fictional · Hourly demo forecast for ${data.city}'
                    : '${data.expired ? 'Expired · ' : ''}Open-Meteo · CC BY 4.0 · Rounded hourly model estimates',
                style: const TextStyle(color: secondary, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chart extends CustomPainter {
  const _Chart(this.values, this.index, this.low, this.high, this.rain);
  final List<int> values;
  final int index, low, high;
  final bool rain;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(0, 10, size.width, size.height - 10);
    final line = Paint()
      ..color = const Color(0x38ffffff)
      ..strokeWidth = .7;
    for (int i = 0; i <= 4; i++) {
      final y = area.top + i * area.height / 4;
      canvas.drawLine(Offset(0, y), Offset(area.width, y), line);
    }
    final color = rain ? aqua : yellow;
    final step = area.width / (values.length - 1);
    Offset point(int i) => Offset(
      i * step,
      high == low
          ? area.center.dy
          : area.bottom - area.height * (values[i] - low) / (high - low),
    );
    final path = forecastCurve(List.generate(values.length, point));
    final fill = Path.from(path)
      ..lineTo(area.width, area.bottom)
      ..lineTo(0, area.bottom)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(112), color.withAlpha(3)],
        ).createShader(area),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: rain
              ? const [Color(0xff6098ff), aqua]
              : const [aqua, Color(0xffefb1cd), saffron],
        ).createShader(area),
    );
    final p = point(index);
    canvas.drawLine(
      Offset(p.dx, 0),
      Offset(p.dx, area.bottom),
      line..color = white,
    );
    canvas.drawCircle(p, 12, Paint()..color = white.withAlpha(48));
    canvas.drawCircle(p, 6, Paint()..color = white);
    canvas.drawCircle(p, 3.5, Paint()..color = navy);
  }

  @override
  bool shouldRepaint(_Chart old) => old.index != index || old.values != values;
}
