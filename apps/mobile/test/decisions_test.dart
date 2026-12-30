import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/decisions.dart';
import 'package:mausam_jk/weather.dart';

void main() {
  testWidgets('English highlights reveal the full report on demand', (t) async {
    final data = (await t.runAsync(Forecast.load))!.first;
    await t.pumpWidget(
      CupertinoApp(home: SingleChildScrollView(child: DecisionsView(data))),
    );
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.textContaining('US AQI 55'), findsOneWidget);
    expect(find.textContaining('Lowest over 6 h · 350 m'), findsOneWidget);
    expect(find.text('Expected snow by place'), findsNothing);
    expect(find.textContaining('hourly metres'), findsNothing);
    await t.tap(find.text('Allow extra time in poor visibility'));
    await t.pumpAndSettle();
    expect(find.textContaining('hourly metres'), findsOneWidget);
    await t.tap(find.text('Allow extra time in poor visibility'));
    await t.pumpAndSettle();
    expect(find.textContaining('hourly metres'), findsNothing);
    expect(find.textContaining('native review'), findsNothing);
  });
  testWidgets('fictional air, snow tabs and audience ordering', (t) async {
    final data = (await t.runAsync(Forecast.load))!.last;
    await t.pumpWidget(
      CupertinoApp(home: SingleChildScrollView(child: DecisionsView(data))),
    );
    expect(find.text('Poor air expected'), findsOneWidget);
    expect(find.textContaining('Fictional demo'), findsWidgets);
    await t.tap(find.bySemanticsLabel(RegExp('^Plans for')));
    await t.pumpAndSettle();
    await t.tap(find.text('Farmer'));
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.text('Orchard outlook')).dy,
      lessThan(t.getTopLeft(find.text('Visibility along your day')).dy),
    );
    expect(find.text('7 days'), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('^Plans for')));
    await t.pumpAndSettle();
    await t.tap(find.text('Show all'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Expected snow by place'));
    await t.pumpAndSettle();
    await t.tap(find.text('Expected snow by place'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('7 days'));
    await t.tap(find.text('7 days'));
    await t.pumpAndSettle();
    expect(find.textContaining('Gulmarg · 12 cm'), findsOneWidget);
  });
}
