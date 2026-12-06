import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Simple vector glyphs drawn in code (BRAND.md: bun, cup, cookie, wheat sprig).
enum GlyphKind { bun, cup, cookie, wheat }

class Glyph extends StatelessWidget {
  const Glyph(this.kind, {super.key, this.size = 24, this.color = Brand.primary});
  final GlyphKind kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: Size.square(size), painter: _GlyphPainter(kind, color)),
      );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.kind, this.color);
  final GlyphKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.09
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    switch (kind) {
      case GlyphKind.bun:
        final c = size.center(Offset.zero);
        final r = s / 2 - stroke.strokeWidth / 2;
        canvas.drawCircle(c, r, stroke);
        final path = Path();
        const turns = 2.2;
        for (var i = 0; i <= 80; i++) {
          final t = i / 80;
          final a = t * turns * 2 * math.pi;
          final rad = r * 0.78 * t;
          final p = c + Offset(math.cos(a) * rad, math.sin(a) * rad);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, stroke);
      case GlyphKind.cup:
        final body = RRect.fromRectAndCorners(
          Rect.fromLTWH(s * 0.16, s * 0.4, s * 0.52, s * 0.42),
          bottomLeft: Radius.circular(s * 0.2),
          bottomRight: Radius.circular(s * 0.2),
          topLeft: Radius.circular(s * 0.04),
          topRight: Radius.circular(s * 0.04),
        );
        canvas.drawRRect(body, stroke);
        canvas.drawArc(Rect.fromLTWH(s * 0.52, s * 0.46, s * 0.3, s * 0.26), -math.pi / 2, math.pi, false, stroke);
        for (final x in [0.3, 0.5]) {
          final steam = Path()
            ..moveTo(s * x, s * 0.3)
            ..quadraticBezierTo(s * (x + 0.07), s * 0.22, s * x, s * 0.14);
          canvas.drawPath(steam, stroke);
        }
        canvas.drawLine(Offset(s * 0.1, s * 0.9), Offset(s * 0.74, s * 0.9), stroke);
      case GlyphKind.cookie:
        final c = size.center(Offset.zero);
        canvas.drawCircle(c, s / 2 - stroke.strokeWidth / 2, stroke);
        for (final o in const [Offset(-0.18, -0.16), Offset(0.14, -0.2), Offset(0.2, 0.08), Offset(-0.06, 0.2), Offset(-0.24, 0.1)]) {
          canvas.drawCircle(c + Offset(o.dx * s, o.dy * s), s * 0.055, fill);
        }
      case GlyphKind.wheat:
        canvas.drawLine(Offset(s * 0.5, s * 0.95), Offset(s * 0.5, s * 0.22), stroke);
        for (var i = 0; i < 4; i++) {
          final y = s * (0.62 - i * 0.15);
          for (final dir in [-1.0, 1.0]) {
            final leaf = Path()
              ..moveTo(s * 0.5, y + s * 0.07)
              ..quadraticBezierTo(s * (0.5 + dir * 0.2), y + s * 0.03, s * (0.5 + dir * 0.24), y - s * 0.12)
              ..quadraticBezierTo(s * (0.5 + dir * 0.06), y - s * 0.06, s * 0.5, y + s * 0.07);
            canvas.drawPath(leaf, fill);
          }
        }
        canvas.drawOval(Rect.fromCenter(center: Offset(s * 0.5, s * 0.14), width: s * 0.12, height: s * 0.2), fill);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.kind != kind || old.color != color;
}

/// Flat colour tile with a glyph, standing in for the bundled special images.
class SpecialArt extends StatelessWidget {
  const SpecialArt({super.key, required this.imagePath, this.height = 96, this.borderRadius = BorderRadius.zero});
  final String? imagePath;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final p = imagePath ?? '';
    final (bg, fg, kind) = p.contains('coffee')
        ? (Brand.sageSoft, Brand.sage, GlyphKind.cup)
        : p.contains('cookie')
            ? (Brand.surfaceAlt, Brand.primary, GlyphKind.cookie)
            : p.contains('brunch')
                ? (Brand.accent, Brand.ink, GlyphKind.wheat)
                : (Brand.accentSoft, Brand.primary, GlyphKind.bun);
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(child: ColoredBox(color: bg)),
            Positioned(
              right: -height * 0.18,
              top: -height * 0.28,
              child: Container(
                width: height * 0.9,
                height: height * 0.9,
                decoration: BoxDecoration(shape: BoxShape.circle, color: fg.withValues(alpha: 0.08)),
              ),
            ),
            Positioned(
              left: -height * 0.1,
              bottom: -height * 0.34,
              child: Container(
                width: height * 0.7,
                height: height * 0.7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: fg.withValues(alpha: 0.06)),
              ),
            ),
            Glyph(kind, size: height * 0.5, color: fg),
          ],
        ),
      ),
    );
  }
}
