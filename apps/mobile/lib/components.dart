import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'weather.dart';

const white = Color(0xffffffff);
const secondary = Color(0xffd0e3f6);
const yellow = Color(0xffffcf48);
const aqua = Color(0xff89e4ff);
const navy = Color(0xff082849);
const shadow = [
  Shadow(color: Color(0x6631526f), blurRadius: 10, offset: Offset(0, 2)),
];
const hairline = ColoredBox(
  color: Color(0x36ffffff),
  child: SizedBox(height: 0.7, width: double.infinity),
);

class SymbolView extends StatelessWidget {
  const SymbolView(this.sky, {super.key, this.night = false, this.size = 32});
  final Sky sky;
  final bool night;
  final double size;
  @override
  Widget build(BuildContext context) {
    final sun = Icon(
      night ? CupertinoIcons.moon_fill : CupertinoIcons.sun_max_fill,
      color: night ? white : yellow,
      size: sky == Sky.sunny ? size : size * .74,
    );
    return Semantics(
      label: sky.describe(night),
      child: SizedBox.square(
        dimension: size,
        child: switch (sky) {
          Sky.sunny => sun,
          Sky.fog => Icon(
            CupertinoIcons.cloud_fog_fill,
            size: size,
            color: white,
          ),
          Sky.snow => Icon(
            CupertinoIcons.cloud_snow_fill,
            size: size,
            color: white,
          ),
          Sky.drizzle => Icon(
            CupertinoIcons.cloud_drizzle_fill,
            size: size,
            color: aqua,
          ),
          Sky.freezing => Icon(
            CupertinoIcons.cloud_sleet_fill,
            size: size,
            color: aqua,
          ),
          Sky.storm => Icon(
            CupertinoIcons.cloud_bolt_fill,
            size: size,
            color: yellow,
          ),
          Sky.partly => Stack(
            children: [
              Positioned(top: 0, right: 0, child: sun),
              Positioned(
                bottom: 0,
                left: 0,
                child: Icon(
                  CupertinoIcons.cloud_fill,
                  color: white,
                  size: size * .82,
                ),
              ),
            ],
          ),
          Sky.cloudy => Icon(
            CupertinoIcons.cloud_fill,
            size: size,
            color: white,
          ),
          Sky.rain => Stack(
            alignment: Alignment.topCenter,
            children: [
              Icon(CupertinoIcons.cloud_rain_fill, color: aqua, size: size),
              Positioned(
                top: -.04 * size,
                child: Icon(
                  CupertinoIcons.cloud_fill,
                  color: white,
                  size: size * .87,
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.navigation = false,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final bool navigation;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(navigation ? 42 : 23);
    final contrast = MediaQuery.highContrastOf(context);
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: contrast
            ? navy
            : navigation
            ? const Color(0xc10e2c49)
            : const Color(0xb6124166),
        border: Border.all(color: const Color(0x35ffffff), width: .7),
      ),
      child: child,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: navigation ? 0 : 12),
      child: ClipRRect(
        borderRadius: radius,
        child: contrast
            ? content
            : BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: navigation ? 22 : 12,
                  sigmaY: navigation ? 22 : 12,
                ),
                child: content,
              ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 16, color: secondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: const TextStyle(
              color: secondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: .45,
            ),
          ),
        ),
      ],
    ),
  );
}

class Tap extends StatelessWidget {
  const Tap({super.key, required this.onTap, required this.child, this.label});
  final VoidCallback onTap;
  final Widget child;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: label != null,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: white, fontSize: 16),
        child: child,
      ),
    ),
  );
}

class RangeBar extends StatelessWidget {
  const RangeBar(this.day, this.all, {super.key, this.current});
  final List<Day> all;
  final Day day;
  final int? current;
  @override
  Widget build(BuildContext context) {
    final low = all.map((d) => d.low).reduce((a, b) => a < b ? a : b);
    final high = all.map((d) => d.high).reduce((a, b) => a > b ? a : b);
    double pos(int n) =>
        high == low ? 0.5 : ((n - low) / (high - low)).clamp(0, 1);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        return SizedBox(
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0x47032742),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Positioned(
                left: w * pos(day.low),
                right: w * (1 - pos(day.high)),
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xff65d9ec),
                        Color(0xffbae887),
                        Color(0xffffcf55),
                      ],
                    ),
                  ),
                ),
              ),
              if (current != null)
                Positioned(
                  left: (w - 10) * pos(current!),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: white,
                      shape: BoxShape.circle,
                      border: Border.all(width: 2, color: navy),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

void details(BuildContext context, String title, List<String> lines) {
  showCupertinoDialog<void>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(lines.join('\n\n')),
      ),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
