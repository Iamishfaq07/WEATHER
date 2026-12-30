import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'weather.dart';
import 'components.dart';

class Trend extends StatelessWidget {
  const Trend(this.data, this.metric, this.inches, {super.key});
  final Forecast data;
  final String metric;
  final bool inches;
  @override
  Widget build(BuildContext context) {
    final card = data.cards
        .where((c) => c['key'] == (metric == 'air' ? 'air' : 'timing'))
        .firstOrNull;
    if (card == null) return const SizedBox.shrink();
    final air = metric == 'air';
    final snow = metric == 'snow';
    final values = air
        ? [
            for (final h in data.air?['hourly'] ?? [])
              (h['pm2_5'] as num).toDouble(),
          ]
        : [
            for (final h in data.travel.skip(1).take(24))
              (snow ? h.snow : h.precipitation)?.toDouble(),
          ];
    if (values.length != 24 || values.contains(null)) {
      return const SizedBox.shrink();
    }
    final points = values.cast<double>();
    final label = air
        ? 'PM₂.₅'
        : snow
        ? 'Snow'
        : 'Precipitation';
    final unit = air
        ? 'µg/m³'
        : inches
        ? 'in'
        : snow
        ? 'cm'
        : 'mm';
    final divisor = air || !inches
        ? 1
        : snow
        ? 2.54
        : 25.4;
    final peak = points.reduce(math.max);
    final at = data.asOf.add(
      Duration(hours: points.indexOf(peak) + (air ? 0 : 1)),
    );
    final title =
        '$label · 24 h · max ${(peak / divisor).toStringAsFixed(inches && !air ? 2 : 1)} $unit${peak == 0 ? "" : " at ${hour(at)} IST"}';
    return Semantics(
      label: '$title. Hourly from ${clock(data.asOf)}. ${card['source']}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: secondary, fontSize: 14)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: CustomPaint(painter: _Plot(points, air || snow)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Plot extends CustomPainter {
  _Plot(this.points, this.line);
  final List<double> points;
  final bool line;
  @override
  void paint(Canvas c, Size s) {
    final max = math.max(.01, points.reduce(math.max));
    final w = s.width / 24;
    final pen = Paint()
      ..color = line ? saffron : aqua
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final offsets = [
      for (final (i, n) in points.indexed)
        Offset((i + .5) * w, s.height - 2 - (s.height - 4) * n / max),
    ];
    if (line) {
      c.drawPath(forecastCurve(offsets), pen);
    } else {
      for (final (i, o) in offsets.indexed) {
        if (points[i] == 0) continue;
        c.drawLine(o, Offset(o.dx, s.height), pen..strokeWidth = w * .6);
      }
    }
  }

  @override
  bool shouldRepaint(_Plot old) => points != old.points || line != old.line;
}
