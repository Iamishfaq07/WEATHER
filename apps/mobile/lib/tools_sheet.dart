import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'companion.dart';
import 'weather.dart';
import 'components.dart';
import 'morning.dart';
import 'reminders.dart';
import 'language.dart';

class ToolsSheet extends StatefulWidget {
  const ToolsSheet(this.data, this.other, this.prefs, {super.key});
  final Forecast data;
  final Forecast? other;
  final SharedPreferences prefs;
  @override
  State<ToolsSheet> createState() => _ToolsState();
}

class _ToolsState extends State<ToolsSheet> {
  String message = '';
  late String city = widget.data.id;
  Future<void> run(Future<bool?> Function() action) async {
    try {
      final ok = await action();
      if (mounted) {
        setState(
          () => message = ok == true
              ? 'Done'
              : 'Unavailable. Check permissions or refresh the forecast.',
        );
      }
    } on Object {
      if (mounted) {
        setState(() => message = 'Unavailable on this device or forecast.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.data;
    final reminders = Reminders(widget.prefs);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('Day planner')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Share the morning', style: display.copyWith(fontSize: 26)),
            Text(caption(f)),
            if (!f.expired &&
                f.asOf.hour == 10 &&
                f.sites.any((s) => s.id == 'gulmarg') &&
                f.cards.any((c) => c['key'] == 'gondola'))
              Tap(
                onTap: () => run(
                  () async => companion.invokeMethod<bool>('story', {
                    'png': await morning(
                      f,
                      null,
                      story: true,
                      gondola: true,
                      imperial: widget.prefs.getBool('fahrenheit') ?? false,
                    ),
                    'caption':
                        'Gulmarg · ${date(f.asOf)} · 10 AM IST · ${f.demo ? "Fictional demo" : "Open-Meteo estimate · CC BY 4.0"}',
                  }),
                ),
                child: const Text('Gulmarg · 10 AM IST'),
              ),
            if (!f.expired)
              Wrap(
                spacing: 16,
                children: [
                  for (final story in [true, false])
                    Tap(
                      onTap: () => run(
                        () async => companion.invokeMethod<bool>('story', {
                          'png': await morning(
                            f,
                            widget.other,
                            story: story,
                            imperial:
                                widget.prefs.getBool('fahrenheit') ?? false,
                          ),
                          'caption': caption(f),
                        }),
                      ),
                      child: Text(story ? 'Story · 9 × 16' : 'Feed · 4 × 5'),
                    ),
                ],
              )
            else
              const Text('Expired · refresh to export'),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(message, style: const TextStyle(color: saffron)),
            ),
            if (f.demo)
              const Text(
                'Reminders and departure countdowns require private estimates. No demo notifications are sent.',
              )
            else ...[
              if (!f.expired) ...[
                Text('Leave in…', style: display.copyWith(fontSize: 24)),
                const Text(
                  'Manual countdown · ends before this estimate expires. No live radar updates.',
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    for (final minutes in [5, 15, 30])
                      if (DateTime.now().millisecondsSinceEpoch / 1000 +
                              minutes * 60 <
                          epoch(f.expires))
                        Tap(
                          onTap: () => run(
                            () => companion.invokeMethod<bool>('departure', {
                              'minutes': minutes,
                              'place': f.city,
                              'start': epoch(f.asOf),
                            }),
                          ),
                          child: Text('$minutes min'),
                        ),
                  ],
                ),
              ],
              Text('Free reminders', style: display.copyWith(fontSize: 24)),
              const Text(
                'Checked on refresh. iOS chooses when background checks run. Delivery may be delayed or skipped. Quiet from 10 PM to 7 AM IST. One reminder per place every two hours. Select up to three towns. Additional towns need the regional writer.',
              ),
              Wrap(
                spacing: 12,
                children: [
                  for (final p in reminderPlaces)
                    Semantics(
                      selected: p == city,
                      child: Tap(
                        onTap: () => setState(() => city = p),
                        child: Text(
                          titleCase(p),
                          style: TextStyle(color: p == city ? saffron : white),
                        ),
                      ),
                    ),
                ],
              ),
              if (reminders.towns.length == 3 &&
                  !reminders.towns.contains(city))
                const Text(
                  'Turn off a town before adding a fourth.',
                  style: TextStyle(color: saffron),
                ),
              if (reminders.enabled.isNotEmpty)
                Text(
                  widget.prefs.getBool('refresh-requested') == true
                      ? 'Background checks requested'
                      : 'Foreground checks only · check Background App Refresh settings',
                  style: const TextStyle(color: aqua),
                ),
              for (final p in Preset.values)
                Row(
                  children: [
                    Expanded(child: Text(tr(p.label))),
                    Semantics(
                      label: tr(p.label),
                      child: CupertinoSwitch(
                        value: reminders.enabled.contains('$city/${p.name}'),
                        onChanged:
                            reminders.towns.length == 3 &&
                                !reminders.towns.contains(city)
                            ? null
                            : (on) => run(() => reminders.toggle(city, p, on)),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
