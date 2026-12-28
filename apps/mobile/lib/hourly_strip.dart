import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

/// The curve and the tap targets share a single scroll offset and column width.
class HourlyStrip extends StatelessWidget {
  const HourlyStrip(this.data, this.temp, {super.key, required this.open});
  final Forecast data;
  final String Function(int) temp;
  final ValueChanged<int> open;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / (54 * scale)).floor().clamp(1, 9);
        final w = c.maxWidth / count;
        return SizedBox(
          height: 98 + 47 * scale,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              SizedBox(
                width: w * data.hours.length,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      children: [
                        for (final (i, h) in data.hours.indexed)
                          SizedBox(
                            width: w,
                            child: Tap(
                              label:
                                  '${i == 0 ? data.firstLabel : hour(h.time)}, ${h.sky.describe(h.night)}, ${temp(h.temperature)}',
                              onTap: () => open(i),
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                width: double.infinity,
                                decoration: i == 0 && !data.expired
                                    ? BoxDecoration(
                                        borderRadius: BorderRadius.circular(19),
                                        border: Border.all(
                                          color: const Color(0x30ffffff),
                                          width: .7,
                                        ),
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x30ffffff),
                                            Color(0x09c7edff),
                                          ],
                                        ),
                                      )
                                    : null,
                                alignment: Alignment.topCenter,
                                padding: const EdgeInsets.only(top: 9),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      i == 0 ? data.firstLabel : hour(h.time),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 14,
                                        letterSpacing: -.3,
                                        fontWeight: i == 0
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: i == 0 ? white : secondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SymbolView(h.sky, night: h.night, size: 28),
                                    const SizedBox(height: 7),
                                    Text(
                                      temp(h.temperature),
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 47,
                      child: IgnorePointer(
                        child: CustomPaint(painter: _Trend(data.hours)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Trend extends CustomPainter {
  const _Trend(this.hours);
  final List<Hour> hours;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / hours.length;
    final values = hours.map((h) => h.temperature);
    final min = values.reduce(math.min), max = values.reduce(math.max);
    final span = math.max(1, max - min);
    Offset point(int i) => Offset(
      (i + .5) * w,
      max == min ? 18 : 6 + (max - hours[i].temperature) * 31 / span,
    );
    final first = point(0), last = point(hours.length - 1);
    final path = forecastCurve(List.generate(hours.length, point));
    final fill = Path.from(path)
      ..lineTo(last.dx, size.height)
      ..lineTo(first.dx, size.height)
      ..close();
    final bounds = Offset.zero & size;
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x37ffdb87), Color(0x18a3e7f8), Color(0x0084dbff)],
        ).createShader(bounds),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [.16, .54, .85],
        colors: [Color(0xffffd07a), Color(0xff89f5e7), Color(0xff77afff)],
      ).createShader(bounds);
    canvas.drawPath(path, stroke);
    final dots = Paint();
    for (var i = 0; i < hours.length; i++) {
      final p = point(i);
      if (i == 0) {
        canvas.drawCircle(p, 8, dots..color = const Color(0x40affaff));
      }
      canvas.drawCircle(
        p,
        i == 0 ? 4.5 : 3.1,
        dots..color = const Color(0xff1c4063),
      );
      canvas.drawCircle(p, i == 0 ? 3.3 : 2.1, dots..color = white);
    }
  }

  @override
  bool shouldRepaint(_Trend old) => hours != old.hours;
}
