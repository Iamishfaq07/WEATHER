import 'package:cupertino_ui/cupertino_ui.dart';

import 'atmosphere.dart';
import 'components.dart';
import 'weather.dart';

class LocationSheet extends StatelessWidget {
  const LocationSheet({
    super.key,
    required this.forecasts,
    required this.current,
    required this.temp,
    required this.pilot,
  });
  final List<Forecast?> forecasts;
  final int current;
  final String Function(int) temp;
  final bool pilot;

  @override
  Widget build(BuildContext context) => Container(
    decoration: sheetSurface,
    constraints: BoxConstraints(
      maxWidth: 620,
      maxHeight: MediaQuery.sizeOf(context).height * .89,
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Locations',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      color: paper,
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.8,
                    ),
                  ),
                ),
                Tap(
                  onTap: () => Navigator.pop(context),
                  child: const Text(
                    'Done',
                    style: TextStyle(color: aqua, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            Text(
              'Jammu & Kashmir  ·  ${pilot ? "Open-Meteo" : "Demo"}',
              style: const TextStyle(fontSize: 14, color: secondary),
            ),
            const SizedBox(height: 20),
            for (final (i, f) in forecasts.indexed) ...[
              _tile(context, i, f),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    ),
  );
  Widget _tile(BuildContext context, int index, Forecast? data) {
    final name = titleCase((pilot ? region : places)[index]);
    final h = data == null || data.expired ? null : data.hours.first;
    final active = current == index;
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final details = data == null
        ? 'Tap to check coverage'
        : data.expired
        ? 'Expired · Tap to refresh'
        : '${h!.sky.describe(h.night)} · ${clock(data.asOf)}';
    final unit = temp(0) == '32°' ? 'F' : 'C';
    final temperature = h == null
        ? null
        : Text(
            '${temp(h.temperature)}$unit',
            style: const TextStyle(
              fontFamily: 'Fraunces',
              fontSize: 48,
              height: 1.1,
              letterSpacing: -2,
              fontWeight: FontWeight.w300,
              shadows: shadow,
            ),
          );
    return Semantics(
      selected: active,
      child: Tap(
        onTap: () => Navigator.pop(context, index),
        label:
            '$name, $details${h == null ? "" : ", ${temp(h.temperature)}$unit"}',
        child: Container(
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: active ? aqua : const Color(0x48ffffff),
              width: active ? 1.5 : .75,
            ),
          ),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(23)),
          child: Stack(
            children: [
              Positioned.fill(
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: FractionallySizedBox(
                    alignment: Alignment.topRight,
                    widthFactor: 1.55,
                    heightFactor: 1.7,
                    child: WeatherSky(h),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x52041a37), Color(0xb508223d)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (active) ...[
                          const Icon(
                            CupertinoIcons.checkmark_circle_fill,
                            size: 21,
                            color: aqua,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 24,
                              letterSpacing: -.6,
                              fontWeight: FontWeight.w600,
                              shadows: shadow,
                            ),
                          ),
                        ),
                        if (!large && temperature != null) temperature,
                      ],
                    ),
                    if (large && temperature != null) temperature,
                    const SizedBox(height: 14),
                    Text(
                      details,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        shadows: shadow,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
