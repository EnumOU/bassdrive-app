import 'package:flutter/material.dart';

import '../theme/app_theme_tokens.dart';
import '../theme/interaction.dart';

/// Both the square sleeve and the exposed vinyl open the show's archive.
class RecordJacket extends StatelessWidget {
  const RecordJacket(
      {super.key, required this.side, required this.cover, this.onOpen});
  final double side;
  final Widget cover;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    const shadow = BoxShadow(
        color: Color(0x73000000), blurRadius: 22, offset: Offset(0, 10));
    final jacket = SizedBox(
        height: side,
        width: side * 1.36,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Align(
              alignment: Alignment.centerRight,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, boxShadow: [shadow]),
                child: RepaintBoundary(
                    child: CustomPaint(
                        size: Size.square(side * .95),
                        painter: const _Vinyl())),
              )),
          SizedBox.square(
              dimension: side,
              child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [shadow]),
                  child: cover)),
        ]));
    if (onOpen == null) return jacket;
    return Tooltip(
        message: 'Open show archive',
        child: Semantics(
            button: true, child: AppInkWell(onTap: onOpen, child: jacket)));
  }
}

class _Vinyl extends CustomPainter {
  const _Vinyl();

  @override
  void paint(Canvas canvas, Size size) {
    const sheen = SweepGradient(colors: [
      Color(0xff243849),
      Color(0xff0B1520),
      Color(0xff435C70),
      Color(0xff090D13),
      Color(0xff1D2F41),
      Color(0xff0E1828),
      Color(0xff3A5266),
      Color(0xff0B1520),
      Color(0xff243849),
    ], stops: [
      0,
      .085,
      .155,
      .235,
      .45,
      .57,
      .67,
      .91,
      1
    ]);
    final rect = Offset.zero & size;
    final r = size.width / 2;
    final paint = Paint()..shader = sheen.createShader(rect);
    canvas.drawCircle(rect.center, r, paint);
    paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0xff436070);
    canvas.drawCircle(rect.center, r - .7, paint);
    paint
      ..strokeWidth = .85
      ..color = const Color(0x8c030b0d);
    for (double groove = r - 3; groove > r * .345; groove -= 2.2) {
      canvas.drawCircle(rect.center, groove, paint);
    }
    paint
      ..color = AppStyle.jacket.signal
      ..style = PaintingStyle.fill;
    canvas.drawCircle(rect.center, r * .332, paint);
    paint
      ..color = AppStyle.jacket.surface
      ..strokeWidth = r * .014;
    for (var i = 1; i <= 5; i++) {
      final y = r + i * r * .04;
      canvas.drawLine(
          Offset(r, y), Offset(r + r * .33 - i * i * r * .0028, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Vinyl old) => false;
}
