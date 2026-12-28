import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';

import 'companion.dart';
import 'components.dart';
import 'weather.dart';
import 'atmosphere.dart';

class Wallpapers extends StatefulWidget {
  const Wallpapers(this.weather, {super.key});
  final Hour? weather;
  @override
  State<Wallpapers> createState() => _WallpapersState();
}

class _WallpapersState extends State<Wallpapers> {
  int selected = 0;
  bool busy = false, error = false;
  final imageKey = GlobalKey();

  Future<void> export() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = false;
    });
    try {
      final preset = styles[selected];
      if (preset.$2 != Sky.sunny) {
        await precacheImage(
          AssetImage(
            preset.$2 == Sky.partly
                ? 'assets/clouds.webp'
                : 'assets/overcast.webp',
          ),
          context,
        );
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final box =
          imageKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final ByteData? bytes;
      try {
        bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (!mounted) return;
      final shared = await companion.invokeMethod<bool>(
        'share',
        bytes!.buffer.asUint8List(),
      );
      if (mounted) setState(() => error = shared != true);
    } on Exception {
      if (mounted) setState(() => error = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<(String, Sky, bool)> get styles => [
    if (widget.weather case final h?) ('Forecast', h.sky, h.night),
    ('Sunlight', Sky.partly, false),
    ('Rain', Sky.rain, false),
    ('Snow', Sky.snow, false),
    ('Moonlight', Sky.sunny, true),
    ('Mist', Sky.fog, false),
    ('Storm', Sky.storm, true),
  ];
  @override
  Widget build(BuildContext context) {
    final preset = styles[selected];
    final height = (MediaQuery.sizeOf(context).height * .47).clamp(
      280.0,
      510.0,
    );
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xff081e36),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 610),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sky wallpapers',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          color: paper,
                          fontWeight: FontWeight.w600,
                          fontSize: 25,
                          letterSpacing: -.7,
                        ),
                      ),
                    ),
                    Tap(
                      label: 'Close wallpapers',
                      onTap: () => Navigator.pop(context),
                      child: const Icon(
                        CupertinoIcons.xmark_circle_fill,
                        color: secondary,
                        size: 28,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: const Color(0x60ffffff),
                        width: 1.5,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x773881cb), blurRadius: 55),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(31),
                      child: SizedBox(
                        height: height,
                        width: height * 430 / 932,
                        child: FittedBox(
                          child: SizedBox(
                            width: 430,
                            height: 932,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                RepaintBoundary(
                                  key: imageKey,
                                  child: WallpaperSky(preset.$2, preset.$3),
                                ),
                                const ExcludeSemantics(
                                  child: Align(
                                    alignment: Alignment(0, -.79),
                                    child: Text(
                                      '9:41',
                                      textScaler: TextScaler.noScaling,
                                      style: TextStyle(
                                        fontSize: 106,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -5,
                                        shadows: shadow,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final (i, style) in styles.indexed)
                      Semantics(
                        selected: i == selected,
                        child: Tap(
                          label: style.$1,
                          onTap: () {
                            if (!busy) {
                              setState(() {
                                selected = i;
                                error = false;
                              });
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? const Color(0xff2e6396)
                                  : const Color(0xff153555),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: i == selected
                                    ? aqua
                                    : const Color(0x20ffffff),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SymbolView(style.$2, night: style.$3, size: 19),
                                const SizedBox(width: 6),
                                Text(
                                  style.$1,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Tap(
                  onTap: export,
                  label: 'Save or share wallpaper',
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: aqua,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (busy)
                          const CupertinoActivityIndicator(color: navy)
                        else
                          const Icon(
                            CupertinoIcons.square_arrow_up,
                            color: navy,
                            size: 21,
                          ),
                        const SizedBox(width: 8),
                        const Flexible(
                          child: Text(
                            'Save or share',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: navy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  error ? 'Unable to share. Please try again on iPhone.' : 'Choose Save Image, then select it in Settings → Wallpaper. The clock is only a preview. Exports are still images.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
