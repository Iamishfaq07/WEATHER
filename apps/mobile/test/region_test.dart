import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/atlas.dart';
import 'package:mausam_jk/weather.dart';
import 'package:mausam_jk/outlook.dart';
import 'package:mausam_jk/main.dart';
import 'package:mausam_jk/pilot.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'local decisions respect place names, time, language and source',
    () async {
      final city = (await Forecast.load()).first;
      final o = Outlook(city, (v) => '$v°');
      expect(routeQuestion('Fog for school?', city), Topic.visibility);
      expect(
        routeQuestion('NH-44 closed because of fog?', city),
        Topic.unsupported,
      );
      expect(routeQuestion('Weather in Gulmarg?', city), Topic.unsupported);
      expect(routeQuestion('Rain in 12 min?', city), Topic.unsupported);
      for (final query in [
        'Rain at 2:15 pm?',
        'आज जम्मू में बारिश',
        'جموں میں بارش',
        'Rain at 8 am today?',
        'Rain at 6 or 7pm?',
      ]) {
        expect(routeQuestion(query, city, model: 'timing'), Topic.unsupported);
      }
      expect(routeQuestion('PM2.5 at 6 pm?', city), Topic.air);
      expect(routeQuestion('पाला', city), Topic.orchard);
      expect(routeQuestion('دھند', city), Topic.visibility);
      expect(routeQuestion('बर्फ', city), Topic.timing);
      expect(routeQuestion('Where is the snow line?', city), Topic.freezing);
      expect(
        o.describe(Topic.visibility, at: city.hours[4]),
        contains('350 m'),
      );
      expect(o.describe(Topic.air, at: city.hours[4]), contains('PM₂.₅ 16'));
      for (final topic in [
        Topic.snow24,
        Topic.orchard,
        Topic.verification,
        Topic.gulmarg,
      ]) {
        expect(o.describe(topic), contains('Fictional demo'));
      }
    },
  );
  testWidgets('map shows hourly accumulation, city selection and source', (
    t,
  ) async {
    final f = (await t.runAsync(Forecast.load))!.first;
    await t.pumpWidget(
      CupertinoApp(
        home: SingleChildScrollView(
          child: SizedBox(width: 300, child: Atlas(f, imperial: false)),
        ),
      ),
    );
    await t.tap(find.text('Snow'));
    await t.ensureVisible(find.text('Gulmarg'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gulmarg'));
    await t.pump();
    t.widget<CupertinoSlider>(find.byType(CupertinoSlider)).onChanged!(8);
    await t.pump();
    expect(find.text('Gulmarg · 1.5 cm'), findsOneWidget);
    expect(find.textContaining('Fictional demo'), findsWidgets);
    expect(find.textContaining('Hour ending'), findsOneWidget);
  });
  testWidgets('VoiceOver can select a town and hear the source and hour', (
    t,
  ) async {
    final city = (await t.runAsync(Forecast.load))!.first;
    await t.pumpWidget(
      CupertinoApp(
        home: SingleChildScrollView(child: Atlas(city, imperial: false)),
      ),
    );
    t.semantics.tap(
      find.semantics.byLabel(RegExp('Gulmarg, .*IST.*Fictional demo')),
    );
    await t.pump();
    expect(find.textContaining('Gulmarg · '), findsOneWidget);
  });
  testWidgets('unavailable regional city never displays fallback city data', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'pilot-place': 'gulmarg'});
    final prefs = await SharedPreferences.getInstance();
    final calls = <String>[];
    final pilot = Pilot(
      prefs,
      'https://test.invalid',
      fetch: (uri) async {
        calls.add(uri.path);
        return '{}';
      },
    );
    final f = (await t.runAsync(Forecast.load))!;
    await t.pumpWidget(Mausam(f, prefs, pilot: pilot));
    await t.pumpAndSettle();
    expect(calls, contains('/pilot/weather/gulmarg'));
    expect(find.text('Gulmarg'), findsOneWidget);
    expect(
      find.textContaining('No saved forecast for Gulmarg'),
      findsOneWidget,
    );
    expect(find.text('Srinagar'), findsNothing);
    expect(find.text('18°'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
