import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The pictures [CategoryIcon] can draw.
enum CategoryArt {
  operations,
  backend,
  web,
  code,
  mobile,
  security,
  sales,
  marketing,
  finance,
  people,
  health,
  education,
  support,
  work,
  cashier,
  coffee,
  food,
  chef,
  delivery,
  car,
  warehouse,
  cleaning,
  beauty,
  translate,
  chinese,
  headset,
  house,
  helmet,
  wrench,
  legal,
  factory,
  hotel,
  bell,
  casino,
  travel,
  media,
  design,
  quality,
  telecom,
  cart,
  calculator,
  idea,
  project,
  sprout,
  badge,
  more,
  clock,
  night,
  admin,
  bank,
}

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
          _glass(
            _box(9, y, 82, 27, 10),
            blueAt: Offset(50, y),
            mintAt: y > 50 ? const Offset(60, 88) : null,
          );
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
        _glass(
          _box(8, 26, 72, 62, 13),
          blueAt: const Offset(70, 34),
          mintAt: const Offset(14, 92),
        );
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
        _glass(
          _box(42, 44, 46, 38, 12),
          blueAt: const Offset(46, 52),
          mintAt: const Offset(86, 86),
        );
        _stroke(_tick(65, 63, 1), _green, 6.5);
      case CategoryArt.security:
        _solid(_shield(50, 8, 80, 86), _blue);
        _glass(
          _shield(50, 20, 56, 61),
          blueAt: const Offset(30, 24),
          mintAt: const Offset(60, 82),
        );
        _stroke(_tick(50, 48, 1.3), _green, 7.5);
      case CategoryArt.sales:
        _solid(_box(58, 12, 24, 70, 8), _blue);
        _solid(_box(33, 32, 24, 50, 8), _mint);
        _glass(
          _box(8, 46, 84, 44, 12),
          blueAt: const Offset(72, 50),
          mintAt: const Offset(42, 52),
        );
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
        _glass(
          _box(8, 36, 80, 54, 14),
          blueAt: const Offset(30, 42),
          mintAt: const Offset(78, 46),
        );
        _solid(_box(62, 53, 32, 21, 10), _blue);
        _dot(74, 63.5, 4.5, Colors.white);
        _bar(19, 78, 24);
      case CategoryArt.people:
        _solid(_oval(68, 27, 14), _mint);
        _solid(_body(68, 46, 46, 36), _mint);
        _solid(_oval(40, 31, 18), _blue);
        _glass(
          _body(40, 50, 66, 42),
          blueAt: const Offset(34, 54),
          mintAt: const Offset(72, 70),
        );
        _bar(29, 78, 22, _deep, 5);
      case CategoryArt.health:
        _stroke(_box(34, 11, 32, 30, 9), _deep, 8);
        _solid(_box(16, 24, 68, 40, 12), _blue);
        _glass(
          _box(8, 34, 84, 56, 15),
          blueAt: const Offset(50, 36),
          mintAt: const Offset(86, 92),
        );
        _solid(
          Path.combine(
            PathOperation.union,
            _box(44, 45, 12, 34, 4),
            _box(33, 56, 34, 12, 4),
          ),
          _mint,
        );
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
        _glass(
          _bubble(8, 30, 68, 48),
          blueAt: const Offset(66, 36),
          mintAt: const Offset(14, 84),
        );
        _dot(26, 54, 5, _deep);
        _dot(42, 54, 5, _deep);
        _dot(58, 54, 5, _green);
      case CategoryArt.work:
        _stroke(_box(34, 12, 32, 30, 9), _deep, 8);
        _solid(_box(16, 25, 68, 42, 12), _blue);
        _glass(
          _box(8, 36, 84, 54, 15),
          blueAt: const Offset(50, 38),
          mintAt: const Offset(14, 92),
        );
        _bar(16, 60, 68, _line, 3);
        _solid(_box(41, 52, 18, 17, 6), _mint);
      case CategoryArt.cashier:
        _solid(_box(18, 8, 46, 32, 8), _blue);
        _bar(27, 24, 26, Colors.white, 5);
        _glass(
          _box(8, 34, 84, 42, 13),
          blueAt: const Offset(40, 36),
          mintAt: const Offset(86, 74),
        );
        for (final y in [48.0, 61.0]) {
          for (final x in [22.0, 34.0, 46.0]) {
            _dot(x, y, 4, x == 46 && y > 50 ? _green : _deep);
          }
        }
        _solid(_box(60, 44, 24, 13, 5), _mint);
        _solid(_box(14, 78, 72, 14, 6), _blue);
        _dot(50, 85, 3, Colors.white);
      case CategoryArt.coffee:
        _stroke(
          Path()
            ..moveTo(56, 30)
            ..lineTo(66, 6),
          _green,
          6,
        );
        _glass(
          Path()
            ..moveTo(26, 34)
            ..lineTo(74, 34)
            ..lineTo(67, 89)
            ..quadraticBezierTo(66, 94, 61, 94)
            ..lineTo(39, 94)
            ..quadraticBezierTo(34, 94, 33, 89)
            ..close(),
          blueAt: const Offset(50, 40),
          mintAt: const Offset(62, 92),
        );
        _solid(_box(20, 24, 60, 13, 6.5), _blue);
        _bar(36, 54, 28);
        _dot(41, 79, 4.5, _deep);
        _dot(52, 84, 4.5, _deep);
        _dot(60, 76, 4.5, _deep);
      case CategoryArt.food:
        _solid(
          [
            _box(6, 12, 3.5, 24, 1.75),
            _box(11.25, 12, 3.5, 24, 1.75),
            _box(16.5, 12, 3.5, 24, 1.75),
            _box(6, 30, 14, 12, 5),
            _box(9.5, 38, 7, 52, 3.5),
          ].reduce((a, b) => Path.combine(PathOperation.union, a, b)),
          _blue,
        );
        _solid(
          Path.combine(
            PathOperation.union,
            _box(81, 48, 8, 42, 4),
            Path()
              ..moveTo(81, 52)
              ..lineTo(81, 22)
              ..quadraticBezierTo(81, 12, 88, 12)
              ..quadraticBezierTo(94, 32, 89, 52)
              ..close(),
          ),
          _mint,
        );
        _glass(
          _oval(50, 52, 26),
          blueAt: const Offset(38, 34),
          mintAt: const Offset(64, 76),
        );
        _stroke(_oval(50, 52, 16), _line, 3);
      case CategoryArt.chef:
        _solid(
          [
            _oval(30, 38, 18),
            _oval(70, 38, 18),
            _oval(50, 26, 22),
          ].reduce((a, b) => Path.combine(PathOperation.union, a, b)),
          _blue,
        );
        _glass(
          _box(24, 46, 52, 42, 11),
          blueAt: const Offset(50, 46),
          mintAt: const Offset(72, 88),
        );
        _bar(33, 66, 34, _line, 3);
        _bar(33, 76, 34, _green, 5);
      case CategoryArt.delivery:
        _solid(_box(6, 16, 56, 54, 9), _blue);
        _bar(16, 32, 28, Colors.white, 5);
        _bar(16, 44, 18, Colors.white, 5);
        _glass(
          Path()
            ..moveTo(58, 34)
            ..lineTo(78, 34)
            ..quadraticBezierTo(84, 34, 87, 40)
            ..lineTo(94, 55)
            ..lineTo(94, 70)
            ..quadraticBezierTo(94, 76, 88, 76)
            ..lineTo(58, 76)
            ..close(),
          blueAt: const Offset(60, 40),
          mintAt: const Offset(92, 76),
        );
        _solid(_box(64, 41, 15, 13, 4), _white);
        for (final x in [26.0, 74.0]) {
          _solid(_oval(x, 79, 10), _mint);
          _dot(x, 79, 4, Colors.white);
        }
      case CategoryArt.car:
        _solid(
          Path()
            ..moveTo(24, 46)
            ..lineTo(32, 22)
            ..quadraticBezierTo(34, 16, 41, 16)
            ..lineTo(59, 16)
            ..quadraticBezierTo(66, 16, 68, 22)
            ..lineTo(76, 46)
            ..close(),
          _blue,
        );
        _solid(
          Path()
            ..moveTo(33, 44)
            ..lineTo(39, 25)
            ..lineTo(48, 25)
            ..lineTo(48, 44)
            ..close(),
          _white,
        );
        _solid(
          Path()
            ..moveTo(52, 44)
            ..lineTo(52, 25)
            ..lineTo(61, 25)
            ..lineTo(67, 44)
            ..close(),
          _white,
        );
        _glass(
          _box(6, 42, 88, 30, 13),
          blueAt: const Offset(50, 42),
          mintAt: const Offset(12, 72),
        );
        _bar(80, 54, 9, _green, 6);
        _bar(11, 54, 9, _deep, 6);
        for (final x in [27.0, 73.0]) {
          _solid(_oval(x, 75, 11), _blue);
          _dot(x, 75, 4.5, Colors.white);
        }
      case CategoryArt.warehouse:
        _solid(_box(30, 8, 40, 38, 8), _mint);
        _bar(42, 16, 16, Colors.white, 5);
        _solid(_box(8, 48, 42, 42, 8), _blue);
        _bar(21, 56, 16, Colors.white, 5);
        _glass(
          _box(50, 48, 42, 42, 8),
          blueAt: const Offset(52, 52),
          mintAt: const Offset(72, 46),
        );
        _bar(63, 56, 16, _deep, 5);
      case CategoryArt.cleaning:
        _solid(_box(14, 11, 18, 9, 4.5), _blue);
        _solid(_box(28, 6, 44, 18, 7), _blue);
        _solid(_box(40, 22, 20, 12, 3), _mint);
        _glass(
          _box(26, 32, 48, 60, 14),
          blueAt: const Offset(50, 34),
          mintAt: const Offset(70, 90),
        );
        _bar(36, 56, 28);
        _bar(36, 66, 20);
        _dot(7, 8, 2.8, _green);
        _dot(5, 17, 2.8, _green);
        _dot(8, 26, 2.8, _green);
      case CategoryArt.beauty:
        _solid(
          Path()
            ..moveTo(36, 62)
            ..lineTo(84, 6)
            ..lineTo(47, 66)
            ..close(),
          _blue,
        );
        _solid(
          Path()
            ..moveTo(64, 62)
            ..lineTo(16, 6)
            ..lineTo(53, 66)
            ..close(),
          _mint,
        );
        for (final x in [30.0, 70.0]) {
          _glass(
            Path.combine(
              PathOperation.difference,
              _oval(x, 76, 16),
              _oval(x, 76, 7.5),
            ),
            blueAt: Offset(x, 64),
            mintAt: Offset(x + 6, 90),
          );
        }
        _dot(50, 45, 4.5, Colors.white);
      case CategoryArt.translate:
        _solid(_bubble(8, 8, 54, 42), _blue);
        _glyph('A', 35, 29, 26, Colors.white);
        _glass(
          _bubble(38, 40, 54, 42, right: true),
          blueAt: const Offset(42, 44),
          mintAt: const Offset(88, 84),
        );
        _glyph('文', 65, 61, 24, _deep);
      case CategoryArt.chinese:
        _solid(_oval(72, 26, 18), _mint);
        _glass(
          _box(8, 24, 70, 64, 16),
          blueAt: const Offset(70, 28),
          mintAt: const Offset(14, 86),
        );
        _glyph('中', 43, 56, 36, _deep);
      case CategoryArt.headset:
        _glass(
          _oval(50, 54, 22),
          blueAt: const Offset(40, 38),
          mintAt: const Offset(62, 74),
        );
        _dot(41, 54, 3.5, _deep);
        _dot(50, 54, 3.5, _deep);
        _dot(59, 54, 3.5, _green);
        _stroke(
          Path()..addArc(
            Rect.fromCircle(center: const Offset(50, 52), radius: 34),
            math.pi,
            math.pi,
          ),
          _deep,
          7,
        );
        _solid(_box(6, 44, 22, 36, 10), _blue);
        _solid(_box(72, 44, 22, 36, 10), _blue);
        _stroke(
          Path()
            ..moveTo(17, 80)
            ..quadraticBezierTo(18, 92, 38, 92),
          _green,
          5,
        );
        _solid(_box(36, 86, 18, 11, 5.5), _mint);
      case CategoryArt.house:
        _solid(_box(68, 12, 12, 26, 3), _blue);
        _solid(
          Path()
            ..moveTo(50, 8)
            ..lineTo(92, 44)
            ..quadraticBezierTo(95, 48, 90, 48)
            ..lineTo(10, 48)
            ..quadraticBezierTo(5, 48, 8, 44)
            ..close(),
          _blue,
        );
        _glass(
          _box(16, 44, 68, 48, 10),
          blueAt: const Offset(50, 46),
          mintAt: const Offset(78, 90),
        );
        _solid(_box(42, 62, 16, 30, 6), _mint);
        _solid(_box(24, 58, 12, 12, 3), _blue);
        _solid(_box(64, 58, 12, 12, 3), _blue);
      case CategoryArt.helmet:
        _solid(
          Path()
            ..moveTo(14, 64)
            ..cubicTo(14, 14, 86, 14, 86, 64)
            ..close(),
          _blue,
        );
        _solid(_box(43, 15, 14, 34, 7), _mint);
        _glass(
          _box(6, 60, 88, 20, 10),
          blueAt: const Offset(50, 60),
          mintAt: const Offset(88, 80),
        );
        _bar(20, 70, 60, _line, 3);
      case CategoryArt.wrench:
        _glass(
          _gear(34, 64, 26),
          blueAt: const Offset(20, 50),
          mintAt: const Offset(46, 86),
        );
        _solid(_oval(34, 64, 9), _mint);
        final wrench = Path.combine(
          PathOperation.difference,
          Path.combine(
            PathOperation.union,
            _oval(0, 0, 20),
            _box(-8, 0, 16, 74, 8),
          ),
          _box(-7.5, -24, 15, 22, 3),
        );
        _solid(
          wrench.transform(
            (Matrix4.translationValues(
              70,
              28,
              0,
            )..rotateZ(math.pi / 4)).storage,
          ),
          _blue,
        );
      case CategoryArt.legal:
        _solid(_box(45, 16, 10, 66, 4), _blue);
        _solid(_box(26, 80, 48, 12, 6), _blue);
        _bar(12, 24, 76, _deep, 6);
        _solid(_oval(50, 14, 7), _mint);
        for (final x in [22.0, 78.0]) {
          _stroke(
            Path()
              ..moveTo(x, 26)
              ..lineTo(x - 11, 54)
              ..moveTo(x, 26)
              ..lineTo(x + 11, 54),
            _line,
            2.5,
          );
          _glass(
            Path()
              ..moveTo(x - 17, 54)
              ..lineTo(x + 17, 54)
              ..quadraticBezierTo(x, 78, x - 17, 54)
              ..close(),
            blueAt: Offset(x, 52),
            mintAt: Offset(x, 70),
          );
        }
      case CategoryArt.factory:
        _solid(_box(66, 8, 14, 42, 4), _blue);
        _glass(
          Path()
            ..moveTo(8, 92)
            ..lineTo(8, 46)
            ..lineTo(32, 32)
            ..lineTo(32, 46)
            ..lineTo(56, 32)
            ..lineTo(56, 46)
            ..lineTo(92, 46)
            ..lineTo(92, 92)
            ..close(),
          blueAt: const Offset(72, 48),
          mintAt: const Offset(14, 90),
        );
        _solid(_box(17, 58, 14, 12, 3), _mint);
        _solid(_box(43, 58, 14, 12, 3), _mint);
        _solid(_box(69, 58, 14, 12, 3), _blue);
        _bar(17, 82, 66, _line, 3);
      case CategoryArt.hotel:
        _solid(_box(8, 22, 18, 66, 7), _blue);
        _solid(_box(84, 70, 8, 18, 3), _blue);
        _glass(
          _box(16, 50, 78, 26, 10),
          blueAt: const Offset(22, 52),
          mintAt: const Offset(88, 76),
        );
        _solid(_box(26, 38, 26, 16, 8), _mint);
        _bar(58, 63, 28, _line, 4);
      case CategoryArt.bell:
        _solid(_box(44, 14, 12, 9, 3), _mint);
        _solid(
          Path()
            ..moveTo(16, 68)
            ..cubicTo(16, 18, 84, 18, 84, 68)
            ..close(),
          _blue,
        );
        _stroke(
          Path()
            ..moveTo(28, 56)
            ..quadraticBezierTo(30, 42, 42, 36),
          Colors.white.withValues(alpha: 0.7),
          4,
        );
        _glass(
          _box(6, 64, 88, 22, 11),
          blueAt: const Offset(50, 64),
          mintAt: const Offset(88, 86),
        );
      case CategoryArt.casino:
        _solid(_box(44, 8, 46, 46, 11), _blue);
        _dot(56, 20, 4, Colors.white);
        _dot(78, 42, 4, Colors.white);
        _glass(
          _box(10, 36, 52, 52, 13),
          blueAt: const Offset(60, 40),
          mintAt: const Offset(14, 86),
        );
        for (final o in [
          const Offset(23, 49),
          const Offset(49, 49),
          const Offset(23, 75),
          const Offset(49, 75),
        ]) {
          _dot(o.dx, o.dy, 4.5, _deep);
        }
        _dot(36, 62, 4.5, _green);
      case CategoryArt.travel:
        _solid(_box(26, 8, 64, 40, 9), _blue);
        _bar(36, 22, 26, Colors.white, 5);
        _glass(
          Path.combine(
            PathOperation.difference,
            _box(8, 34, 84, 52, 10),
            Path.combine(
              PathOperation.union,
              _oval(8, 60, 8),
              _oval(92, 60, 8),
            ),
          ),
          blueAt: const Offset(72, 36),
          mintAt: const Offset(14, 84),
        );
        for (var y = 42.0; y <= 78; y += 8) {
          _dot(66, y, 1.9, _line);
        }
        _bar(20, 50, 34, _deep, 6);
        _bar(20, 62, 26);
        _bar(20, 72, 18);
        _solid(_box(73, 52, 10, 16, 5), _mint);
      case CategoryArt.media:
        _solid(_box(10, 14, 80, 20, 6), _blue);
        for (final x in [24.0, 44.0, 64.0]) {
          c.drawPath(
            Path()
              ..moveTo(x, 14)
              ..lineTo(x + 10, 14)
              ..lineTo(x + 4, 34)
              ..lineTo(x - 6, 34)
              ..close(),
            Paint()..color = Colors.white.withValues(alpha: 0.85),
          );
        }
        _glass(
          _box(10, 38, 80, 52, 12),
          blueAt: const Offset(50, 40),
          mintAt: const Offset(86, 88),
        );
        _solid(
          Path()
            ..moveTo(42, 50)
            ..lineTo(64, 64)
            ..lineTo(42, 78)
            ..close(),
          _mint,
        );
      case CategoryArt.design:
        _solid(_box(68, 6, 12, 38, 6), _blue);
        _solid(
          Path()
            ..moveTo(68, 42)
            ..lineTo(80, 42)
            ..lineTo(74, 58)
            ..close(),
          _mint,
        );
        _glass(
          Path.combine(
            PathOperation.difference,
            _box(8, 34, 76, 56, 28),
            _oval(62, 72, 7),
          ),
          blueAt: const Offset(20, 40),
          mintAt: const Offset(74, 88),
        );
        _dot(24, 54, 6, _deep);
        _dot(42, 48, 6, _green);
        _dot(28, 72, 6, const Color(0xFF5B9BFF));
      case CategoryArt.quality:
        _solid(
          _box(-6, 0, 12, 36, 6).transform(
            (Matrix4.translationValues(
              64,
              64,
              0,
            )..rotateZ(-math.pi / 4)).storage,
          ),
          _blue,
        );
        _glass(
          _oval(42, 42, 32),
          blueAt: const Offset(28, 22),
          mintAt: const Offset(56, 66),
        );
        _stroke(_oval(42, 42, 32), _deep, 4);
        _stroke(_tick(42, 42, 1.2), _green, 7);
      case CategoryArt.telecom:
        _solid(
          Path()
            ..moveTo(50, 32)
            ..lineTo(68, 92)
            ..lineTo(32, 92)
            ..close(),
          _blue,
        );
        _glass(
          _oval(50, 30, 12),
          blueAt: const Offset(50, 22),
          mintAt: const Offset(58, 40),
        );
        final near = Rect.fromCircle(center: const Offset(50, 30), radius: 24);
        final far = Rect.fromCircle(center: const Offset(50, 30), radius: 38);
        _stroke(Path()..addArc(near, math.pi * 0.75, math.pi * 0.5), _deep, 5);
        _stroke(
          Path()..addArc(near, -math.pi * 0.25, math.pi * 0.5),
          _green,
          5,
        );
        _stroke(Path()..addArc(far, math.pi * 0.78, math.pi * 0.44), _line, 5);
        _stroke(Path()..addArc(far, -math.pi * 0.22, math.pi * 0.44), _line, 5);
      case CategoryArt.cart:
        _solid(_box(32, 12, 20, 24, 5), _blue);
        _solid(_box(56, 6, 16, 30, 5), _mint);
        _glass(
          Path()
            ..moveTo(20, 26)
            ..lineTo(92, 26)
            ..lineTo(84, 60)
            ..quadraticBezierTo(83, 64, 78, 64)
            ..lineTo(28, 64)
            ..close(),
          blueAt: const Offset(84, 30),
          mintAt: const Offset(30, 60),
        );
        _stroke(
          Path()
            ..moveTo(6, 16)
            ..lineTo(18, 16)
            ..lineTo(28, 72)
            ..lineTo(82, 72),
          _deep,
          6,
        );
        _solid(_oval(36, 85, 7), _blue);
        _solid(_oval(74, 85, 7), _blue);
      case CategoryArt.calculator:
        _solid(_box(52, 6, 36, 52, 8), _mint);
        _bar(60, 18, 20, Colors.white, 4);
        _bar(60, 28, 14, Colors.white, 4);
        _glass(
          _box(10, 20, 60, 72, 13),
          blueAt: const Offset(66, 24),
          mintAt: const Offset(14, 90),
        );
        _solid(_box(18, 28, 44, 16, 5), _blue);
        for (final y in [56.0, 68.0, 80.0]) {
          for (final x in [24.0, 40.0, 56.0]) {
            _dot(x, y, 4.5, x == 56 && y == 80 ? _green : _line);
          }
        }
      case CategoryArt.idea:
        _solid(_oval(50, 38, 20), _mint);
        _glass(
          Path.combine(
            PathOperation.union,
            _oval(50, 38, 28),
            _box(36, 50, 28, 22, 6),
          ),
          blueAt: const Offset(40, 20),
          mintAt: const Offset(60, 60),
        );
        _stroke(
          Path()
            ..moveTo(42, 52)
            ..lineTo(46, 40)
            ..lineTo(50, 48)
            ..lineTo(54, 40)
            ..lineTo(58, 52),
          _deep,
          4,
        );
        _solid(_box(36, 72, 28, 8, 4), _blue);
        _solid(_box(39, 82, 22, 9, 4.5), _blue);
        for (final ray in [
          [8.0, 38.0, 15.0, 38.0],
          [85.0, 38.0, 92.0, 38.0],
          [16.0, 10.0, 21.0, 15.0],
          [84.0, 10.0, 79.0, 15.0],
        ]) {
          _stroke(
            Path()
              ..moveTo(ray[0], ray[1])
              ..lineTo(ray[2], ray[3]),
            _green,
            4,
          );
        }
      case CategoryArt.project:
        _solid(_box(16, 10, 72, 82, 12), _blue);
        _solid(_box(38, 4, 28, 14, 6), _mint);
        _glass(
          _box(8, 24, 76, 68, 12),
          blueAt: const Offset(80, 28),
          mintAt: const Offset(14, 90),
        );
        _bar(18, 40, 30, _deep, 7);
        _bar(30, 54, 34, _green, 7);
        _bar(44, 68, 28, _deep, 7);
        _bar(20, 80, 22, _line, 5);
      case CategoryArt.sprout:
        _solid(
          Path()
            ..moveTo(48, 46)
            ..quadraticBezierTo(10, 46, 10, 14)
            ..quadraticBezierTo(46, 12, 48, 46)
            ..close(),
          _mint,
        );
        _solid(
          Path()
            ..moveTo(52, 40)
            ..quadraticBezierTo(90, 40, 90, 8)
            ..quadraticBezierTo(52, 8, 52, 40)
            ..close(),
          _blue,
        );
        _stroke(
          Path()
            ..moveTo(50, 62)
            ..lineTo(50, 40),
          _green,
          5,
        );
        _glass(
          Path()
            ..moveTo(22, 58)
            ..lineTo(78, 58)
            ..lineTo(71, 92)
            ..lineTo(29, 92)
            ..close(),
          blueAt: const Offset(50, 60),
          mintAt: const Offset(70, 92),
        );
        _solid(_box(16, 52, 68, 12, 6), _blue);
      case CategoryArt.badge:
        _stroke(
          Path()
            ..moveTo(36, 4)
            ..lineTo(50, 22)
            ..lineTo(64, 4),
          _deep,
          5,
        );
        _glass(
          _box(10, 24, 80, 64, 13),
          blueAt: const Offset(30, 40),
          mintAt: const Offset(86, 86),
        );
        _solid(_box(42, 17, 16, 12, 4), _mint);
        _solid(_oval(31, 48, 9), _blue);
        _solid(_body(31, 59, 24, 17), _blue);
        _bar(52, 46, 28, _deep, 6);
        _bar(52, 58, 22);
        _bar(52, 68, 16);
      case CategoryArt.clock:
        _solid(_oval(64, 34, 28), _blue);
        _glass(
          _oval(44, 56, 36),
          blueAt: const Offset(66, 30),
          mintAt: const Offset(24, 84),
        );
        for (final o in [
          const Offset(44, 26),
          const Offset(74, 56),
          const Offset(44, 86),
          const Offset(14, 56),
        ]) {
          _dot(o.dx, o.dy, 2.6, _line);
        }
        _stroke(
          Path()
            ..moveTo(44, 34)
            ..lineTo(44, 56)
            ..lineTo(60, 64),
          _deep,
          6,
        );
        _dot(44, 56, 4, _green);
      case CategoryArt.night:
        _solid(
          Path.combine(
            PathOperation.difference,
            _oval(42, 46, 34),
            _oval(62, 34, 30),
          ),
          _blue,
        );
        _glass(
          [
            _oval(46, 74, 13),
            _oval(66, 66, 17),
            _box(30, 72, 62, 20, 10),
          ].reduce((a, b) => Path.combine(PathOperation.union, a, b)),
          blueAt: const Offset(40, 70),
          mintAt: const Offset(88, 90),
        );
        _dot(78, 14, 3.5, _green);
        _dot(90, 28, 2.5, _line);
        _dot(66, 8, 2.5, _line);
      case CategoryArt.admin:
        _solid(
          Path()
            ..moveTo(8, 60)
            ..lineTo(8, 20)
            ..quadraticBezierTo(8, 12, 16, 12)
            ..lineTo(36, 12)
            ..lineTo(44, 22)
            ..lineTo(84, 22)
            ..quadraticBezierTo(92, 22, 92, 30)
            ..lineTo(92, 60)
            ..close(),
          _blue,
        );
        _solid(_box(18, 28, 60, 30, 5), _white);
        _glass(
          _box(8, 38, 84, 52, 12),
          blueAt: const Offset(50, 40),
          mintAt: const Offset(88, 88),
        );
        _bar(20, 74, 30, _deep, 6);
        _solid(_box(64, 66, 18, 14, 5), _mint);
      case CategoryArt.more:
        _solid(_box(10, 10, 36, 36, 11), _blue);
        _solid(_box(54, 54, 36, 36, 11), _mint);
        _glass(
          _box(54, 10, 36, 36, 11),
          blueAt: const Offset(54, 30),
          mintAt: const Offset(80, 50),
        );
        _glass(
          _box(10, 54, 36, 36, 11),
          blueAt: const Offset(30, 50),
          mintAt: const Offset(50, 80),
        );
      case CategoryArt.bank:
        _glass(
          _box(10, 34, 80, 46, 6),
          blueAt: const Offset(50, 36),
          mintAt: const Offset(14, 80),
        );
        for (final x in [18.0, 36.0, 54.0, 72.0]) {
          _solid(_box(x, 40, 10, 36, 3), _blue);
        }
        _solid(
          Path()
            ..moveTo(50, 6)
            ..lineTo(92, 30)
            ..quadraticBezierTo(94, 35, 89, 35)
            ..lineTo(11, 35)
            ..quadraticBezierTo(6, 35, 8, 30)
            ..close(),
          _blue,
        );
        _dot(50, 24, 4, Colors.white);
        _solid(_box(6, 80, 88, 12, 6), _mint);
    }
    c.restore();
  }

  Path _box(double x, double y, double w, double h, double r) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
    );

  Path _oval(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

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
    ..cubicTo(
      x - w * 0.26,
      y + h * 0.9,
      x - w / 2,
      y + h * 0.74,
      x - w / 2,
      y + h * 0.45,
    )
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
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(p.getBounds()),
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
    void glow(Offset at, Color color) => c.drawCircle(
      at,
      34,
      Paint()
        ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: at, radius: 34)),
    );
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
          colors: [
            Colors.white.withValues(alpha: alpha),
            Colors.white.withValues(alpha: alpha * 0.25),
          ],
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

  void _bar(
    double x,
    double y,
    double w, [
    Color color = _line,
    double h = 4.5,
  ]) => c.drawPath(_box(x, y - h / 2, w, h, h / 2.5), Paint()..color = color);

  void _dot(double x, double y, double r, Color color) =>
      c.drawCircle(Offset(x, y), r, Paint()..color = color);

  /// A letter or character, centred on [x], [y].
  void _glyph(String text, double x, double y, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          height: 1,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(c, Offset(x - painter.width / 2, y - painter.height / 2));
  }
}
