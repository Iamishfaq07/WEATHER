import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'weather.dart';
import 'valley.dart';

/// Decorative only. Missing and expired estimates get a neutral background.
class WeatherSky extends StatelessWidget {
  const WeatherSky(this.hour, {super.key, this.scrub});
  final ValueNotifier<double?>? scrub;
  final Hour? hour;

  @override
  Widget build(BuildContext context) {
    final h = hour;
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 430),
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: h == null
              ? const ColoredBox(color: Color(0xff163d60))
              : _Atmosphere(
                  h.sky,
                  h.night,
                  !reduceMotion,
                  reading: h,
                  scrub: scrub,
                  key: ValueKey((h.sky, h.night)),
                ),
        ),
      ),
    );
  }
}

/// A point forecast can supply new snow without a complete sky or wind vector.
class SnowOverlay extends StatelessWidget {
  const SnowOverlay({super.key});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: _Precipitation(
      Sky.snow,
      !MediaQuery.disableAnimationsOf(context) &&
          !MediaQuery.accessibleNavigationOf(context),
      null,
      null,
    ),
  );
}

/// A static, full-height rendering with space for the system clock.
class WallpaperSky extends StatelessWidget {
  const WallpaperSky(this.sky, this.night, {super.key});
  final Sky sky;
  final bool night;

  @override
  Widget build(BuildContext context) =>
      _Atmosphere(sky, night, false, wallpaper: true);
}

class _Atmosphere extends StatelessWidget {
  const _Atmosphere(
    this.sky,
    this.night,
    this.motion, {
    super.key,
    this.wallpaper = false,
    this.reading,
    this.scrub,
  });
  final bool wallpaper;
  final Hour? reading;
  final ValueNotifier<double?>? scrub;
  final Sky sky;
  final bool night, motion;

  @override
  Widget build(BuildContext context) {
    final open = sky == Sky.sunny || sky == Sky.partly;
    final clear = sky == Sky.sunny;
    final sunbreak = !wallpaper && !night && sky == Sky.partly;
    final (top, bottom) = switch (sky) {
      Sky.sunny || Sky.partly => (0xff0658b2, 0xff80d1ff),
      Sky.storm => (0xff141933, 0xff665985),
      Sky.snow => (0xff486389, 0xffb6d0e4),
      Sky.fog => (0xff566d84, 0xffb9c8cd),
      Sky.cloudy => (0xff385679, 0xff97b2c8),
      Sky.drizzle => (0xff355574, 0xff91b2c4),
      Sky.rain || Sky.freezing => (0xff102d4a, 0xff6291ad),
    };
    // With larger type the issue time and temperature can span the sun.
    final shadeHeader =
        !wallpaper &&
        (MediaQuery.highContrastOf(context) ||
            MediaQuery.textScalerOf(context).scale(16) > 19);
    final particles = switch (sky) {
      Sky.sunny || Sky.partly || Sky.cloudy => false,
      _ => true,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: night
                        ? const [
                            Color(0xff020a22),
                            Color(0xff284d89),
                            Color(0xff101932),
                          ]
                        : [Color(top), Color(bottom), const Color(0xff325a82)],
                    stops: const [0, .61, 1],
                  ),
                ),
              ),
              if (!clear && reading == null)
                Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: wallpaper ? 1 : .64,
                    widthFactor: 1,
                    child: Image.asset(
                      sunbreak
                          ? 'assets/sunbreak.webp'
                          : open
                          ? 'assets/clouds.webp'
                          : 'assets/overcast.webp',
                      fit: BoxFit.cover,
                      alignment: sunbreak
                          ? const Alignment(.6, -.6)
                          : Alignment.bottomRight,
                      opacity: AlwaysStoppedAnimation(
                        sunbreak
                            ? 1
                            : night
                            ? .29
                            : switch (sky) {
                                Sky.snow => .36,
                                Sky.fog => .18,
                                Sky.cloudy => .52,
                                Sky.drizzle => .6,
                                _ => .92,
                              },
                      ),
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: wallpaper
                        ? const [
                            Color(0x65011b3a),
                            Color(0x52011d44),
                            Color(0x04162952),
                            Color(0x00244f87),
                            Color(0x98021c39),
                          ]
                        : [
                            const Color(0x4e13192d),
                            const Color(0x38112040),
                            const Color(0x60142548),
                            night
                                ? const Color(0xff151b34)
                                : const Color(0xff202943),
                            const Color(0xff101324),
                          ],
                    stops: wallpaper
                        ? const [0, .19, .36, .71, 1]
                        : const [0, .27, .36, .639, 1],
                  ),
                ),
              ),
              if (!wallpaper)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0x2e10162d),
                        Color(0x19121832),
                        Color(0x06121832),
                      ],
                      stops: [0, .45, .74],
                    ),
                  ),
                ),
              if (reading != null)
                ListenableBuilder(
                  listenable: scrub ?? const AlwaysStoppedAnimation<double>(0),
                  builder: (ctx, _) => CustomPaint(
                    painter: Valley(
                      reading!,
                      scrub?.value ?? reading!.time.hour.toDouble(),
                      MediaQuery.platformBrightnessOf(ctx) == Brightness.light,
                    ),
                  ),
                ),
              if (open && !sunbreak)
                CustomPaint(painter: _Celestial(night, clear, wallpaper)),
              if (shadeHeader)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x32062344),
                        Color(0xa6062344),
                        Color(0x00062344),
                      ],
                      stops: [0, .25, .65],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (particles)
          Align(
            alignment: Alignment.topCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: wallpaper ? 1 : .64,
              child: _Precipitation(
                sky,
                motion,
                reading?.wind,
                reading?.bearing,
              ),
            ),
          ),
      ],
    );
  }
}

