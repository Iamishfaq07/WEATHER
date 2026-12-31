import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mausam_jk/main.dart';
import 'package:mausam_jk/morning.dart';

import 'package:mausam_jk/atmosphere.dart';
import 'package:mausam_jk/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('render', (t) async {
    const release = bool.fromEnvironment('STORE_DRAFTS');
    t.view.physicalSize = release ? const Size(440, 956) : const Size(393, 852);
    final output = release ? 'build/store-drafts' : 'build/previews';
    Directory(output).createSync(recursive: true);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 45, bottom: 28);
    await t.runAsync(() async {
      for (final name in [
        'CupertinoSystemText',
        'CupertinoSystemDisplay',
        'Ahem',
      ]) {
        final loader = FontLoader(name);
        for (final type in ['Light', 'Regular', 'Semibold', 'Bold']) {
          loader.addFont(
            File(
              '${const String.fromEnvironment('FONT_PATH', defaultValue: '/usr/share/fonts/truetype/open-sans')}/OpenSans-$type.ttf',
            ).readAsBytes().then((v) => ByteData.view(v.buffer)),
          );
        }
        await loader.load();
      }
      await (FontLoader(
        'Fraunces',
      )..addFont(rootBundle.load('fonts/Fraunces.ttf'))).load();
      final symbols = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      if (symbols.existsSync()) {
        await (FontLoader('DejaVuSans')..addFont(
              symbols.readAsBytes().then((v) => ByteData.view(v.buffer)),
            ))
            .load();
      }
      final loader = FontLoader('packages/cupertino_icons/CupertinoIcons');
      loader.addFont(
        rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
      );
      await loader.load();
    });
    final raw = jsonDecode(
      (await t.runAsync(() => rootBundle.loadString('assets/demo.json')))!,
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();

    Future<void> shot(String id) async {
      await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final motion = id.startsWith('turn-') || id.startsWith('map-');
        final pic = await b.toImage(pixelRatio: release && !motion ? 3 : 2);
        if (release && !motion) {
          expect(pic.width, 1320);
          expect(pic.height, 2868);
        }
        final bytes = await pic.toByteData(format: ui.ImageByteFormat.png);
        pic.dispose();
        File('$output/$id.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    Directory('build/previews').createSync(recursive: true);
    Future<void> open(String id, {Sky? condition, bool night = false}) async {
      await t.pumpWidget(const SizedBox());
      await prefs.setString('place', id);
      final samples = jsonDecode(jsonEncode(raw));
      if (condition != null) {
        // Synthetic weather cases for exercising the renderer. Never change
        // bundled data or call an external provider for the screenshot suite.
        final city = samples[id];
        final List hours = city['hourly'];
        final List days = city['daily'];
        final snowy = condition == Sky.snow;
        final wet = snowy || condition == Sky.rain;
        for (int i = 0; i < hours.length; i++) {
          final h = hours[i];
          final time = ist(h['time']);
          h['night'] = night
              ? (i < 7 || i >= 20)
              : (time.hour >= 19 || time.hour < 6);
          if (i < 5 || night) h['condition'] = condition.name;
          if (snowy) h['temperature'] -= 20;
          if (night) {
            h['temperature'] -= 9;
            h['time'] = DateTime.parse(h['time'])
                .add(const Duration(hours: 12))
                .toIso8601String();
          }
        }
        if (night) {
          city['feels'] -= 9;
          city['as_of'] = hours[0]['time'];
          city['valid_until'] = hours[1]['time'];
        }
        if (snowy) {
          city['feels'] -= 20;
          for (final day in days) {
            day['low'] -= 20;
            day['high'] -= 20;
            if (day['condition'] == 'rain') day['condition'] = 'snow';
          }
        }
        days[0]['condition'] = condition.name;
        days[0]['precipitation_probability'] = wet ? 90 : 5;
        city['comparison']['changes'] = [];
      }
      final data = [for (final key in places) Forecast(samples[key])];
      await t.pumpWidget(RepaintBoundary(key: key, child: Mausam(data, prefs)));
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 450)));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 350));
    }

    await t.runAsync(() async {
      final cities = await Forecast.load();
      for (final story in [true, false]) {
        final png = await morning(cities.first, cities.last, story: story);
        File('build/previews/${story ? 'story' : 'feed'}.png')
            .writeAsBytesSync(png);
      }
    });
    await open('srinagar');
    await shot('srinagar');
    if (const bool.fromEnvironment('FIELD_STUDY')) {
      await t.tap(find.text('Plan my return'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump(const Duration(milliseconds: 300));
      await shot('out-and-back');
      await t.tap(find.text('By elevation'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump(const Duration(milliseconds: 300));
      await shot('heights');
      await t.tap(find.text('Home'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump(const Duration(milliseconds: 300));
      await shot('orchard');
      return;
    }
    await t.tap(find.text('Map & alerts'));
    await t.pumpAndSettle();
    await t.dragUntilVisible(
      find.text('Gulmarg'),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await t.ensureVisible(find.text('Across J&K'));
    await t.pumpAndSettle();
    await t.tap(find.text('Snow'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gulmarg'));
    t.widget<CupertinoSlider>(find.byType(CupertinoSlider)).onChanged!(8);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Across J&K'));
    await t.pumpAndSettle();
    await shot('atlas');
    if (release) {
      for (int i = 0; i < 24; i++) {
        t.widget<CupertinoSlider>(find.byType(CupertinoSlider)).onChanged!(
          i.toDouble(),
        );
        await t.pump(const Duration(milliseconds: 150));
        await shot('map-$i');
      }
    }
    await t.tap(find.text('Weather'));
    await t.pumpAndSettle();
    if (!release) {
      await t.ensureVisible(find.text('Humidity'));
      await t.pumpAndSettle();
      await shot('conditions');
    }
    await t.ensureVisible(find.text('Plan the day'));
    await t.pumpAndSettle();
    await shot('plan');
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    if (release || const bool.fromEnvironment('CAPTURE_MOTION')) {
      final dial = t.getRect(find.byKey(const ValueKey('sky-dial')));
      final center = dial.topLeft + Offset(dial.width / 2, dial.width / 2);
      Offset point(double i) =>
          center +
          Offset.fromDirection(
            (138 + 264 * i / 23) * math.pi / 180,
            dial.width * .315,
          );
      final gesture = await t.startGesture(point(0));
      for (int i = 0; i < 44; i++) {
        await gesture.moveTo(point(math.min(8.0, i / 3.5)));
        await t.pump(const Duration(milliseconds: 67));
        await shot('turn-$i');
      }
      await gesture.up();
    } else {
      await t.tapAt(t.getCenter(find.text('6pm')));
    }
    await t.pump();
    expect(find.text('Back to now'), findsOneWidget);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 350)));
    await t.pump(const Duration(milliseconds: 180));
    await shot('dial');
    if (release) {
      await t.pumpWidget(const SizedBox());
      return;
    }
    await t.tap(find.text('Back to now'));
    await t.pumpAndSettle();
    await t.tap(find.text('Srinagar'));
    await t.pumpAndSettle();
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await shot('locations');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('The week ahead'));
    await t.pumpAndSettle();
    await shot('outlook');
    await t.tap(find.text('Today'));
    await t.pumpAndSettle();
    await shot('week');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, 3000));
    await t.pumpAndSettle();
    await t.tap(find.text('Ask'));
    await t.pumpAndSettle();
    await shot('assistant');
    await t.tap(find.byIcon(CupertinoIcons.xmark_circle_fill));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sky wallpapers'));
    await t.pumpAndSettle();
    await t.tap(find.text('Snow'));
    await t.pumpAndSettle();
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await shot('wallpapers');
    if (const bool.fromEnvironment('CAPTURE_WALLPAPERS')) {
      for (final name in [
        'Rain',
        'Snow',
        'Moonlight',
        'Sunlight',
        'Mist',
        'Storm',
      ]) {
        await t.tap(find.text(name));
        await t.pumpAndSettle();
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 300)),
        );
        await t.pumpAndSettle();
        final boundary = t.renderObject<RenderRepaintBoundary>(
          find
              .ancestor(
                of: find.byType(WallpaperSky),
                matching: find.byType(RepaintBoundary),
              )
              .first,
        );
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 3);
          expect(image.width, 1290);
          expect(image.height, 2796);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('build/previews/sky-${name.toLowerCase()}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }
    await t.tap(find.byIcon(CupertinoIcons.xmark_circle_fill));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Now'));
    await t.pumpAndSettle();
    await t.tap(find.text('Now'));
    await t.pumpAndSettle();
    final chart = t.getRect(find.byKey(const ValueKey('hour-chart')));
    await t.tapAt(Offset(chart.left + chart.width * 8 / 23, chart.center.dy));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 180));
    await shot('hourly-chart');
    await open('jammu');
    await shot('jammu');
    await open('jammu', condition: Sky.sunny, night: true);
    await shot('night');
    await open('srinagar', condition: Sky.snow);
    await shot('snow');
    if (const bool.fromEnvironment('CAPTURE_MOTION')) {
      for (int i = 0; i < 48; i++) {
        await t.pump(const Duration(milliseconds: 66));
        await shot('flakes-$i');
      }
    }
    await open('srinagar', condition: Sky.rain);
    await shot('rain');
    if (const bool.fromEnvironment('CAPTURE_MOTION')) {
      for (int i = 0; i < 48; i++) {
        await t.pump(const Duration(milliseconds: 66));
        await shot('frame-$i');
      }
    }
    await t.pumpWidget(const SizedBox());
  });
}
