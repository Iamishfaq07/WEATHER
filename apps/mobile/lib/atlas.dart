import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'language.dart';
import 'weather.dart';

enum Layer {
  temp('Temperature'),
  snow('Snow'),
  total('Snow total'),
  wet('Precipitation'),
  sight('Visibility');

  const Layer(this.label);
  final String label;
}

class Atlas extends StatefulWidget {
  const Atlas(this.data, {super.key, required this.imperial});
  final Forecast data;
  final bool imperial;
  @override
  State<Atlas> createState() => _AtlasState();
}

class _AtlasState extends State<Atlas> {
  Layer layer = Layer.temp;
  int offset = 0;
  late String chosen = widget.data.id;
  String amount(SiteSeries s) {
    final h = s.series[offset];
    final us = widget.imperial;
    final sum = s.series
        .skip(1)
        .take(offset)
        .fold<double>(0, (v, h) => v + h.snow);
    return switch (layer) {
      Layer.total =>
        us
            ? '${(sum / 2.54).toStringAsFixed(2)} in'
            : '${sum.toStringAsFixed(1)} cm',
      Layer.temp =>
        us ? '${(h.temperature * 1.8 + 32).round()} °F' : '${h.temperature} °C',
      Layer.sight =>
        us
            ? '${(h.visibilityM / 1609.344).toStringAsFixed(2)} mi'
            : '${h.visibilityM} m',
      Layer.snow =>
        us ? '${(h.snow / 2.54).toStringAsFixed(2)} in' : '${h.snow} cm',
      Layer.wet =>
        us
            ? '${(h.precipitation / 25.4).toStringAsFixed(2)} in'
            : '${h.precipitation} mm',
    };
  }

