import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/theme/app_theme_tokens.dart';

/// Background for the mobile tabs. Distances are measured from the leading
/// edge so the sun tracks the same slot as the icons in either text direction.
class SunsetLandscape extends StatelessWidget {
  const SunsetLandscape({
    super.key,
    required this.sunCenter,
    required this.tabCount,
    required this.child,
  });

  final double sunCenter;
  final int tabCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 44,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppStyle.shortwave.background, Color(0xff123B5B)],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          start: sunCenter - 24,
          top: 4,
          child: SizedBox.square(
            dimension: 48,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xffE6F7FF),
                    AppStyle.shortwave.signal,
                    Color(0xff2898CE)
                  ],
                ),
                boxShadow: [
                  BoxShadow(color: Color(0x802898CE), blurRadius: 24),
                ],
              ),
            ),
          ),
        ),
        // The ridges stay fixed throughout the slide.
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _Ridges(tabCount)),
          ),
        ),
        child,
      ]),
    );
  }
}

class _Ridges extends CustomPainter {
  const _Ridges(this.tabCount);
  final int tabCount;

  static final _colors = [
    Color(0xff236597),
    Color(0xff123757),
    AppStyle.shortwave.background
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final (layer, color) in _colors.indexed) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0; x <= size.width.ceil(); x++) {
        // One valley per tab leaves the icon clear of the skyline.
        final valley =
            (1 - math.cos(x * 2 * math.pi * tabCount / size.width)) / 2;
        final y = 32 +
            layer * 5 +
            valley * (7 - layer * 1.5) +
            math.sin(x * .09 + layer * 2) * 2 +
            math.sin(x * .24 + layer) * 1.2 +
            math.cos(x * 7.7) * .7;
        path.lineTo(x.toDouble(), y);
      }
      path.lineTo(size.width, size.height);
      canvas.drawPath(path, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_Ridges oldDelegate) => oldDelegate.tabCount != tabCount;
}
