import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/atmosphere.dart';
import 'package:mausam_jk/sky_dial.dart';
import 'package:mausam_jk/weather.dart';

void main() {
  testWidgets('still hero and accessible dial follow the chosen hour', (
    t,
  ) async {
    final data = (await t.runAsync(Forecast.load))!.first;
    await t.runAsync(() async {
      for (final name in [
        'Fraunces',
        'CupertinoSystemText',
        'CupertinoSystemDisplay',
      ]) {
        await (FontLoader(
          name,
        )..addFont(rootBundle.load('fonts/Fraunces.ttf'))).load();
      }
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
            rootBundle.load(
              'packages/cupertino_icons/assets/CupertinoIcons.ttf',
            ),
          ))
          .load();
    });
    final scrub = ValueNotifier<double?>(null);
    addTearDown(scrub.dispose);
    const boundary = ValueKey('hero');
    for (final i in [0, 8]) {
      final h = data.hours[i];
      await t.pumpWidget(
        CupertinoApp(
          home: Center(
            child: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: RepaintBoundary(
                key: boundary,
                child: SizedBox(
                  width: 390,
                  height: 540,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      WeatherSky(h),
                      SkyDial(
                        data,
                        (c) => '$c°',
                        i == 0 ? null : h,
                        choose: (_) {},
                        scrub: scrub,
                        open: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('24-hour weather dial'), findsOneWidget);
      expect(find.text(h.sky.label), findsOneWidget);
      expect(t.binding.transientCallbackCount, 0);
      // Rasterization differs on the macOS builder. Interaction and semantics
      // still run on every platform.
      if (Platform.isLinux) {
        await expectLater(
          find.byKey(boundary),
          matchesGoldenFile('goldens/hero-$i.png'),
        );
      }
    }
  });
}
