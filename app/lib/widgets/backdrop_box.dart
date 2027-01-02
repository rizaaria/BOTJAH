import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'still_paint.dart';

/// Kotak berlatar panggung BOTJAH, lengkap dengan motifnya.
class BackdropBox extends StatelessWidget {
  const BackdropBox(this.b, {super.key, this.radius = 0, this.small = false, this.border, this.child});
  final Backdrop b;
  final double radius;
  final bool small;
  final BoxBorder? border;
  final Widget? child;

  /// Foto diberi lapisan tipis supaya tulisan di atasnya tetap terbaca.
  DecorationImage? get _photo => b.image == null
      ? null
      : DecorationImage(
          image: small ? ResizeImage(b.image!, width: 220) : b.image!,
          fit: BoxFit.cover,
          colorFilter: small ? null : ColorFilter.mode((b.dark ? Colors.black : Colors.white).withValues(alpha: .34), BlendMode.srcOver),
        );

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        clipBehavior: radius > 0 ? Clip.antiAlias : Clip.none,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [b.top, b.bottom]), image: _photo),
        foregroundDecoration: border == null ? null : BoxDecoration(borderRadius: BorderRadius.circular(radius), border: border),
        child: b.motif == Motif.polos
            ? child
            : small
                ? CustomPaint(painter: _MotifPainter(b, true), child: child)
                : Stack(children: [Positioned.fill(child: RepaintBoundary(child: StillPaint(margin: 0, painter: _MotifPainter(b, false)))), if (child != null) child!]),
      );
}

class _MotifPainter extends CustomPainter {
  _MotifPainter(this.b, this.small);
  final Backdrop b;
  final bool small;

  @override
  void paint(Canvas c, Size s) {
    final r = Random(7), k = small ? .5 : 1.0;
    final n = small ? 9 : (s.width * s.height / 5200).clamp(12, 90).round();
    for (var i = 0; i < n; i++) {
      // Sebaran merata: satu titik acak di tiap petak
      final cols = max(1, sqrt(n * s.width / s.height).round()), rows = (n / cols).ceil();
      final o = Offset((i % cols + .15 + r.nextDouble() * .7) * s.width / cols, (i ~/ cols + .15 + r.nextDouble() * .7) * s.height / rows);
      final z = (.6 + r.nextDouble() * .8) * k, p = Paint()..color = Colors.white.withValues(alpha: .3 + r.nextDouble() * .45);
      switch (b.motif) {
        case Motif.polos:
          return;
        case Motif.salju:
          c.drawCircle(o, 3.6 * z, p);
        case Motif.gelembung:
          c.drawCircle(o, 8 * z, Paint()..color = p.color.withValues(alpha: p.color.a * .3));
          c.drawCircle(o, 8 * z, p..style = PaintingStyle.stroke..strokeWidth = 1.4 * k);
          c.drawCircle(o + const Offset(-2.6, -2.6) * z, 1.6 * z, Paint()..color = Colors.white70);
        case Motif.bintang:
          final t = Path();
          for (var j = 0; j < 8; j++) {
            final a = j * pi / 4, d = (j.isEven ? 6.0 : 1.7) * z, q = o + Offset(sin(a), -cos(a)) * d;
            j == 0 ? t.moveTo(q.dx, q.dy) : t.lineTo(q.dx, q.dy);
          }
          c.drawPath(t..close(), p);
        case Motif.hati:
          final h = 7.0 * z;
          c.save();
          c.translate(o.dx, o.dy);
          c.rotate((r.nextDouble() - .5) * .7);
          c.drawPath(
              Path()
                ..moveTo(0, h)
                ..cubicTo(-h * 1.7, -h * .1, -h * .9, -h * 1.3, 0, -h * .4)
                ..cubicTo(h * .9, -h * 1.3, h * 1.7, -h * .1, 0, h),
              p);
          c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_MotifPainter o) => o.b != b || o.small != small;
}