class _Celestial extends CustomPainter {
  const _Celestial(this.night, this.clear, this.wallpaper);
  final bool wallpaper;
  final bool night, clear;
  @override
  void paint(Canvas canvas, Size size) {
    final center = wallpaper
        ? Offset(size.width * .71, size.height * .36)
        : Offset(size.width * .888, size.height * .187);
    final radius = wallpaper
        ? math.min(size.width * .062, size.height * .036)
        : math.min(size.width * .065, size.height * .038);
    final paint = Paint();
    if (night) {
      final random = math.Random(71);
      for (int i = 0; i < (clear ? 190 : 62); i++) {
        final p = Offset(
          size.width * random.nextDouble(),
          size.height * random.nextDouble() * (wallpaper ? .98 : .58),
        );
        if ((p - center).distance < radius * 1.5) continue;
        final z = random.nextDouble();
        paint.color = Color.fromRGBO(226, 238, 255, .24 + .74 * z);
        canvas.drawCircle(p, .28 + z * z * .93, paint);
        if (z > .97) {
          paint.strokeWidth = .65;
          canvas.drawLine(p.translate(-2.6, 0), p.translate(2.6, 0), paint);
          canvas.drawLine(p.translate(0, -3.6), p.translate(0, 3.6), paint);
        }
      }
    }
    final glow = radius * (night ? 3.2 : 5.6);
    paint.shader = RadialGradient(
      colors: night
          ? const [Color(0x664caeff), Color(0x001f64e3)]
          : const [
              Color(0xfffff9ce),
              Color(0xb0fff4c9),
              Color(0x3ee7faff),
              Color(0x00d4f2ff),
            ],
      stops: night ? null : const [0, .13, .44, 1],
    ).createShader(Rect.fromCircle(center: center, radius: glow));
    canvas.drawCircle(center, glow, paint);
    paint.shader = null;
    paint.color = const Color(0xfffffeeb);
    if (night) {
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
        Path()..addOval(
          Rect.fromCircle(
            center: center.translate(radius * .42, -radius * .30),
            radius: radius * .91,
          ),
        ),
      );
      canvas.drawPath(moon, paint);
    } else {
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_Celestial old) =>
      old.night != night || old.clear != clear || old.wallpaper != wallpaper;
}

class _Precipitation extends StatefulWidget {
  const _Precipitation(this.sky, this.motion, this.wind, this.bearing);
  final num? wind, bearing;
  final Sky sky;
  final bool motion;
  @override
  State<_Precipitation> createState() => _PrecipitationState();
}

