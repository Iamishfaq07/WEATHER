import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';
import 'weather.dart';

class DailySheet extends StatefulWidget {
  const DailySheet(this.data, this.temp, this.initial, {super.key});
  final Forecast data;
  final String Function(int) temp;
  final int initial;
  @override
  State<DailySheet> createState() => _DailySheetState();
}

class _DailySheetState extends State<DailySheet> {
  late int selected = widget.initial;
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final day = data.days[selected];
    final temp = widget.temp;
    final label = weekdays[day.date.weekday - 1];
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final high = temp(day.high), low = temp(day.low);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9,
        maxWidth: 620,
      ),
      decoration: sheetSurface,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${data.city} · 7 days',
                      style: const TextStyle(
                        fontFamily: 'Fraunces',
                        color: paper,
                        fontWeight: FontWeight.w600,
                        fontSize: 21,
                        letterSpacing: -.5,
                      ),
                    ),
                  ),
                  Tap(
                    onTap: () => Navigator.pop(context),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        color: aqua,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              LayoutBuilder(
                builder: (context, c) {
                  final columns = (c.maxWidth / (44 * scale)).floor().clamp(
                    1,
                    7,
                  );
                  final width = columns == 7
                      ? c.maxWidth / 7
                      : ((c.maxWidth / columns) - .1);
                  return Wrap(
                    runSpacing: 5,
                    children: [
                      for (final (i, d) in data.days.indexed)
                        SizedBox(
                          width: width,
                          child: Semantics(
                            selected: selected == i,
                            child: Tap(
                              label:
                                  '${weekdays[d.date.weekday - 1]}, ${date(d.date)}, ${d.sky.label}',
                              onTap: () => setState(() => selected = i),
                              child: AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                constraints: const BoxConstraints(minWidth: 44),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: selected == i
                                      ? const Color(0x30a3eaff)
                                      : const Color(0x00a3eaff),
                                  border: Border.all(
                                    width: .9,
                                    color: selected == i
                                        ? const Color(0x85b0edff)
                                        : const Color(0x00a3eaff),
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      weekdays[d.date.weekday - 1].substring(
                                        0,
                                        3,
                                      ),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: selected == i
                                            ? white
                                            : secondary,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      '${d.date.day}',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    SymbolView(d.sky, size: 23),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$label, ${date(day.date)}',
                      style: const TextStyle(color: secondary, fontSize: 15),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            day.sky.label,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                        SymbolView(day.sky, size: 52),
                      ],
                    ),
                    const SizedBox(height: 15),
                    Panel(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: _Reading('Low', low, false)),
                              Expanded(child: _Reading('High', high, true)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          RangeBar(day, data.days),
                          const SizedBox(height: 18),
                          hairline,
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              const Icon(
                                CupertinoIcons.drop_fill,
                                color: aqua,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  data.demo
                                      ? 'Precipitation chance'
                                      : 'Peak hourly precipitation chance',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: secondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${day.rain}%',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 5,
                              color: const Color(0x55011429),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: day.rain / 100,
                                heightFactor: 1,
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [Color(0xff6098ff), aqua],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${data.demo
                    ? "Demo"
                    : data.expired
                    ? "Expired estimate · Open-Meteo"
                    : "Open-Meteo"}  ·  ${date(data.asOf)}  ·  ${clock(data.asOf)}',
                style: const TextStyle(fontSize: 13, color: secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading(this.title, this.value, this.trailing);
  final String title, value;
  final bool trailing;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: trailing
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(color: secondary, fontSize: 14)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w300, fontSize: 43),
        ),
      ),
    ],
  );
}
