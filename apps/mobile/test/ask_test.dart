import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/assistant.dart';
import 'package:mausam_jk/companion.dart';
import 'package:mausam_jk/outlook.dart';
import 'package:mausam_jk/pilot.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

String reply({String place = 'srinagar', int hours = 1}) => jsonEncode({
  'answer': 'Snow is shown on Sunday, 5.4 cm.',
  'place_id': place,
  'kind': 'ai_summary',
  'label': 'Written by AI from a model forecast. Not an official warning.',
  'as_of': DateTime.now().toUtc().toIso8601String(),
  'valid_until': DateTime.now()
      .toUtc()
      .add(Duration(hours: hours))
      .toIso8601String(),
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late List<(Uri, Map<String, dynamic>)> sent;
  late Future<String> Function() answer;
  late Pilot pilot;
  setUp(() async {
    // No Apple Intelligence in tests: topics are matched locally.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(companion, (_) async => null);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    sent = [];
    answer = () async => reply();
    pilot = Pilot(
      prefs,
      'https://test.invalid',
      post: (uri, body) {
        sent.add((uri, jsonDecode(body)));
        return answer();
      },
    );
  });

  test(
    'a question needs permission and carries only the listed fields',
    () async {
      await expectLater(
        pilot.ask('srinagar', 'Snow?', imperial: false),
        throwsA(isA<AskRefused>()),
      );
      expect(sent, isEmpty);
      await pilot.allowClaude(true);
      await pilot.ask('srinagar', 'Snow?', imperial: false);
      await pilot.ask('srinagar', 'क्या बर्फ गिरेगी?', imperial: true);
      await pilot.ask('srinagar', 'کیا برف باری ہوگی؟', imperial: false);
      expect(sent.first.$1.toString(), 'https://test.invalid/ask');
      expect(sent.first.$2, {
        'place': 'srinagar',
        'question': 'Snow?',
        'language': 'en',
        'units': 'metric',
      });
      expect([for (final s in sent) s.$2['language']], ['en', 'hi', 'ur']);
      expect(sent[1].$2['units'], 'imperial');
    },
  );

  test('answers for another place or an ended forecast are refused', () async {
    await pilot.allowClaude(true);
    answer = () async => reply(place: 'jammu');
    await expectLater(
      pilot.ask('srinagar', 'Snow?', imperial: false),
      throwsFormatException,
    );
    answer = () async => reply(hours: -1);
    await expectLater(
      pilot.ask('srinagar', 'Snow?', imperial: false),
      throwsFormatException,
    );
    await expectLater(
      Pilot(
        prefs,
        'http://test.invalid',
        post: pilot.post,
      ).ask('srinagar', 'Snow?', imperial: false),
      throwsFormatException,
    );
  });

  Future<void> open(WidgetTester t) async {
    final data = (await t.runAsync(Forecast.load))!.first;
    await t.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: AskSheet(Outlook(data, (n) => '$n°'), pilot: pilot),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String text) async {
    await t.enterText(find.byType(CupertinoTextField), text);
    await t.tap(find.bySemanticsLabel('Ask question'));
    // The spinner keeps moving behind the permission dialog.
    for (int i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('permission is asked once, then the AI answer is labelled', (
    t,
  ) async {
    await open(t);
    await type(t, 'Which day has snow?');
    expect(find.text('Let Claude answer?'), findsOneWidget);
    expect(sent, isEmpty);
    await t.tap(find.text('Use Claude'));
    await t.pumpAndSettle();
    expect(find.text('Snow is shown on Sunday, 5.4 cm.'), findsOneWidget);
    expect(find.textContaining('Written by AI'), findsOneWidget);
    expect(find.textContaining('Typed questions go to Claude'), findsOneWidget);
    await type(t, 'And rain?');
    expect(find.text('Let Claude answer?'), findsNothing);
    expect(sent.length, 2);
    await t.dragUntilVisible(
      find.text('Keep questions on this iPhone'),
      find.byType(ListView),
      const Offset(0, -100),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keep questions on this iPhone'));
    await t.pumpAndSettle();
    await type(t, 'Rain today?');
    expect(sent.length, 2);
    expect(find.textContaining('Written by AI'), findsNothing);
    await t.dragUntilVisible(
      find.textContaining('Questions stay on your iPhone'),
      find.byType(ListView),
      const Offset(0, -100),
    );
  });

  testWidgets('an Urdu answer reads right to left', (t) async {
    await pilot.allowClaude(true);
    const urdu = 'کل برف باری نہیں ہوگی۔';
    answer = () async => jsonEncode(jsonDecode(reply())..['answer'] = urdu);
    await open(t);
    await type(t, 'کیا کل برف ہوگی؟');
    expect(t.widget<Text>(find.text(urdu)).textDirection, TextDirection.rtl);
  });

  testWidgets('declining sends nothing and still answers', (t) async {
    await open(t);
    await type(t, 'Rain today?');
    await t.tap(find.text('Keep on iPhone'));
    await t.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Rain today?'), findsOneWidget);
    expect(find.text('Rain & snow'), findsWidgets);
  });

  testWidgets('a failed request falls back to the phone and says so', (
    t,
  ) async {
    await pilot.allowClaude(true);
    answer = () async => throw const AskRefused(429);
    await open(t);
    await type(t, 'Rain today?');
    expect(find.textContaining('Too many questions for now'), findsOneWidget);
    answer = () async => throw Exception('offline');
    await type(t, 'Rain today?');
    expect(find.textContaining('could not be reached'), findsOneWidget);
    expect(find.textContaining('Written by AI'), findsNothing);
  });
}
