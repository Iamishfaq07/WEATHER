import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

/// Never carry current-only readings forward into a preview.
class Conditions extends StatelessWidget {
  const Conditions(this.data, this.temp, {super.key, this.preview});
  final Forecast data;
  final Hour? preview;
  final String Function(int) temp;
  @override
  Widget build(BuildContext context) {
    final us = temp(0) == "32°";
    final current = preview ?? data.travel.firstOrNull ?? data.hours.first;
    final liveHour = current.time == data.asOf;
    final metres =
        current.visibilityM ??
        (liveHour ? (data.visibility * 1000).round() : null);
    final level = switch (data.uv) {
      <= 2 => 'Low',
      <= 5 => 'Moderate',
      <= 7 => 'High',
      <= 10 => 'Very high',
      _ => 'Extreme',
    };
    final cells = <(IconData, String, String)>[
      if (liveHour) ...[
        (
          CupertinoIcons.wind,
          'Wind',
          '${us ? '${(data.wind / 1.609344).toStringAsFixed(1)} mph' : '${data.wind} km/h'} from ${data.direction}',
        ),
        (CupertinoIcons.drop, 'Humidity', '${data.humidity}%'),
        (CupertinoIcons.sun_max, 'UV index', '${data.uv} · $level'),
      ],
      if (!liveHour && current.apparent != null)
        (
          CupertinoIcons.thermometer,
          'Feels like',
          '${(us ? current.apparent! * 1.8 + 32 : current.apparent!).toStringAsFixed(1)} °${us ? "F" : "C"}',
        ),
      if (!liveHour && current.wind != null)
        (
          CupertinoIcons.wind,
          'Wind',
          '${(us ? current.wind! / 1.609344 : current.wind!).toStringAsFixed(1)} ${us ? "mph" : "km/h"}',
        ),
      if (!liveHour && current.probability != null)
        (
          CupertinoIcons.drop,
          'Precipitation chance',
          '${current.probability}%',
        ),
      if (metres != null)
        (
          CupertinoIcons.eye,
          'Visibility',
          us
              ? '${(metres / 1609.344).toStringAsFixed(2)} mi'
              : metres < 1000
              ? "$metres m"
              : "${metres / 1000} km",
        ),
      if (current.clouds != null)
        (CupertinoIcons.cloud, 'Cloud cover', '${current.clouds}%'),
      if (current.rain != null && current.snow != null)
        (
          CupertinoIcons.cloud_rain,
          'Rain · snow',
          us
              ? '${(current.rain! / 25.4).toStringAsFixed(2)} · ${(current.snow! / 2.54).toStringAsFixed(2)} in'
              : '${current.rain} mm · ${current.snow} cm',
        ),
    ];
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: LayoutBuilder(
        builder: (context, c) {
          final wide =
              c.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 290;
          final columns = wide && c.maxWidth >= 310 ? 2 : 1;
          Widget cell((IconData, String, String) item) => MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0x184fceea),
                    ),
                    child: Icon(item.$1, size: 17, color: aqua),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$2,
                          style: const TextStyle(
                            color: secondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.$3,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
          return Column(
            children: [
              for (int i = 0; i < cells.length; i += columns) ...[
                if (i > 0) hairline,
                Row(
                  children: [
                    for (int j = i; j < i + columns; j++)
                      Expanded(
                        child: j < cells.length
                            ? cell(cells[j])
                            : const SizedBox(),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
