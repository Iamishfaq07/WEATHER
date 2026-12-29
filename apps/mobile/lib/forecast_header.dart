import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

class ForecastHeader extends StatelessWidget {
  const ForecastHeader({
    super.key,
    required this.data,
    required this.place,
    required this.pilot,
    required this.missing,
    required this.unit,
    required this.city,
    required this.source,
    required this.wallpapers,
    required this.settings,
  });
  final Forecast data;
  final bool pilot, missing;
  final String unit, place;
  final VoidCallback city, source, wallpapers, settings;

  @override
  Widget build(BuildContext context) {
    final time = data.asOf;
    final sourceName = pilot ? 'Open-Meteo estimate' : 'Fictional demo';
    final textScale = MediaQuery.textScalerOf(context);
    final compact = textScale.scale(16) > 21;
    final stamp = '${hour(time)} IST'.replaceAll(' ', '\u00a0');
    return Column(
      children: [
        Row(
          children: [
            Tap(
              label: 'Sky wallpapers',
              onTap: wallpapers,
              child: const Icon(
                CupertinoIcons.photo_on_rectangle,
                size: 23,
                color: paper,
              ),
            ),
            Expanded(
              child: Tap(
                onTap: city,
                label: 'Change location, $place',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          place,
                          style: display.copyWith(
                            fontSize: 33,
                            letterSpacing: -.8,
                            height: 1.12,
                            shadows: shadow,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      CupertinoIcons.chevron_down,
                      size: 15,
                      color: paper,
                    ),
                  ],
                ),
              ),
            ),
            Tap(
              label: 'Temperature unit',
              onTap: settings,
              child: Text(
                '°$unit',
                textScaler: textScale.clamp(maxScaleFactor: 1.5),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: paper,
                ),
              ),
            ),
          ],
        ),
        Tap(
          onTap: source,
          label: missing
              ? 'Forecast source'
              : '$sourceName · ${date(time)} at ${clock(time)}. Forecast source',
          child: Text(
            missing
                ? sourceName
                : compact
                ? '$sourceName · ${time.day} ${months[time.month - 1]} · $stamp'
                : '$sourceName   ·   ${weekdays[time.weekday - 1].substring(0, 3)}, ${time.day} ${months[time.month - 1]}   ·   $stamp',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              letterSpacing: .4,
              fontWeight: FontWeight.w500,
              shadows: shadow,
            ),
          ),
        ),
      ],
    );
  }
}
