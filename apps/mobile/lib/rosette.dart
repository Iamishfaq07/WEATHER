import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'components.dart';

/// Eight almond-shaped petals around the point used on the forecast dial.
class Rosette extends StatelessWidget {
  const Rosette({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _Petals());
}

class _Petals extends CustomPainter {
  const _Petals();
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.save();
    canvas.translate(r, r);
    canvas.scale(r);
    final petal = Path()
      ..moveTo(0, -.21)
      ..quadraticBezierTo(.38, -.63, 0, -1)
      ..quadraticBezierTo(-.38, -.63, 0, -.21);
    final pen = Paint();
    for (int i = 0; i < 8; i++) {
      canvas.drawPath(petal, pen..color = i.isEven ? saffron : paper);
      canvas.rotate(math.pi / 4);
    }
    canvas.drawCircle(Offset.zero, .105, pen..color = saffron);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Petals oldDelegate) => false;
}
