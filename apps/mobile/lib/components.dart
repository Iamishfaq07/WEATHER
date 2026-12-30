import 'package:cupertino_ui/cupertino_ui.dart';

import 'weather.dart';

const saffron = Color(0xffffc58b);
const paper = Color(0xfffff5df);
const display = TextStyle(
  fontFamily: 'Fraunces',
  fontWeight: FontWeight.w400,
  color: paper,
);
const white = Color(0xffffffff);
const secondary = Color(0xffdcdeeb);
const yellow = Color(0xffffc16f);
const aqua = Color(0xffa2e5e7);
const navy = Color(0xff101324);
const sheetSurface = BoxDecoration(
  borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xff2b344e), Color(0xff191f34), Color(0xff101324)],
  ),
  border: Border.fromBorderSide(
    BorderSide(color: Color(0x29ffffff), width: .7),
  ),
);
const shadow = [
  Shadow(color: Color(0x55082348), blurRadius: 10, offset: Offset(0, 2)),
];
const hairline = ColoredBox(
  color: Color(0x28ffffff),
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
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    final contrast = MediaQuery.highContrastOf(context);
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: contrast ? navy : null,
        gradient: contrast
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors:
                    MediaQuery.platformBrightnessOf(context) == Brightness.light
                    ? const [Color(0xee324763), Color(0xf121344f)]
                    : const [
                        Color(0xe5262c43),
                        Color(0xe320273f),
                        Color(0xeb171e32),
                      ],
              ),
        border: Border.all(color: const Color(0x48ffffff), width: .75),
      ),
      child: child,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: ClipRRect(borderRadius: radius, child: content),
    );
  }
}

/// One heading style for every section on every screen.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 4),
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 44,
        minWidth: double.infinity,
      ),
      // Wraps instead of overflowing at the largest text sizes.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runAlignment: WrapAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(text, style: display.copyWith(fontSize: 23)),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A selectable pill, used wherever the app offers a short list of choices.
class Choice extends StatelessWidget {
  const Choice(this.text, {super.key, required this.on, required this.onTap});
  final String text;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    child: Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on ? saffron : const Color(0x1affffff),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: on ? navy : white,
          ),
        ),
      ),
    ),
  );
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
              letterSpacing: 1.15,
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
    onTap: label != null ? onTap : null,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          color: white,
          fontSize: 16,
          fontFamilyFallback: ['DejaVuSans'],
        ),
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
                      colors: [Color(0xff65d9ec), Color(0xffc5bceb), saffron],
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

// Smooth a uniformly spaced series while keeping each segment inside its
// two measured endpoints. Changes of direction always get a flat tangent.
Path forecastCurve(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  double tangent(int i) {
    if (i == 0 || i == points.length - 1) return 0;
    final a = points[i].dy - points[i - 1].dy;
    final b = points[i + 1].dy - points[i].dy;
    return a * b <= 0 ? 0 : 2 * a * b / (a + b);
  }

  for (int i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    final dx = (b.dx - a.dx) / 3;
    path.cubicTo(
      a.dx + dx,
      a.dy + tangent(i - 1) / 3,
      b.dx - dx,
      b.dy - tangent(i) / 3,
      b.dx,
      b.dy,
    );
  }
  return path;
}