  @override
  Widget build(BuildContext context) => LocalCards((context) {
    final data = widget.data;
    final sites = data.sites.where((s) => region.contains(s.id)).toList();
    if (data.expired || sites.isEmpty) {
      return Panel(
        child: Text(
          tr(
            data.expired
                ? 'Expired. Refresh the map.'
                : 'Regional map unavailable.',
          ),
        ),
      );
    }
    final selected =
        sites.where((s) => s.id == chosen).firstOrNull ?? sites.first;
    final endStamped = layer == Layer.wet || layer == Layer.snow;
    final at = selected.series[offset].time;
    final stamp = '${date(at)} · ${hour(at)} IST';
    final when = endStamped ? tr('Hour ending') : tr('At');
    final source = data.demo
        ? 'Fictional demo'
        : 'Open-Meteo estimate · CC BY 4.0';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("${8 - sites.length} ${tr('of 8 places unavailable')}"),
          Text(tr('Across J&K'), style: display.copyWith(fontSize: 26)),
          const LayerGuide('atlas'),
          const SizedBox(height: 8),
          Text(
            '${tr(source)} · ${tr("Point forecasts only")}',
            style: const TextStyle(color: aqua, fontSize: 14),
          ),
          Wrap(
            spacing: 14,
            children: [
              for (final item in Layer.values)
                Semantics(
                  selected: item == layer,
                  child: Tap(
                    onTap: () => setState(() => layer = item),
                    child: Text(
                      tr(item.label),
                      style: TextStyle(
                        fontSize: 15,
                        color: item == layer ? saffron : white,
                        decoration: item == layer
                            ? TextDecoration.underline
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: LayoutBuilder(
              builder: (ctx, c) {
                final w = c.maxWidth;
                final height = math.max(420.0, w * 1.18);
                if (MediaQuery.textScalerOf(ctx).scale(14) > 15 ||
                    w < 270 ||
                    sites.any((s) => s.series.first.time != data.asOf)) {
                  return Column(
                    children: [
                      for (final s in sites)
                        Tap(
                          onTap: () => setState(() => chosen = s.id),
                          child: Text(
                            '${s == selected ? "✓ " : ""}${titleCase(s.id)} · ${amount(s)} · ${date(s.series[offset].time)} ${clock(s.series[offset].time)}',
                          ),
                        ),
                    ],
                  );
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: SizedBox(
                    width: w,
                    height: height,
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: CustomPaint(painter: _Grid()),
                        ),
                        const Positioned(
                          top: 14,
                          right: 14,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.location_north_fill,
                                size: 15,
                                color: secondary,
                              ),
                              Text(
                                ' N',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final s in sites)
                          Positioned(
                            left: w * (s.lon - 74.05) / 1.6 - 28,
                            top: height * (34.85 - s.lat) / 2.45 - 23,
                            width: 56,
                            height: 46,
                            child: Semantics(
                              selected: s == selected,
                              button: true,
                              onTap: () => setState(() => chosen = s.id),
                              label:
                                  '${titleCase(s.id)}, ${amount(s)}, $when $stamp. $source',
                              child: ExcludeSemantics(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => chosen = s.id),
                                  child: Center(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: s == selected
                                            ? saffron
                                            : const Color(0xff17263c),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          width: s == selected ? 2 : 1,
                                          color: s == selected
                                              ? white
                                              : const Color(0xff95c5d6),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 3,
                                      ),
                                      width: 56,
                                      child: SizedBox(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              s.id
                                                  .substring(0, 3)
                                                  .toUpperCase(),
                                              style: TextStyle(
                                                letterSpacing: 1.1,
                                                fontWeight: FontWeight.w600,
                                                color: s == selected
                                                    ? navy
                                                    : aqua,
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              amount(s),
                                              style: TextStyle(
                                                color: s == selected
                                                    ? navy
                                                    : white,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
              '${titleCase(selected.id)} · ${amount(selected)}',
              style: display.copyWith(fontSize: 24),
            ),
          ),
          Text(
            layer == Layer.total
                ? '${tr("Snow total")} · ${clock(selected.series.first.time)} – $stamp'
                : '$when $stamp',
          ),
          Text(tr('Pins are point estimates. Blank spaces are unknown.')),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Tap(
                  label: 'Previous forecast hour',
                  onTap: () => setState(() => offset = math.max(0, offset - 1)),
                  child: const Icon(CupertinoIcons.chevron_left, color: aqua),
                ),
                Expanded(
                  child: Semantics(
                    label: 'Forecast hour',
                    value: stamp,
                    child: CupertinoSlider(
                      max: 24,
                      divisions: 24,
                      value: offset.toDouble(),
                      activeColor: saffron,
                      onChanged: (v) => setState(() => offset = v.round()),
                    ),
                  ),
                ),
                Tap(
                  label: 'Next forecast hour',
                  onTap: () =>
                      setState(() => offset = math.min(24, offset + 1)),
                  child: const Icon(CupertinoIcons.chevron_right, color: aqua),
                ),
              ],
            ),
          ),
          Text(
            '${tr(source)} · ${tr("Retrieved")} ${date(selected.retrieved)} ${clock(selected.retrieved)} · ${tr("valid to")} ${date(selected.series.first.time.add(const Duration(hours: 1)))} ${clock(selected.series.first.time.add(const Duration(hours: 1)))}',
            style: const TextStyle(color: secondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            children: [
              for (final site in sites)
                Semantics(
                  selected: site == selected,
                  child: Tap(
                    onTap: () => setState(() => chosen = site.id),
                    child: Text(
                      titleCase(site.id),
                      style: TextStyle(
                        fontSize: 15,
                        decoration: site == selected
                            ? TextDecoration.underline
                            : null,
                        color: site == selected ? saffron : aqua,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  });
}

class _Grid extends CustomPainter {
  const _Grid();
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff234964), Color(0xff0c172e)],
        ).createShader(rect),
    );
    final pen = Paint()
      ..color = const Color(0x265ebdca)
      ..strokeWidth = 1;
    for (int i = 1; i < 12; i++) {
      c.drawLine(
        Offset(i * s.width / 12, 0),
        Offset(i * s.width / 12, s.height),
        pen,
      );
      c.drawLine(
        Offset(0, i * s.height / 12),
        Offset(s.width, i * s.height / 12),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
