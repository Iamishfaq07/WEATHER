import 'package:mausam_jk/language.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/decisions.dart';
import 'package:mausam_jk/weather.dart';

void main() {
  testWidgets('Hindi and right-to-left Urdu previews retain review notice', (
    t,
  ) async {
    final data = (await t.runAsync(Forecast.load))!.first;
    await t.runAsync(loadLanguages);
    addTearDown(() => language.value = 0);
    await t.pumpWidget(
      CupertinoApp(home: SingleChildScrollView(child: DecisionsView(data))),
    );
    for (final (i, title) in [(1, 'दिन की योजना'), (2, 'دن کی منصوبہ بندی')]) {
      language.value = i;
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(
        Directionality.of(t.element(find.text(title))),
        i == 2 ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(find.textContaining('needs native review'), findsOneWidget);
    }
  });
  testWidgets('fictional air, snow tabs and audience ordering', (t) async {
    final data = (await t.runAsync(Forecast.load))!.last;
    await t.pumpWidget(
      CupertinoApp(home: SingleChildScrollView(child: DecisionsView(data))),
    );
    expect(find.text('Elevated particles expected'), findsOneWidget);
    expect(find.textContaining('Fictional demo'), findsWidgets);
    await t.tap(find.text('Farmer'));
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text('Orchard outlook')).dy,
      lessThan(t.getTopLeft(find.text('Visibility along your day')).dy),
    );
    expect(find.text('7 days'), findsNothing);
    await t.tap(find.text('Show all'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('7 days'));
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.textContaining('Gulmarg · 12 cm'), findsOneWidget);
  });
}
