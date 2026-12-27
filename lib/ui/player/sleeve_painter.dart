part of 'horizon_painter.dart';

// Show sleeves use a 900-unit print. The skyline and light are stable even
// on small thumbnails, where the finer branches and paper grain are omitted.
void _printLandscape(Canvas canvas, Size size, ShowArt art, bool small) {
  canvas.save();
  canvas.scale(size.width / 900, size.height / 900);
  const bounds = Rect.fromLTWH(0, 0, 900, 900);
  final random = Random(art.seed);
  final p = art.palette.jacket;
  final lake = switch (art.palette) {
    SunsetPalette.violet || SunsetPalette.ember || SunsetPalette.azure => true,
    SunsetPalette.sunset || SunsetPalette.jade || SunsetPalette.orchid => false,
    _ => art.scene.index.isEven,
  };
  final (x, y, radius) = switch (art.palette) {
    SunsetPalette.sunset => (571.0, 257.0, 103.0),
    SunsetPalette.ember => (433.0, 352.0, 204.0),
    SunsetPalette.violet => (322.0, 295.0, 155.0),
    SunsetPalette.orchid => (557.0, 220.0, 62.0),
    _ => (
        250 + random.nextDouble() * 400,
        200 + random.nextDouble() * 135,
        85 + random.nextDouble() * 78
      ),
  };
  final sun = Offset(x, y);
  final paint = Paint()
    ..shader = ui.Gradient.linear(
        Offset.zero, const Offset(0, 480), [p.sky, p.horizon]);
  canvas.drawRect(bounds, paint);
  paint.shader = ui.Gradient.radial(
      sun, 420, [const Color(0x75fffce9), const Color(0x00fffce9)]);
  canvas.drawRect(bounds, paint);
  paint.shader = null;
  if (art.palette == SunsetPalette.orchid ||
      art.palette == SunsetPalette.violet ||
      art.scene == Horizon.aurora) {
    paint.color = const Color(0xbfffffec);
    for (var i = 0; i < 130; i++) {
      canvas.drawCircle(
          Offset(random.nextDouble() * 900, random.nextDouble() * 310),
          random.nextDouble() * 1.7 + .8,
          paint);
    }
  }
  canvas.drawCircle(sun, radius, paint..color = p.sun);

  void ridge(int n, Color color, double trees) {
    final phase =
        art.scene.index * 2 * pi / 3 + n * 2.9 + (art.seed % 31) * .006;
    double edge(double x) =>
        308 +
        n * 87 +
        68 * sin(x * .006 + phase) +
        54 * cos(x * .002 + phase * .36) +
        26 * sin(x * .013 + phase * 2) +
        7 * cos(x * .045 + phase) +
        12 * sin(x * .022 + n);
    final ridge = Path()..moveTo(0, 900);
    for (double i = 0; i <= 900; i += small ? 6 : 3) {
      ridge.lineTo(i, edge(i) + random.nextDouble() * 6);
    }
    ridge
      ..lineTo(900, 900)
      ..close();
    if (trees > 0) {
      for (double i = 0; i < 905; i += 2 + random.nextDouble() * trees * .065) {
        final h = trees *
            (.2 + .65 * random.nextDouble() + .32 * sin(i * .024 + phase));
        if (h < 4) continue;
        final base = edge(i) + 9, top = base - h;
        final w = h * (.078 + random.nextDouble() * .068);
        ridge.moveTo(i, top);
        final layers = small || h < 34 ? 1 : (h / 12).ceil();
        for (var j = 1; j <= layers; j++) {
          final t = j / layers;
          final arm = w * t * (.65 + random.nextDouble() * .7);
          ridge.lineTo(i + arm, top + t * h);
          ridge.lineTo(i + arm * .4, top + t * h);
        }
        for (var j = layers; j > 0; j--) {
          final t = j / layers;
          final arm = w * t * (.65 + random.nextDouble() * .7);
          ridge.lineTo(i - arm, top + t * h);
          ridge.lineTo(i - arm * .42, top + (t - .04) * h);
        }
        ridge.close();
      }
    }
    canvas.drawPath(ridge, paint..color = color);
    if (n >= 5) return;
    final start = 230.0 + n * 93;
    // The light between ridges is clipped to the trees and terrain.
    paint.shader = ui.Gradient.linear(Offset(0, start), Offset(0, start + 220),
        [p.horizon.withAlpha(0), p.horizon.withAlpha(150)]);
    canvas.drawPath(ridge, paint);
    paint.shader = null;
  }

  ridge(0, p.far.withAlpha(165), 0);
  ridge(1, lake ? p.mid : p.far, 0);
  ridge(2, lake ? p.near : p.mid, 18);
  if (lake) {
    paint.shader = ui.Gradient.linear(
        const Offset(0, 534),
        const Offset(0, 900),
        [p.far, p.mid, p.near, p.ink],
        const [0, .33, .67, 1]);
    canvas.drawRect(const Rect.fromLTWH(0, 534, 900, 366), paint);
    paint.shader = null;
    final glints = Path(), ripples = Path();
    for (var i = 0; i < (small ? 220 : 850); i++) {
      final dx = random.nextDouble() * 900, dy = random.nextDouble() * 365;
      final path = (dx - x).abs() < 130 - dy * .23 ? glints : ripples;
      path.addRect(Rect.fromLTWH(dx - 32, 534 + dy,
          7 + random.nextDouble() * 89, .9 + random.nextDouble() * 3));
    }
    canvas.drawPath(ripples, paint..color = p.ink.withAlpha(65));
    canvas.drawPath(glints, paint..color = p.sun.withAlpha(110));
  } else {
    ridge(3, p.mid, 42);
    ridge(4, p.near, 70);
  }
  ridge(5, lake ? p.ink : p.near, 95);
  ridge(6, p.ink, lake ? 140 : 265);
  paint
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = p.ink;
  final birds = Path();
  for (var i = 0; i < 6; i++) {
    final dx = (x > 420 ? 184 : 585) + random.nextDouble() * 171;
    final dy = y * .77 + random.nextDouble() * 83,
        r = 6 + random.nextDouble() * 12;
    birds
      ..moveTo(dx - r, dy - r * .33)
      ..quadraticBezierTo(dx - r * .45, dy - r * .43, dx, dy + r * .25)
      ..quadraticBezierTo(dx + r * .16, dy - r * .38, dx + r, dy - r * .6);
  }
  canvas.drawPath(birds, paint);
  canvas.restore();
}

