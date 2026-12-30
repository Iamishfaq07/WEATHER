import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'decisions.dart';
import 'week_plot.dart';
import 'metrics.dart';
import 'hour_chart.dart';
import 'hourly_strip.dart';
import 'weather.dart';

class Dashboard extends StatelessWidget {
  const Dashboard(
    this.data,
    this.temp, {
    super.key,
    this.preview,
    required this.onPreview,
  });
  final ValueChanged<Hour?> onPreview;
  final Hour? preview;
  final Forecast data;
  final String Function(int) temp;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Tap(
            onTap: () => details(
              context,
              data.baseline == null ? 'Hourly forecast' : 'Forecast changes',
              [
                if (data.baseline == null) 'Open-Meteo · Hourly estimates in IST. No earlier matching forecast on this device.',
                if (!data.demo && data.baseline != null)
                  'Compared with the forecast saved on ${date(data.baseline!)} at ${clock(data.baseline!)}.',
                if (data.demo)
                  'Sample forecasts for ${date(data.asOf)}\n${clock(data.baseline!)} → ${clock(data.asOf)}',
                for (final c in data.changes)
                  '${data.demo ? '' : '${weekdays[ist(c['time']).weekday - 1].substring(0, 3)} '}${hour(ist(c['time']))} · ${Sky.values.byName(c['before']).label} → ${Sky.values.byName(c['after']).label}',
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.arrow_2_circlepath,
                  size: 17,
                  color: saffron,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    data.summary,
                    style: display.copyWith(
                      fontSize: MediaQuery.sizeOf(context).width < 350
                          ? 15
                          : 18,
                      height: 1.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  CupertinoIcons.chevron_right,
                  size: 13,
                  color: saffron,
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 16),
          child: hairline,
        ),
        HourlyStrip(
          data,
          temp,
          preview: preview,
          open: (i) => showHours(context, data, temp, i, onPreview),
        ),
        const SizedBox(height: 48),
        WeekPlot(data, temp),
        Text(
          "${data.demo
              ? 'Fictional demo'
              : data.expired
              ? 'Expired · Open-Meteo estimate'
              : 'Open-Meteo estimate'} · Hour ending ${date(data.asOf)} · ${clock(data.asOf)}",
          style: const TextStyle(color: secondary, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Conditions(data, temp),
        const SizedBox(height: 16),
        DecisionsView(data, inches: temp(0) == "32°"),
      ],
    );
  }
}
