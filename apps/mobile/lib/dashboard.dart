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
  void changed(BuildContext context) => details(context, 'Forecast changes', [
    data.demo
        ? 'Sample forecasts for ${date(data.asOf)}\n${clock(data.baseline!)} → ${clock(data.asOf)}'
        : 'Compared with the forecast saved on ${date(data.baseline!)} at ${clock(data.baseline!)}.',
    for (final c in data.changes)
      '${data.demo ? '' : '${weekdays[ist(c['time']).weekday - 1].substring(0, 3)} '}${hour(ist(c['time']))} · ${Sky.values.byName(c['before']).label} → ${Sky.values.byName(c['after']).label}',
  ]);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('Next 24 hours'),
      if (data.changes.isNotEmpty)
        Tap(
          onTap: () => changed(context),
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.arrow_2_circlepath,
                  size: 16,
                  color: saffron,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    data.summary,
                    style: const TextStyle(fontSize: 15, color: paper),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  CupertinoIcons.chevron_right,
                  size: 12,
                  color: saffron,
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      HourlyStrip(
        data,
        temp,
        preview: preview,
        open: (i) => showHours(context, data, temp, i, onPreview),
      ),
      const SizedBox(height: 24),
      DecisionsView(data, inches: temp(0) == "32°"),
      const SizedBox(height: 16),
      WeekPlot(data, temp),
      Heading(data.expired ? 'At ${hour(data.asOf)}' : 'Conditions'),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
        child: Text(
          "${data.demo
              ? 'Fictional demo'
              : data.expired
              ? 'Saved · Open-Meteo'
              : 'Open-Meteo estimate'} · Hour ending ${clock(preview?.time ?? data.asOf)} · ${date(preview?.time ?? data.asOf)}",
          style: const TextStyle(color: secondary, fontSize: 13),
        ),
      ),
      Conditions(data, temp, preview: preview),
    ],
  );
}
