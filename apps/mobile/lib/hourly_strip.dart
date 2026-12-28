import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

/// Each point is tappable. The spaced labels are also large, discrete
/// touch targets for opening the detailed chart without dragging the dial.
class HourlyStrip extends StatelessWidget {
  const HourlyStrip(
    this.data,
    this.temp, {
    super.key,
    required this.open,
    this.preview,
  });
  final Forecast data;
  final String Function(int) temp;
  final ValueChanged<int> open;
  final Hour? preview;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final hours = data.hours;
    final temperatures = hours.map((h) => h.temperature).toList();
    final low = temperatures.reduce(math.min);
    final high = temperatures.reduce(math.max);
    final selected = preview == null ? 0 : math.max(0, hours.indexOf(preview!));
    return LayoutBuilder(
      builder: (context, c) {
        final count = (c.maxWidth / (56 * scale)).floor().clamp(2, 6);
        final markers = List.generate(
          count,
          (i) => (23 * i / (count - 1)).round(),
        );
        final pad = math.min(c.maxWidth / 4, 26 * scale);
        final span = c.maxWidth - 2 * pad;
        double x(int i) => pad + span * i / 23;
        // Give the dial selection its own label. Suppress neighbours that
        // would collide with it, without shifting any hourly data points.
        if (!markers.contains(selected)) {
          markers.removeWhere((i) => (x(i) - x(selected)).abs() < 2 * pad);
          markers.add(selected);
          markers.sort();
        }
        double y(int i) =>
            28 * scale +
            (high == low ? 31 : 62 * (high - temperatures[i]) / (high - low));
        final points = List<Offset>.generate(24, (i) => Offset(x(i), y(i)));
        return SizedBox(
          height: 28 * scale + 90 + math.max(44, 22 * scale),
          child: Stack(
            children: [
              Positioned.fill(
                bottom: math.max(44, 22 * scale),
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (e) => open(
                    ((e.localPosition.dx - pad) * 23 / span).round().clamp(
                      0,
                      23,
                    ),
                  ),
                  child: CustomPaint(
                    painter: _Ribbon(points, selected, markers),
                  ),
                ),
              ),
              for (final i in markers)
                Positioned(
                  left: x(i) - pad,
                  top: y(i) - 28 * scale,
                  width: pad * 2,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Text(
                        temp(temperatures[i]),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: i == selected ? saffron : paper,
                        ),
                      ),
                    ),
                  ),
                ),
              for (final i in markers)
                Positioned(
                  left: x(i) - pad,
                  bottom: 0,
                  width: pad * 2,
                  child: Tap(
                    label:
                        '${hour(hours[i].time)}, ${hours[i].sky.describe(hours[i].night)}, ${temp(temperatures[i])}',
                    onTap: () => open(i),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        i == 0 ? data.firstLabel : hour(hours[i].time),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: i == selected ? saffron : secondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Ribbon extends CustomPainter {
  const _Ribbon(this.points, this.selected, this.markers);
  final List<Offset> points;
  final int selected;
  final List<int> markers;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = forecastCurve(points);
    final fill = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x5bef9567), Color(0x36d4a2dd), Color(0x0051dbf5)],
        ).createShader(bounds),
    );
    for (int j = 1; j <= 8; j++) {
      final contour = forecastCurve([
        for (final p in points)
          Offset(p.dx, p.dy + (size.height - p.dy) * j / 9),
      ]);
      canvas.drawPath(
        contour,
        stroke
          ..color = Color.fromRGBO(255, 221, 196, (9 - j) * .023)
          ..strokeWidth = .8,
      );
    }
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [saffron, Color(0xffefb1cd), aqua],
      stops: [.22, .5, .78],
    ).createShader(bounds);
    canvas.drawPath(
      path,
      stroke
        ..color = white
        ..shader = shader
        ..strokeWidth = 2.5,
    );
    final dots = Paint();
    for (final i in {...markers, selected}) {
      final p = points[i];
      if (i == selected) {
        canvas.drawCircle(p, 10, dots..color = const Color(0x50ffce9e));
      }
      canvas.drawCircle(
        p,
        i == selected ? 5 : 3.7,
        dots..color = i == selected ? saffron : paper,
      );
      canvas.drawCircle(p, i == selected ? 2.8 : 2, dots..color = navy);
    }
  }

  @override
  bool shouldRepaint(_Ribbon old) =>
      old.selected != selected || old.points != points;
}