class _PrecipitationState extends State<_Precipitation>
    with SingleTickerProviderStateMixin {
  // Only the precipitation repaints. The sky and forecast UI stay static.
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  void sync() {
    if (widget.motion && TickerMode.valuesOf(context).enabled) {
      controller.repeat();
    } else {
      controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_Precipitation old) {
    super.didUpdateWidget(old);
    if (widget.motion != old.motion) sync();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: CustomPaint(
        painter: _Particles(
          widget.sky,
          controller,
          widget.wind,
          widget.bearing,
        ),
        willChange: widget.motion,
      ),
    ),
  );
}

class _Particles extends CustomPainter {
  final num? wind, bearing;
  _Particles(this.sky, this.clock, this.wind, this.bearing)
    : super(repaint: clock);
  final Sky sky;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final width = size.width, height = size.height;
    final paint = Paint()..strokeCap = StrokeCap.round;
    if (sky == Sky.fog) {
      for (int i = 0; i < 6; i++) {
        final rect = Rect.fromCenter(
          center: Offset(
            width * (.5 + .6 * math.sin(t * 2 * math.pi + i * 4)),
            height * (.27 + i * .1),
          ),
          width: width * 2,
          height: height * .29,
        );
        canvas.save();
        canvas.translate(rect.center.dx, rect.center.dy);
        canvas.scale(1, .24);
        paint.shader = const RadialGradient(
          colors: [Color(0x48e5f6ff), Color(0x00e5f6ff)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: width));
        canvas.drawCircle(Offset.zero, width, paint);
        canvas.restore();
      }
      return;
    }
    final random = math.Random(41);
    final mist = sky == Sky.drizzle;
    final count = switch (sky) {
      Sky.storm => 160,
      Sky.drizzle => 124,
      Sky.snow => 120,
      _ => 148,
    };
    // Depth changes apparent velocity, size and opacity. Integer passes per
    // cycle let drops wrap beyond the viewport without a jump at the seam.
    for (int i = 0; i < count; i++) {
      final z = random.nextDouble();
      final flake = sky == Sky.snow || (sky == Sky.freezing && i % 5 == 0);
      final passes = flake
          ? 1 + (3 * z).floor()
          : (mist ? 8 : 15) + (z * 15).floor();
      final phase = random.nextDouble();
      final y = ((phase + t * passes) % 1) * (height + 72) - 36;
      // Positive slope drifts left. A meteorological east wind blows west.
      final slope = wind != null && bearing != null
          ? math.sin(bearing! * math.pi / 180) * math.min(.5, wind! / 65)
          : flake
          ? .10
          : sky == Sky.storm
          ? .32
          : .165;
      final drift = flake
          ? 10 * math.sin(2 * math.pi * (t * 2 + phase * 6))
          : 0;
      final x = (width * random.nextDouble() - y * slope + drift) % width;
      final fade = ((height - y) / (height * .18)).clamp(0.0, 1.0);
      final readable = (x < width * .56 && y < height * .65) ? .44 : 1.0;
      if (flake) {
        paint.color = Color.fromRGBO(
          243,
          249,
          255,
          fade * readable * (.35 + .64 * z),
        );
        final r = .55 + z * z * 2.4;
        canvas.drawCircle(Offset(x, y), r, paint);
        if (z > .88) {
          paint.color = Color.fromRGBO(238, 247, 255, .17 * fade * readable);
          canvas.drawCircle(Offset(x, y), r * 1.55, paint);
        }
      } else {
        final length = (mist ? 4 : 10) * (1 + z * 2.1);
        paint.color = Color.fromRGBO(
          223,
          243,
          255,
          (.15 + .42 * z) * fade * readable,
        );
        paint.strokeWidth = .42 + z * z * 1.03;
        canvas.drawLine(
          Offset(x, y),
          Offset(x - slope * length, y + length),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Particles old) =>
      sky != old.sky ||
      clock != old.clock ||
      bearing != old.bearing ||
      wind != old.wind;
}
