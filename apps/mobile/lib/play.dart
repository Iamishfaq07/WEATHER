import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'language.dart';
import 'weather.dart';
import 'components.dart';

int streakAfter(int day, Json? last, bool correct) {
  if (!correct) return 0;
  if (last == null) return 1;
  final gap = day - (last['day'] as int);
  return gap >= 1 && gap <= 2 ? 1 + (last['streak'] as int) : 1;
}

class Play extends StatefulWidget {
  const Play(this.data, this.card, this.imperial, this.prefs, {super.key});
  final Forecast data;
  final Json card;
  final bool imperial;
  final SharedPreferences prefs;
  @override
  State<Play> createState() => _PlayState();
}

class _PlayState extends State<Play> {
  int get day => widget.data.asOf.millisecondsSinceEpoch ~/ 86400000;
  bool get quiz => widget.card['answer'] != null;
  String get key =>
      'play-${widget.data.demo}-${quiz ? "guess" : widget.data.id}';
  SharedPreferences get prefs => widget.prefs;
  Json? get prior {
    try {
      return jsonDecode(prefs.getString(key) ?? 'null');
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!quiz) {
      if (!prefs.containsKey('$key$day')) {
        prefs.setString(
          '$key$day',
          [...widget.card['lines'], widget.card['source']].join(' · '),
        );
      }
      prefs.remove('$key${day - 2}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final last = prior;
    if (quiz && last?['day'] == day) {
      return Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${tr(last!['answer'] == last['pick'] ? 'Correct' : 'Try tomorrow')} · ${tr(last['answer'])} · ${tr('Streak')} ${last['streak']}",
            ),
            for (final line in last[widget.imperial ? 'imperial' : 'lines'])
              Text(tr(line)),
            Text(tr(last['source'])),
          ],
        ),
      );
    }
    final past = prefs.getString('$key${day - 1}');
    if (!quiz && past == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!quiz) Text('${tr("Was it right?")} · ${tr(past!)}'),
        Wrap(
          spacing: 12,
          children: [
            for (final option
                in quiz ? ['Srinagar', 'Jammu', 'Tie'] : ['Yes', 'No'])
              Tap(
                onTap: () {
                  if (quiz) {
                    if (prior?['day'] == day) return;
                    prefs.setString(
                      key,
                      jsonEncode({
                        ...c,
                        'day': day,
                        'pick': option,
                        'streak': streakAfter(day, last, c['answer'] == option),
                      }),
                    );
                  } else {
                    prefs.setString('$key-vote', '$day$option');
                  }
                  setState(() {});
                },
                child: Text(
                  '${!quiz && prefs.getString("$key-vote") == "$day$option" ? "✓ " : ""}${option == "Srinagar"
                      ? "A · "
                      : option == "Jammu"
                      ? "B · "
                      : ""}${tr(option)}',
                ),
              ),
          ],
        ),
      ],
    );
  }
}
