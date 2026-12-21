import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// The scene is drawn once per size. The moon and its reflection share an axis.
class Lake extends CustomPainter {
  const Lake();
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height, horizon = h * .765;
    final rand = math.Random(81);
    final brush = Paint();
    final pen = Paint()..strokeCap = StrokeCap.round;
    void fill(Path path, int rgb) =>
        c.drawPath(path, brush..color = Color(rgb));
    void dot(double x, double y, double r, int rgb) =>
        c.drawCircle(Offset(x, y), r, brush..color = Color(rgb));
    void line(
      double x,
      double y,
      double dx,
      double dy,
      int rgb,
      double thickness,
    ) => c.drawLine(
      Offset(x, y),
      Offset(x + dx, y + dy),
      pen
        ..color = Color(rgb)
        ..strokeWidth = thickness,
    );
    void glow(Offset center, double radius, Color color) {
      c.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    void pine(double x, double y, double height, int color) {
      final tree = Path()..moveTo(x, y - height);
      for (int side in [1, -1]) {
        for (int j = 0; j < 5; j++) {
          final spread = height * (.072 + .021 * j) * side;
          final level = y - height * (.72 - .169 * j);
          tree.lineTo(x + spread, level);
          tree.lineTo(x + spread * .39, level - height * .033);
        }
        tree.lineTo(x, y);
        tree.moveTo(x, y - height);
      }
      fill(tree, color);
    }

    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xff0c1229),
            Color(0xff202c5b),
            Color(0xff575c9b),
            Color(0xffefab98),
            Color(0xff645c92),
          ],
          stops: [0, .43, .65, .77, 1],
        ).createShader(Offset.zero & size),
    );
    for (int n = 0; n < 98; n++) {
      final x = rand.nextDouble() * w, y = rand.nextDouble() * h * .66;
      if (x < w * .58 && y > h * .24) continue;
      dot(
        x,
        y,
        .25 + rand.nextDouble() * .82,
        n % 3 == 0 ? 0xc8ffefd0 : 0x8fdce0ff,
      );
    }
    for (final (x, y) in [
      (.57, .28),
      (.92, .48),
      (.12, .09),
      (.65, .51),
      (.41, .19),
    ]) {
      line(w * x - 2, h * y, 4, 0, 0xbafff5de, 1);
      line(w * x, h * y - 3, 0, 6, 0xcffff7dc, 1);
    }
    final mx = w * .777, my = h * .386;
    final moon = Offset(mx, my), r = math.min(36.0, w * .085);
    glow(moon, r * 3.75, const Color(0x53ffe6c2));
    glow(moon, r * 1.55, const Color(0x56ffdfaa));
    c.drawCircle(
      moon,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfffff9df), Color(0xffffd89e)],
        ).createShader(Rect.fromCircle(center: moon, radius: r)),
    );
    for (final (x, y, k) in [
      (-.45, .26, .21),
      (-.16, .54, .1),
      (.45, -.49, .14),
    ]) {
      dot(mx + x * r, my + y * r, r * k, 0x1ae4a374);
    }
    for (int j = 0; j < 6; j++) {
      final x = w * (.72 + rand.nextDouble() * .24),
          y = h * (.52 + rand.nextDouble() * .09);
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: w * .16,
          height: 2.1 + j % 2,
        ),
        brush..color = const Color(0x3beed1d9),
      );
    }
    // Overlapping ridges, a light gap on the far shore and a warm path across the water.
    for (int j = 0; j < 3; j++) {
      final ridge = Path()..moveTo(0, horizon);
      for (int k = 0; k <= 60; k++) {
        final t = k / 60;
        final y =
            horizon -
            h *
                (.105 -
                    j * .031 +
                    .038 * math.cos(t * 8 + j * .85) +
                    .016 * math.sin(t * 17 + j) +
                    .011 * rand.nextDouble());
        ridge.lineTo(t * w, y);
      }
      fill(
        ridge
          ..lineTo(w, horizon)
          ..close(),
        [0xff595e95, 0xff404978, 0xff2c3766][j],
      );
    }
    final water = Rect.fromLTRB(0, horizon, w, h);
    c.drawRect(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff7d7fb5), Color(0xff343f72), Color(0xff101628)],
        ).createShader(water),
    );
    for (int j = 0; j < 74; j++) {
      line(
        rand.nextDouble() * w,
        horizon + rand.nextDouble() * h * .2,
        rand.nextDouble() * 22,
        0,
        0x2195bbfa,
        1,
      );
    }
    for (int j = 0; j < 22; j++) {
      final t = j / 22,
          length = (r + .5 * r * rand.nextDouble()) * (1 - t * .84);
      line(
        mx - length / 2 + (rand.nextDouble() - .5) * r * .72,
        horizon + 1 + t * h * .167,
        length,
        0,
        Color(0xffffd59c).withValues(alpha: .85 * (1 - t)).toARGB32(),
        1.6,
      );
    }
    fill(
      Path()
        ..moveTo(0, h * .73)
        ..quadraticBezierTo(w * .28, h * .76, w * .495, h * .825)
        ..lineTo(0, h * .84)
        ..close(),
      0xff182445,
    );
    for (int j = 0; j < 42; j++) {
      final t = rand.nextDouble() * .41;
      pine(
        w * t,
        h * (.788 + .059 * t),
        (1 - t * 1.6) * (12 + rand.nextDouble() * 45),
        0xff182445,
      );
    }

    // Small cabin with two lit windows, pitched roof and chimney.
    c.save();
    c.translate(w * .306, h * .797);
    final scale = w / 390;
    c.scale(scale, scale);
    c.drawRect(
      const Rect.fromLTWH(-22, -15, 45, 16),
      brush..color = const Color(0xff473453),
    );
    fill(
      Path()
        ..moveTo(-24, 0)
        ..lineTo(-24, -14)
        ..lineTo(-12, -28)
        ..lineTo(0, -14)
        ..lineTo(0, 0)
        ..close(),
      0xff754c5d,
    );
    c.drawRect(
      const Rect.fromLTWH(9, -33, 5, 16),
      brush..color = const Color(0xff242641),
    );
    fill(
      Path()
        ..moveTo(-13, -29)
        ..lineTo(13, -29)
        ..lineTo(28, -13)
        ..lineTo(1, -13)
        ..close(),
      0xff202344,
    );
    line(-27, -13, 14, -16, 0xff252542, 3);
    line(-13, -29, 26, 0, 0xff9a7692, 1);
    for (final x in [-13.0, 6.0, 16.0]) {
      glow(Offset(x, -7), 14, const Color(0x88ff984c));
      c.drawRect(
        Rect.fromCenter(center: Offset(x, -7), width: 4.3, height: 6),
        brush..color = const Color(0xffffd696),
      );
    }
    c.restore();
    for (int j = 0; j < 7; j++) {
      line(
        w * .304 + rand.nextDouble() * 12,
        h * .836 + j * 3,
        10 + rand.nextDouble() * 12,
        0,
        0x92f9bd98,
        1.4,
      );
    }
    for (int i = 0; i < 13; i++) {
      pine(
        w * (.87 + rand.nextDouble() * .15),
        h * .918,
        18 + rand.nextDouble() * h * .23,
        0xff131d38,
      );
    }
    fill(
      Path()
        ..moveTo(0, h * .83)
        ..cubicTo(w * .38, h * .97, w * .6, h * .984, w, h * .86)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      0xff101627,
    );
    for (final t in [.0, .05, .125, .165, .89, .945, .995]) {
      pine(
        w * t,
        h * .933,
        h * (.06 + .22 * (t - .5).abs()) * (.55 + rand.nextDouble() * .82),
        0xff101627,
      );
    }
    final fade = Rect.fromLTRB(0, h * .88, w, h);
    c.drawRect(
      fade,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00101627), Color(0xff101627)],
        ).createShader(fade),
    );
  }

  @override
  bool shouldRepaint(Lake oldDelegate) => false;
}
