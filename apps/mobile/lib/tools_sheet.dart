import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'companion.dart';
import 'weather.dart';
import 'components.dart';
import 'morning.dart';
import 'reminders.dart';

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
    final full = reminders.towns.length == 3 && !reminders.towns.contains(city);
    final leave = [
      for (final minutes in [5, 15, 30])
        if (DateTime.now().millisecondsSinceEpoch / 1000 + minutes * 60 <
            epoch(f.expires))
          minutes,
    ];
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Reminders & sharing'),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              liveRegion: true,
              child: message.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        message,
                        style: const TextStyle(color: saffron),
                      ),
                    ),
            ),
            const Heading('Reminders'),
            if (f.demo)
              const Panel(
                child: Text(
                  'Reminders and departure countdowns need live forecasts. No demo notifications are sent.',
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final p in reminderPlaces)
                    Choice(
                      titleCase(p),
                      on: p == city,
                      onTap: () => setState(() => city = p),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (full)
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'Turn off a town before adding a fourth.',
                    style: TextStyle(color: saffron),
                  ),
                ),
              Panel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    for (final (i, p) in Preset.values.indexed) ...[
                      if (i > 0) hairline,
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(child: Text(p.label)),
                            Semantics(
                              label: p.label,
                              child: CupertinoSwitch(
                                value: reminders.enabled.contains(
                                  '$city/${p.name}',
                                ),
                                onChanged: full
                                    ? null
                                    : (on) => run(
                                        () => reminders.toggle(city, p, on),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  [
                    'Up to three towns, one reminder per town every two hours, quiet from 10 PM to 7 AM IST. iOS decides when checks run, so reminders can be late or missed.',
                    if (reminders.enabled.isNotEmpty)
                      widget.prefs.getBool('refresh-requested') == true
                          ? 'Background checks requested.'
                          : 'Checks run only while the app is open. Turn on Background App Refresh in Settings.',
                  ].join(' '),
                  style: const TextStyle(
                    color: secondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              if (!f.expired && leave.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Heading('Leave in…'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final minutes in leave)
                      Choice(
                        '$minutes min',
                        on: false,
                        onTap: () => run(
                          () => companion.invokeMethod<bool>('departure', {
                            'minutes': minutes,
                            'place': f.city,
                            'start': epoch(f.asOf),
                          }),
                        ),
                      ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text(
                    'A countdown on your Lock Screen. It does not follow live weather.',
                    style: TextStyle(color: secondary, fontSize: 13),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 20),
            const Heading('Share a picture'),
            if (f.expired)
              const Text('Refresh the forecast to share it.')
            else
              Wrap(
                spacing: 8,
                children: [
                  for (final story in [true, false])
                    Choice(
                      story ? 'Story' : 'Feed post',
                      on: false,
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
                    ),
                  if (f.asOf.hour == 10 &&
                      f.sites.any((s) => s.id == 'gulmarg') &&
                      f.cards.any((c) => c['key'] == 'gondola'))
                    Choice(
                      'Gulmarg, 10 AM',
                      on: false,
                      onTap: () => run(
                        () async => companion.invokeMethod<bool>('story', {
                          'png': await morning(
                            f,
                            null,
                            story: true,
                            gondola: true,
                            imperial:
                                widget.prefs.getBool('fahrenheit') ?? false,
                          ),
                          'caption':
                              'Gulmarg · ${date(f.asOf)} · 10 AM IST · ${f.demo ? "Fictional demo" : "Open-Meteo estimate · CC BY 4.0"}',
                        }),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
