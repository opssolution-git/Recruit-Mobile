import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The pictures [CategoryIcon] can draw.
enum CategoryArt { operations, backend, web, code, mobile, security, sales, marketing, finance, people, health, education, support, work }

/// Category picture: solid blue and mint shapes with frosted glass in front.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.art, {super.key, this.size = 56});
  final CategoryArt art;
  final double size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.square(size), painter: _ArtPainter(art)),
  );
}

const _blue = [Color(0xFF6FB1FF), Color(0xFF0A4DF5)];
const _mint = [Color(0xFF8DF0CB), Color(0xFF17C08A)];
const _white = [Colors.white, Color(0xFFDDEBFF)];
const _line = Color(0xFF8DB8FA);
const _deep = Color(0xFF1A62F7);
const _green = Color(0xFF2CCB98);

/// Draws on a 100 × 100 grid.
class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art);
  final CategoryArt art;
  late Canvas c;

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art;

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    c.save();
    c.scale(size.width / 100);
    switch (art) {
      case CategoryArt.operations:
        _solid(_gear(40, 43, 36), _blue);
        _solid(_oval(40, 43, 12), _white);
        _glass(_box(44, 48, 48, 44, 11), mintAt: const Offset(88, 90));
        _bar(53, 60, 8, _deep, 6);
        _bar(66, 60, 18);
        _bar(53, 70, 8, _deep, 6);
        _bar(66, 70, 14);
        _bar(53, 80, 8, _green, 6);
        _bar(66, 80, 18);
      case CategoryArt.backend:
        _solid(_box(22, 8, 56, 40, 10), _blue);
        _solid(_box(22, 62, 56, 30, 10), _mint);
        for (final y in [22.0, 54.0]) {
          _glass(_box(9, y, 82, 27, 10), blueAt: Offset(50, y), mintAt: y > 50 ? const Offset(60, 88) : null);
          _dot(22, y + 13.5, 4.5, _deep);
          _dot(35, y + 13.5, 4.5, _green);
          _bar(54, y + 13.5, 26);
        }
      case CategoryArt.web:
        _glass(_box(8, 14, 84, 72, 13), mintAt: const Offset(14, 92));
        c.save();
        c.clipPath(_box(8, 14, 84, 72, 13));
        _solid(Path()..addRect(const Rect.fromLTWH(8, 14, 84, 21)), _blue);
        c.restore();
        for (final x in [19.0, 28.0, 37.0]) {
          _dot(x, 24.5, 2.8, Colors.white);
        }
        _bar(18, 47, 28);
        _bar(18, 57, 20);
        _bar(18, 67, 24);
        _solid(_box(56, 45, 27, 31, 7), _mint);
      case CategoryArt.code:
        _solid(_box(24, 10, 68, 60, 13), _blue);
        _glass(_box(8, 26, 72, 62, 13), blueAt: const Offset(70, 34), mintAt: const Offset(14, 92));
        _stroke(
          Path()
            ..moveTo(23, 46)
            ..lineTo(36, 57)
            ..lineTo(23, 68),
          _deep,
          6.5,
        );
        _stroke(
          Path()
            ..moveTo(44, 70)
            ..lineTo(61, 70),
          _green,
          6.5,
        );
      case CategoryArt.mobile:
        _solid(_box(20, 6, 48, 88, 13), _blue);
        _solid(_box(26, 13, 36, 74, 8), _white);
        _bar(34, 24, 20);
        _bar(34, 34, 12);
        _glass(_box(42, 44, 46, 38, 12), blueAt: const Offset(46, 52), mintAt: const Offset(86, 86));
        _stroke(_tick(65, 63, 1), _green, 6.5);
      case CategoryArt.security:
        _solid(_shield(50, 8, 80, 86), _blue);
        _glass(_shield(50, 20, 56, 61), blueAt: const Offset(30, 24), mintAt: const Offset(60, 82));
        _stroke(_tick(50, 48, 1.3), _green, 7.5);
      case CategoryArt.sales:
        _solid(_box(58, 12, 24, 70, 8), _blue);
        _solid(_box(33, 32, 24, 50, 8), _mint);
        _glass(_box(8, 46, 84, 44, 12), blueAt: const Offset(72, 50), mintAt: const Offset(42, 52));
        _stroke(
          Path()
            ..moveTo(20, 78)
            ..lineTo(38, 65)
            ..lineTo(52, 73)
            ..lineTo(78, 57),
          _deep,
          5.5,
        );
        _dot(78, 57, 5.5, Colors.white);
      case CategoryArt.marketing:
        _solid(_box(28, 54, 17, 36, 7), _mint);
        _solid(_box(64, 34, 28, 28, 14), _blue);
        _glass(
          Path()
            ..moveTo(18, 34)
            ..lineTo(42, 34)
            ..lineTo(72, 13)
            ..quadraticBezierTo(79, 9, 79, 18)
            ..lineTo(79, 78)
            ..quadraticBezierTo(79, 87, 72, 83)
            ..lineTo(42, 64)
            ..lineTo(18, 64)
            ..quadraticBezierTo(8, 64, 8, 54)
            ..lineTo(8, 44)
            ..quadraticBezierTo(8, 34, 18, 34)
            ..close(),
          blueAt: const Offset(78, 48),
          mintAt: const Offset(36, 66),
        );
        _bar(19, 49, 20, _deep, 6);
      case CategoryArt.finance:
        _solid(_box(20, 14, 58, 44, 9), _blue);
        _solid(_box(29, 24, 54, 40, 9), _mint);
        _glass(_box(8, 36, 80, 54, 14), blueAt: const Offset(30, 42), mintAt: const Offset(78, 46));
        _solid(_box(62, 53, 32, 21, 10), _blue);
        _dot(74, 63.5, 4.5, Colors.white);
        _bar(19, 78, 24);
      case CategoryArt.people:
        _solid(_oval(68, 27, 14), _mint);
        _solid(_body(68, 46, 46, 36), _mint);
        _solid(_oval(40, 31, 18), _blue);
        _glass(_body(40, 50, 66, 42), blueAt: const Offset(34, 54), mintAt: const Offset(72, 70));
        _bar(29, 78, 22, _deep, 5);
      case CategoryArt.health:
        _stroke(_box(34, 11, 32, 30, 9), _deep, 8);
        _solid(_box(16, 24, 68, 40, 12), _blue);
        _glass(_box(8, 34, 84, 56, 15), blueAt: const Offset(50, 36), mintAt: const Offset(86, 92));
        _solid(Path.combine(PathOperation.union, _box(44, 45, 12, 34, 4), _box(33, 56, 34, 12, 4)), _mint);
      case CategoryArt.education:
        _glass(
          Path()
            ..moveTo(24, 44)
            ..lineTo(76, 44)
            ..lineTo(76, 72)
            ..quadraticBezierTo(50, 94, 24, 72)
            ..close(),
          blueAt: const Offset(50, 50),
          mintAt: const Offset(66, 86),
        );
        _solid(
          Path()
            ..moveTo(45, 17)
            ..quadraticBezierTo(50, 15, 55, 17)
            ..lineTo(92, 35)
            ..quadraticBezierTo(97, 38, 92, 41)
            ..lineTo(55, 59)
            ..quadraticBezierTo(50, 61, 45, 59)
            ..lineTo(8, 41)
            ..quadraticBezierTo(3, 38, 8, 35)
            ..close(),
          _blue,
        );
        _stroke(
          Path()
            ..moveTo(50, 38)
            ..lineTo(86, 46)
            ..lineTo(86, 68),
          _green,
          4,
        );
        _solid(_box(80, 65, 12, 18, 5), _mint);
      case CategoryArt.support:
        _solid(_bubble(34, 10, 58, 46, right: true), _blue);
        _glass(_bubble(8, 30, 68, 48), blueAt: const Offset(66, 36), mintAt: const Offset(14, 84));
        _dot(26, 54, 5, _deep);
        _dot(42, 54, 5, _deep);
        _dot(58, 54, 5, _green);
      case CategoryArt.work:
        _stroke(_box(34, 12, 32, 30, 9), _deep, 8);
        _solid(_box(16, 25, 68, 42, 12), _blue);
        _glass(_box(8, 36, 84, 54, 15), blueAt: const Offset(50, 38), mintAt: const Offset(14, 92));
        _bar(16, 60, 68, _line, 3);
        _solid(_box(41, 52, 18, 17, 6), _mint);
    }
    c.restore();
  }

  Path _box(double x, double y, double w, double h, double r) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

  Path _oval(double x, double y, double r) => Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  /// Shoulders: centred on [x], round on top.
  Path _body(double x, double y, double w, double h) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(x - w / 2, y, w, h),
        topLeft: Radius.circular(w * 0.42),
        topRight: Radius.circular(w * 0.42),
        bottomLeft: const Radius.circular(12),
        bottomRight: const Radius.circular(12),
      ),
    );

  Path _gear(double x, double y, double r) {
    var p = _oval(x, y, r * 0.78);
    for (var i = 0; i < 4; i++) {
      final tooth = _box(-r * 0.22, -r, r * 0.44, r * 2, r * 0.13);
      final m = Matrix4.translationValues(x, y, 0)..rotateZ(i * math.pi / 4);
      p = Path.combine(PathOperation.union, p, tooth.transform(m.storage));
    }
    return p;
  }

  Path _shield(double x, double y, double w, double h) => Path()
    ..moveTo(x, y)
    ..quadraticBezierTo(x + w * 0.24, y + h * 0.13, x + w * 0.44, y + h * 0.13)
    ..quadraticBezierTo(x + w / 2, y + h * 0.13, x + w / 2, y + h * 0.2)
    ..lineTo(x + w / 2, y + h * 0.45)
    ..cubicTo(x + w / 2, y + h * 0.74, x + w * 0.26, y + h * 0.9, x, y + h)
    ..cubicTo(x - w * 0.26, y + h * 0.9, x - w / 2, y + h * 0.74, x - w / 2, y + h * 0.45)
    ..lineTo(x - w / 2, y + h * 0.2)
    ..quadraticBezierTo(x - w / 2, y + h * 0.13, x - w * 0.44, y + h * 0.13)
    ..quadraticBezierTo(x - w * 0.24, y + h * 0.13, x, y)
    ..close();

  Path _bubble(double x, double y, double w, double h, {bool right = false}) {
    final tx = right ? x + w - 24 : x + 12;
    final tail = Path()
      ..moveTo(tx, y + h - 4)
      ..lineTo(right ? tx + 14 : tx - 2, y + h + 13)
      ..lineTo(tx + 18, y + h - 4)
      ..close();
    return Path.combine(PathOperation.union, _box(x, y, w, h, 15), tail);
  }

  Path _tick(double x, double y, double s) => Path()
    ..moveTo(x - 10 * s, y)
    ..lineTo(x - 3 * s, y + 7 * s)
    ..lineTo(x + 10 * s, y - 7 * s);

  void _solid(Path p, List<Color> colors) {
    c.drawPath(
      p,
      Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(p.getBounds()),
    );
    _rim(p, 0.45);
  }

  /// Frosted panel: milky, with the colours behind it glowing through.
  void _glass(Path p, {Offset? blueAt, Offset? mintAt}) {
    final b = p.getBounds();
    c.drawPath(
      p.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x332A6BF0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEBFFFFFF), Color(0xF0B9D4FF)],
        ).createShader(b),
    );
    c.save();
    c.clipPath(p);
    void glow(Offset at, Color color) => c.drawCircle(at, 34, Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: 34)));
    if (blueAt != null) glow(blueAt, const Color(0xB03D86FF));
    if (mintAt != null) glow(mintAt, const Color(0xD04FE3B4));
    c.restore();
    _rim(p, 0.95);
  }

  /// Light along the top-left edge.
  void _rim(Path p, double alpha) {
    c.save();
    c.clipPath(p);
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: alpha), Colors.white.withValues(alpha: alpha * 0.25)],
        ).createShader(p.getBounds()),
    );
    c.restore();
  }

  void _stroke(Path p, Color color, double width) => c.drawPath(
    p,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  void _bar(double x, double y, double w, [Color color = _line, double h = 4.5]) => c.drawPath(_box(x, y - h / 2, w, h, h / 2.5), Paint()..color = color);

  void _dot(double x, double y, double r, Color color) => c.drawCircle(Offset(x, y), r, Paint()..color = color);
}
