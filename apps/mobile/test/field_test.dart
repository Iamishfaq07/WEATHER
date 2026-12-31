import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/field_guide.dart';
import 'package:mausam_jk/companion.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('local return answer uses the hour ending at arrival', () async {
    final d = (await Forecast.load()).first;
    final text = planQuestion(
      d,
      'Leave at noon and return after 6 hours',
      false,
    )!;
    expect(text, contains('Fictional demo'));
    expect(text, contains('1.6 mm'));
    final at = d.travel[8].time.toIso8601String();
    expect(returnGlance(d, at, false), contains('1.6 mm'));
    expect(returnGlance(d, at, true), contains('0.06 in'));
    expect(returnGlance(d, '2021-01-01', false), isNull);
    expect(
      planQuestion(d, 'Leave at 12pm, return 6 h', true),
      contains('0.06 in'),
    );
    expect(
      planQuestion(
        d,
        'Leave at noon and return after 6 hours. Road safe?',
        false,
      ),
      isNull,
    );
  });
  test('fictional viewing never seeds pilot comparisons', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final data = (await Forecast.load()).first;
    expect(sinceSeen(data, prefs), isNull);
    expect(prefs.getKeys(), isEmpty);
  });
  testWidgets('trip, mountain, sunrise and readings work in large text', (
    t,
  ) async {
    final d = (await t.runAsync(Forecast.load))!.first;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view.physicalSize = const Size(320, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    await t.pumpWidget(
      CupertinoApp(
        home: MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(1.35),
          ),
          child: FieldPage(d, prefs, false),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Wet on the way home.'), findsOneWidget);
    for (final item in ['By elevation', 'Home', 'Readings']) {
      await t.ensureVisible(find.text(item));
      await t.tap(find.text(item));
      await t.pumpAndSettle();
      expect(
        find.text(
          {
            'By elevation': 'Gulmarg by height',
            'Home': 'Orchard morning',
            'Readings': 'Check the readings',
          }[item]!,
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    }
  });
}
