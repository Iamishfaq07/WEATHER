import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

/// Keep city, issue time and source together wherever the forecast appears.
class ForecastHeader extends StatelessWidget {
  const ForecastHeader({
    super.key,
    required this.data,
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
  final String unit;
  final VoidCallback city, source, wallpapers, settings;

  @override
  Widget build(BuildContext context) {
    final time = data.asOf;
    final sourceName = pilot ? 'Pilot' : 'Demo';
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final name = Tap(
      onTap: city,
      label: 'Change location, ${data.city}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              data.city,
              style: const TextStyle(
                fontSize: 32,
                letterSpacing: -1.2,
                height: 1.1,
                fontWeight: FontWeight.w600,
                shadows: shadow,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(CupertinoIcons.chevron_down, size: 16, color: white),
        ],
      ),
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _GlassControl(
          'Sky wallpapers',
          wallpapers,
          const Icon(CupertinoIcons.photo_on_rectangle, size: 20),
        ),
        const SizedBox(width: 9),
        _GlassControl(
          'Temperature unit',
          settings,
          Text(
            '°$unit',
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.45),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(7, 6, 5, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (compact) ...[
            controls,
            name,
          ] else
            Row(
              children: [
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: name),
                ),
                controls,
              ],
            ),
          Tap(
            onTap: source,
            label: missing
                ? 'Forecast source'
                : '$sourceName · ${date(time)} at ${clock(time)}. Forecast source',
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                const Icon(
                  CupertinoIcons.info_circle,
                  size: 15,
                  color: secondary,
                ),
                Text(
                  sourceName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: secondary,
                  ),
                ),
                if (!missing)
                  Text(
                    '${compact ? '' : '·  '}${weekdays[time.weekday - 1].substring(0, 3)}, ${time.day} ${months[time.month - 1]}  ·  ${hour(time)} IST',
                    style: const TextStyle(
                      color: secondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassControl extends StatelessWidget {
  const _GlassControl(this.label, this.action, this.child);
  final String label;
  final VoidCallback action;
  final Widget child;
  @override
  Widget build(BuildContext context) => Tap(
    onTap: action,
    label: label,
    child: Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x40ffffff), Color(0x22152642)],
        ),
        border: Border.all(color: const Color(0x52ffffff), width: .8),
      ),
      child: child,
    ),
  );
}

class Reading extends StatelessWidget {
  const Reading(this.data, this.temp, this.preview, {super.key});
  final Forecast data;
  final String Function(int) temp;
  final Hour? preview;
  @override
  Widget build(BuildContext context) {
    final h = preview ?? data.hours.first;
    final textScale = MediaQuery.textScalerOf(context);
    final condition = h.sky.describe(h.night);
    final height = MediaQuery.sizeOf(context).height;
    final today = data.days.first;
    const small = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      shadows: shadow,
    );
    Widget limit(IconData arrow, int value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(arrow, size: 16, color: white),
        const SizedBox(width: 2),
        Text(temp(value), style: small),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              temp(h.temperature),
              textScaler: textScale.clamp(maxScaleFactor: 1.25),
              style: TextStyle(
                fontSize: (height * .147).clamp(92, 134),
                fontWeight: FontWeight.w300,
                height: 1.08,
                letterSpacing: -6,
                shadows: shadow,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            condition,
            style: const TextStyle(
              fontSize: 25,
              letterSpacing: -.6,
              height: 1.15,
              fontWeight: FontWeight.w500,
              shadows: shadow,
            ),
          ),
          const SizedBox(height: 10),
          if (preview != null)
            Text(
              '${weekdays[h.time.weekday - 1]} · ${clock(h.time)}',
              style: small,
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  label: 'High ${temp(today.high)}',
                  excludeSemantics: true,
                  child: limit(CupertinoIcons.arrow_up, today.high),
                ),
                Semantics(
                  label: 'Low ${temp(today.low)}',
                  excludeSemantics: true,
                  child: limit(CupertinoIcons.arrow_down, today.low),
                ),
                Text('·  Feels like ${temp(data.feels)}', style: small),
              ],
            ),
        ],
      ),
    );
  }
}
