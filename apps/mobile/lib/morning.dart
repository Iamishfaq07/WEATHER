import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'weather.dart';
import 'components.dart';

String caption(Forecast f) =>
    '${f.city} · ${date(f.asOf)} · What changes before you head out? ${f.demo ? "Fictional demo" : "Open-Meteo estimate · CC BY 4.0"} · ${clock(f.asOf)}';

bool matching(Forecast f, Forecast? other) =>
    other != null &&
    f.id != other.id &&
    f.demo == other.demo &&
    f.asOf == other.asOf &&
    !other.expired;

Future<Uint8List> morning(
  Forecast f,
  Forecast? other, {
  required bool story,
  bool imperial = false,
  bool gondola = false,
}) async {
  if (f.expired) throw StateError('Estimate expired');
  final compare = matching(f, other) ? other : null;
  final height = story ? 1920.0 : 1350.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final area = Rect.fromLTWH(0, 0, 1080, height);
  canvas.drawRect(
    area,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff264061), Color(0xff151d32), navy],
      ).createShader(area),
  );
  // The dial's arc is repeated outside the critical text zone.
  for (final y in [-100.0, height + 120]) {
    for (int tick = 0; tick < 72; tick++) {
      canvas.save();
      canvas.translate(540, y);
      canvas.rotate(6.283185307 * tick / 72);
      final accent = tick % 6 == 0;
      canvas.drawLine(
        const Offset(0, 270),
        Offset(0, accent ? 330 : 300),
        Paint()
          ..strokeWidth = accent ? 6 : 3
          ..strokeCap = StrokeCap.round
          ..color = (accent ? saffron : aqua).withValues(
            alpha: story ? .55 : .08,
          ),
      );
      canvas.restore();
    }
  }
  final top = story ? 285.0 : 100.0;
  final space = height - top - (story ? 350 : 100);
  void line(
    String value,
    double y,
    double font, {
    Color color = white,
    bool serif = false,
    double left = 80,
    double width = 920,
    double extent = .105,
  }) {
    final text = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: font,
          color: color,
          fontFamily: serif ? 'Fraunces' : 'CupertinoSystemText',
          height: 1.14,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    final scale = (space * extent / text.height).clamp(.25, 1.0);
    canvas.save();
    canvas.translate(left, top + y * space);
    canvas.scale(scale);
    text.paint(canvas, Offset.zero);
    canvas.restore();
    text.dispose();
  }

  line(
    'MAUSAM JK   /   ${f.demo ? "FICTIONAL DEMO" : "MODEL ESTIMATE"}',
    0,
    34,
    color: saffron,
  );
  line(
    f.cards
            .where((c) => c['key'] == (gondola ? 'gondola' : 'timing'))
            .firstOrNull?[imperial ? 'imperial_title' : 'title'] ??
        'The day ahead',
    .09,
    57,
    serif: true,
  );
  if (gondola) {
    final report = f.cards.firstWhere((c) => c['key'] == 'gondola');
    final lines = report[imperial ? 'imperial' : 'lines'] as List;
    for (final (i, item) in lines.take(6).indexed) {
      line(item, .22 + i * .095, 34, extent: .09);
    }
  } else {
    for (final (i, c) in [f, ?compare].indexed) {
      final y = .25 + .25 * i;
      final h = c.hours.first;
      line(c.city, y, 52, color: aqua, serif: true);
      line(
        imperial
            ? '${(h.temperature * 1.8 + 32).round()} °F'
            : '${h.temperature} °C',
        y + .052,
        121,
        serif: true,
        width: 425,
        extent: .122,
      );
      line(h.sky.describe(h.night), y + .092, 48, left: 512, width: 470);
      final rule = top + (y + .228) * space;
      canvas.drawLine(
        Offset(80, rule),
        Offset(1000, rule),
        Paint()
          ..color = const Color(0x506799c3)
          ..strokeWidth = 2,
      );
      line(
        'Retrieved ${date(c.retrieved ?? c.asOf)} · ${clock(c.retrieved ?? c.asOf)}',
        y + .18,
        30,
      );
    }
    if (compare == null) line('No matching second forecast', .53, 38);
  }
  line(
    gondola
        ? 'Check lift and road updates before leaving.'
        : f.air == null
        ? 'What changes before you head out?'
        : 'US AQI ${f.air!["us_aqi"]} · ${f.demo ? "Fictional demo" : "CAMS model estimate, not a CPCB station"} · ${clock(ist(f.air!["retrieved_at"]))}',
    .795,
    32,
    extent: .055,
  );
  line(
    '${date(f.asOf)} · ${clock(f.asOf)} · valid to ${date(f.expires)} ${clock(f.expires)}',
    .862,
    30,
  );
  line(
    f.demo
        ? 'Fictional sample · Mausam JK'
        : 'Weather by Open-Meteo · CC BY 4.0 · rounded estimates',
    .93,
    29,
    color: saffron,
  );
  final pic = recorder.endRecording();
  final image = await pic.toImage(1080, height.toInt());
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
    pic.dispose();
  }
}
