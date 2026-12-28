import 'package:flutter/material.dart';

import '../theme/app_theme_tokens.dart';

/// Reserve space for the bundled logo while the first frame decodes.
class StationWordmark extends StatelessWidget {
  const StationWordmark({super.key, required this.width});

  static const image = AssetImage('assets/icon/bassdrive.png');
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: 440 / 148,
          child: const Image(
              image: image, semanticLabel: 'Bassdrive', fit: BoxFit.contain),
        ),
      );
}

/// The app icon's equalizer without the underline, for small sleeve imprints.
class StationEqualizer extends CustomPainter {
  const StationEqualizer(this.color);
  final Color color;
  static const _levels = [3, 5, 7, 6, 4, 3, 2, 3, 5, 4, 2, 1, 2, 3];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final dx = size.width / _levels.length;
    final dy = size.height / 7;
    for (final (column, count) in _levels.indexed) {
      for (var row = 1; row <= count; row++) {
        canvas.drawRect(
            Rect.fromLTWH(
                column * dx, size.height - row * dy, dx * .84, dy * .8),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(StationEqualizer old) => color != old.color;
}

class PlayedWordmark extends StatelessWidget {
  const PlayedWordmark({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.fill,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CustomPaint(
                size: const Size(28, 14),
                painter: StationEqualizer(context.appStyle.signal)),
            const SizedBox(width: 4),
            Text('PLAYED',
                textScaler: TextScaler.noScaling,
                style: context.appStyle.display(
                    size: 21, weight: FontWeight.w900, letterSpacing: .25)),
          ]),
        ),
      );
}