final _grain = _paperGrain();

Float32List _paperGrain() {
  final random = Random(812);
  return Float32List.fromList(
      List.generate(36000, (_) => random.nextDouble() * 900));
}

void _printFinish(Canvas canvas, Size size, ShowArt art, bool small) {
  canvas.scale(size.width / 900, size.height / 900);
  final ink = Paint()..color = const Color(0xfffffdf1);
  canvas.save();
  canvas.translate(74, 76);
  canvas.skew(-.17, 0);
  for (var i = -2; i <= 2; i++) {
    canvas.drawRect(
        Rect.fromCenter(
            center: Offset(i * 14, 0), width: 9, height: 66 - i.abs() * 20),
        ink);
  }
  canvas.restore();
  if (small) return;
  final id = (art.seed % 99 + 1).toString().padLeft(2, '0');
  final label = TextPainter(
      text: TextSpan(
          text: 'BD  /  $id',
          style: AppStyle.jacket
              .kicker(size: 17, letterSpacing: 2, color: Color(0xe6fffaec))),
      textDirection: TextDirection.ltr)
    ..layout();
  label.paint(canvas, Offset(852 - label.width, 830));
  label.dispose();
  ink
    ..strokeWidth = 3
    ..color = const Color(0x14ffffff);
  canvas.drawRawPoints(ui.PointMode.points, _grain, ink);
  canvas.translate(2, 3);
  canvas.drawRawPoints(
      ui.PointMode.points, _grain, ink..color = const Color(0x11000000));
}
