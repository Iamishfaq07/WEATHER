import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/play.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('daily forecast guess only scores on tap', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final m = (await t.runAsync(Forecast.load))!.first;
    final c = m.cards.firstWhere((v) => v['key'] == 'guess');
    await t.pumpWidget(CupertinoApp(home: Play(m, c, false, prefs)));
    expect(prefs.getKeys(), isEmpty);
    await t.tap(find.textContaining(c['answer']));
    await t.pumpAndSettle();
    expect(find.textContaining('Streak 1'), findsOneWidget);
    expect(find.textContaining('Fictional demo'), findsOneWidget);
    await t.pumpWidget(CupertinoApp(home: Play(m, c, true, prefs)));
    expect(find.textContaining('Streak 1'), findsOneWidget);
  });

  test('a correct guess bridges one missed day only', () {
    final last = {'streak': 3, 'day': 40};
    expect(streakAfter(41, last, true), 4);
    expect(streakAfter(42, last, true), 4);
    expect(streakAfter(43, last, true), 1);
    expect(streakAfter(41, last, false), 0);
  });
}
