import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'weather.dart';

/// Abstract vector layers in normalized coordinates. Local time is a
/// palette cue only. We do not infer astronomical sunrise from a clock.
String moment(Hour h) => switch (h.time.hour) {
  5 || 6 => 'First light palette',
  18 || 19 => 'Blue hour palette',
  _ => h.night ? 'Night' : 'Day',
};

class Valley extends CustomPainter {
  const Valley(this.h, this.time, this.light);
  final Hour h;
  final double time;
  final bool light;

  @override
  void paint(Canvas c, Size s) {
    final day = (math.sin((time - 6) * math.pi / 12) + 1) / 2;
    final twilight = math.pow(1 - (day - .5).abs() * 2, 3).toDouble();
    final wet = [
      Sky.rain,
      Sky.drizzle,
      Sky.storm,
      Sky.freezing,
    ].contains(h.sky);
    final snow = h.sky == Sky.snow;
    final fog = h.sky == Sky.fog;
    final bright = h.sky == Sky.sunny || h.sky == Sky.partly;
    final high = Color.lerp(
      const Color(0xff090e25),
      bright ? const Color(0xff194977) : const Color(0xff253953),
      day,
    )!;
    final middle = Color.lerp(
      const Color(0xff263856),
      wet ? const Color(0xff314758) : const Color(0xff495f85),
      day,
    )!;
    final rect = Offset.zero & s;
    final brush = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          high,
          Color.lerp(middle, const Color(0xff885650), twilight)!,
          light ? const Color(0xff243959) : const Color(0xff101627),
          const Color(0xff101324),
        ],
        stops: const [0, .32, .6, 1],
      ).createShader(rect);
    c.drawRect(rect, brush);
    brush.shader = null;
    c.save();
    c.scale(s.width / 400, s.height / 850);
    if (!bright || h.sky == Sky.partly) {
      for (int i = 0; i < 5; i++) {
        final y = 86.0 + i * 54;
        final layer = Path()
          ..moveTo(-20, y)
          ..cubicTo(75, y - 60, 125, y + 80, 260, y - 12)
          ..quadraticBezierTo(360, y - 64, 420, y - 22)
          ..lineTo(420, y + 36)
          ..cubicTo(260, y - 38, 145, y + 110, -20, y + 15)
          ..close();
        c.drawPath(
          layer,
          brush..color = Color.fromRGBO(213, 232, 246, fog ? .09 : .045),
        );
      }
    }
    if (snow) {
      // Chinar leaves caught along the edge of the snowfall.
      for (final (x, y, r) in [
        (8.0, 142.0, .6),
        (385.0, 380.0, -.3),
        (34.0, 451.0, 1.2),
      ]) {
        c.save();
        c.translate(x, y);
        c.rotate(r);
        final leaf = Path()
          ..moveTo(0, 18)
          ..lineTo(-30, 8)
          ..lineTo(-20, 0)
          ..lineTo(-34, -19)
          ..lineTo(-10, -13)
          ..lineTo(0, -41)
          ..lineTo(10, -13)
          ..lineTo(34, -19)
          ..lineTo(20, 0)
          ..lineTo(30, 8)
          ..close();
        c.drawPath(leaf, brush..color = const Color(0x55fcd3a1));
        c.drawLine(
          const Offset(0, 32),
          const Offset(0, -19),
          brush..strokeWidth = 1.4,
        );
        c.restore();
      }
    } else if (wet || h.temperature <= 2) {
      // Kahwa steam or the warm glow of a kangri, away from the readings.
      final point = Offset(wet ? 7 : 391, 420);
      c.drawCircle(
        point,
        100,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x54ffac64), Color(0x00f8953c)],
          ).createShader(Rect.fromCircle(center: point, radius: 100)),
      );
      for (int i = 0; i < 3; i++) {
        final x = point.dx + i * 8;
        c.drawPath(
          Path()
            ..moveTo(x, 413)
            ..cubicTo(x - 32, 377, x + 34, 354, x, 324),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0x39ffecd5)
            ..strokeWidth = 2,
        );
      }
    } else {
      // Interleaved reflections, widening into the fog over the Jhelum.
      for (int i = 0; i < 24; i++) {
        final x = (fog ? 70 : 320) + 48 * math.sin(i * 1.8);
        c.drawLine(
          Offset(x, 396 + i * 3),
          Offset(x + 15 + (i % 5) * 13, 396 + i * 3),
          brush
            ..color = Color.fromRGBO(255, 218, 183, .13 - i * .005)
            ..strokeWidth = fog ? 2.2 : 1.3,
        );
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Valley old) =>
      old.h != h || old.time != time || old.light != light;
}
