import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';

import 'components.dart';
import 'weather.dart';
import 'valley.dart';
import 'language.dart';

// The first and last hours sit on either side of the opening at the bottom.
const _start = 138 * math.pi / 180;
const _step = 264 * math.pi / (180 * 23);
const _anchors = [0, 4, 8, 12, 16, 20, 23];

Offset _at(num index, double radius) =>
    Offset.fromDirection(_start + index * _step, radius);

double? _hourAt(Offset delta, double width) {
  if (delta.distance < width * .268 || delta.distance > width * .51) {
    return null;
  }
  final angle =
      (delta.direction - _start + math.pi / 2) % (2 * math.pi) - math.pi / 2;
  final index = angle / _step;
  return index < -1 || index > 24 ? null : index.clamp(0.0, 23.0);
}

class SkyDial extends StatelessWidget {
  const SkyDial(
    this.data,
    this.temp,
    this.preview, {
    super.key,
    required this.choose,
    required this.scrub,
    required this.open,
  });
  final Forecast data;
  final ValueNotifier<double?> scrub;
  final String Function(int) temp;
  final Hour? preview;
  final ValueChanged<Hour?> choose;
  final ValueChanged<int> open;

  @override
  Widget build(BuildContext context) {
    final hours = data.hours;
    final index = preview == null ? 0 : math.max(0, hours.indexOf(preview!));
    final h = hours[index];
    final condition = h.sky.describe(h.night);
    final day = data.days.first;
    final selected = index != 0;
    final scale = MediaQuery.textScalerOf(context);
    final large = scale.scale(16) > 21;
    final summary = selected
        ? '${weekdays[h.time.weekday - 1].substring(0, 3)} · ${clock(h.time)}'
        : 'Feels like ${temp(data.feels)}';
    String describe(Hour hour) =>
        '${weekdays[hour.time.weekday - 1]}, ${clock(hour.time)}, ${hour.sky.describe(hour.night)}, ${temp(hour.temperature)}';
    void select(int value) {
      if (value == index) return;
      HapticFeedback.selectionClick();
      choose(value == 0 ? null : hours[value]);
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 409),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final center = Offset(w / 2, w / 2);
            void scrub(Offset point) {
              final i = _hourAt(point - center, w);
              if (i != null) {
                if (!MediaQuery.disableAnimationsOf(context)) {
                  this.scrub.value = (hours.first.time.hour + i) % 24;
                }
                select(i.round());
              }
            }

            return Column(
              children: [
                SizedBox(
                  width: w,
                  height: w * .88,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          label: '24-hour weather dial',
                          value: describe(h),
                          increasedValue: index < 23
                              ? describe(hours[index + 1])
                              : null,
                          decreasedValue: index > 0
                              ? describe(hours[index - 1])
                              : null,
                          hint: 'Swipe up or down to change the hour',
                          onIncrease: index < 23
                              ? () => select(index + 1)
                              : null,
                          onDecrease: index > 0
                              ? () => select(index - 1)
                              : null,
                          // The left and right arcs are almost vertical. Claim
                          // touches on the ring before the surrounding list can
                          // interpret a slow turn as a vertical page scroll.
                          child: RawGestureDetector(
                            excludeFromSemantics: true,
                            gestures: {
                              EagerGestureRecognizer:
                                  GestureRecognizerFactoryWithHandlers<
                                    EagerGestureRecognizer
                                  >(EagerGestureRecognizer.new, (_) {}),
                            },
                            child: Listener(
                              onPointerDown: (e) => scrub(e.localPosition),
                              onPointerUp: (_) => this.scrub.value = null,
                              onPointerCancel: (_) => this.scrub.value = null,
                              onPointerMove: (e) => scrub(e.localPosition),
                              child: CustomPaint(
                                key: const ValueKey('sky-dial'),
                                painter: _DialPainter(hours, index, w),
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (final i in _anchors)
                        Positioned(
                          left: (center + _at(i, w * .425)).dx - w * .081,
                          top: (center + _at(i, w * .425)).dy - 24,
                          width: w * .162,
                          height: 48,
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SymbolView(
                                    hours[i].sky,
                                    night: hours[i].night,
                                    size: w * .055,
                                  ),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      hour(hours[i].time)
                                          .replaceAll(' ', '')
                                          .toLowerCase(),
                                      textScaler: scale.clamp(
                                        maxScaleFactor: 1.15,
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: i == index ? saffron : white,
                                        fontWeight: FontWeight.w600,
                                        shadows: shadow,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: w * .245,
                        top: w * .243,
                        width: w * .51,
                        height: w * .505,
                        // The rectangular corners overlap several hour marks.
                        // Limit hit testing to the oval without clipping glyphs.
                        child: ClipOval(
                          clipBehavior: Clip.none,
                          child: Tap(
                            label: 'Open hourly chart at ${clock(h.time)}',
                            onTap: () => open(index),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: 196,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      selected
                                          ? hour(h.time)
                                          : data.firstLabel.toUpperCase(),
                                      textScaler: TextScaler.noScaling,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: paper,
                                        letterSpacing: 2,
                                        shadows: shadow,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: ValueListenableBuilder<double?>(
                                        valueListenable: this.scrub,
                                        builder: (ctx, v, _) {
                                          final pos = v == null
                                              ? index.toDouble()
                                              : ((v - hours.first.time.hour) %
                                                        24)
                                                    .clamp(0.0, 23.0);
                                          final a =
                                              hours[pos.floor()].temperature;
                                          final b =
                                              hours[pos.ceil()].temperature;
                                          return Text(
                                            temp(
                                              (a +
                                                      (b - a) *
                                                          (pos - pos.floor()))
                                                  .round(),
                                            ),
                                            textScaler: TextScaler.noScaling,
                                            style: display.copyWith(
                                              fontSize: 102,
                                              height: 1.06,
                                              letterSpacing: -4,
                                              shadows: shadow,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    Text(
                                      condition,
                                      textAlign: TextAlign.center,
                                      textScaler: TextScaler.noScaling,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: -.6,
                                        shadows: shadow,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    if (!large)
                                      Text(
                                        summary,
                                        textScaler: TextScaler.noScaling,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          shadows: shadow,
                                          color: secondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: w * .18,
                        right: w * .18,
                        child: Center(
                          child: selected
                              ? Tap(
                                  onTap: () => choose(null),
                                  child: const Text(
                                    'Back to now',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: saffron,
                                      fontWeight: FontWeight.w600,
                                      shadows: shadow,
                                    ),
                                  ),
                                )
                              : Semantics(
                                  label:
                                      'High ${temp(day.high)}, low ${temp(day.low)}',
                                  excludeSemantics: true,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          CupertinoIcons.arrow_up_right,
                                          color: saffron,
                                          size: 17,
                                        ),
                                        Text(
                                          temp(day.high),
                                          style: const TextStyle(
                                            fontSize: 18,
                                            color: paper,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 20),
                                        const Icon(
                                          CupertinoIcons.arrow_down_right,
                                          color: aqua,
                                          size: 17,
                                        ),
                                        Text(
                                          temp(day.low),
                                          style: const TextStyle(
                                            fontSize: 18,
                                            color: paper,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!selected && !data.expired && data.cards.isNotEmpty)
                  LocalCards((context) {
                    final card = data.cards.firstWhere(
                      (c) => c['key'] == 'timing',
                      orElse: () => data.cards.first,
                    );
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                      child: Text(
                        tr(
                          temp(0) == '32°'
                              ? card['imperial_title'] ?? card['title']
                              : card['title'],
                        ),
                        textAlign: TextAlign.center,
                        style: display.copyWith(fontSize: 17, height: 1.35),
                      ),
                    );
                  }),
                if (selected && [5, 6, 18, 19].contains(h.time.hour))
                  Text(moment(h), style: const TextStyle(color: paper)),
                if (large)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      '${temp(h.temperature)} · $condition\n$summary',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter(this.hours, this.index, this.width);
  final List<Hour> hours;
  final int index;
  final double width;

  @override
  bool hitTest(Offset position) =>
      _hourAt(position - Offset(width / 2, width / 2), width) != null;
  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(width / 2, width / 2);
    final radius = width * .315;
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    final bounds = Rect.fromCircle(center: Offset.zero, radius: radius * 1.57);
    canvas.drawOval(
      bounds,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x81101834), Color(0x86101834), Color(0x00101834)],
          stops: [0, .64, 1],
        ).createShader(bounds),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius - 9),
      _start - _step * .4,
      _step * 23.8,
      false,
      pen
        ..strokeWidth = .8
        ..color = const Color(0x58fff6e8),
    );
    for (final (i, h) in hours.indexed) {
      final color = switch (h.sky) {
        Sky.rain || Sky.drizzle || Sky.freezing => const Color(0xff63f2f4),
        Sky.storm => const Color(0xffe4aeff),
        Sky.snow => white,
        Sky.fog || Sky.cloudy => const Color(0xffdee5fa),
        _ => h.night ? const Color(0xffb8b5ff) : saffron,
      };
      for (int j = -2; j <= 2; j++) {
        final length = j == 0
            ? 11.0
            : j.abs() == 1
            ? 6.5
            : 3.5;
        final angle = i + j * .17;
        canvas.drawLine(
          _at(angle, radius - 3),
          _at(angle, radius + length),
          pen
            ..color = color.withValues(alpha: j == 0 ? 1 : .75)
            ..strokeWidth = j == 0 ? 2.25 : 1.25,
        );
      }
    }
    final cursor = _at(index.toDouble(), radius + 2);
    canvas.drawCircle(
      cursor,
      15,
      Paint()
        ..color = saffron.withValues(alpha: .4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(cursor, 8, Paint()..color = paper);
    canvas.drawCircle(cursor, 5, Paint()..color = const Color(0xffd2703c));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.hours != hours || old.index != index || old.width != width;
}
