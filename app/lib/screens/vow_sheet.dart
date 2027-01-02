import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../lang.dart';
import '../services/botjah_link.dart';
import '../services/social.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Janji dua telinga: mengajak atau menerima pasangan dengan menahan kedua telinga BOTJAH 3 detik.
/// Tanpa alat (atau firmware lama), telinganya ditahan di layar ini.
Future<void> showVow(BuildContext context, Friend f) async {
  final s = context.read<Social>(), link = context.read<BotjahLink>();
  final p = s.partner;
  if (p != null) return toast(context, tr('Kamu masih berpasangan dengan ${p.name}.', 'You are still partners with ${p.name}.'));
  final asked = f.couple == CoupleState.asked, real = !link.demo && link.canVow;
  link.vowFor = f.id;
  if (real) link.vow(asked ? 1 : 0, f.name);
  final done = await showModalBottomSheet<bool>(context: context, showDragHandle: true, isScrollControlled: true, useSafeArea: true, builder: (_) => _VowSheet(f, asked: asked, real: real));
  if (done != true && real) link.vow(2);
  if (done != true && !asked) link.vowFor = null;
  if (done == true && !asked && context.mounted && f.couple == CoupleState.asking) {
    toast(context, tr('Ajakan dikirim ke ${f.name}. Berlaku setelah dia menerima.', 'Invitation sent to ${f.name}. It starts once they accept.'), icon: Icons.favorite_rounded);
  }
}

class _VowSheet extends StatefulWidget {
  final Friend f;
  final bool asked, real;
  const _VowSheet(this.f, {required this.asked, required this.real});
  @override
  State<_VowSheet> createState() => _VowSheetState();
}

class _VowSheetState extends State<_VowSheet> with SingleTickerProviderStateMixin {
  static const hold = Duration(seconds: 3);
  late final _c = AnimationController(vsync: this, duration: hold, reverseDuration: const Duration(milliseconds: 400))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
  late final _social = context.read<Social>();
  final _down = <int, bool>{}; // jari -> telinga kiri
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _social.addListener(_changed);
  }

  @override
  void dispose() {
    _social.removeListener(_changed);
    _c.dispose();
    super.dispose();
  }

  void _finish() {
    HapticFeedback.heavyImpact();
    context.read<BotjahLink>().onVow?.call();
  }

  /// Terkirim atau diterima, dari sini maupun dari telinga alat. Juga menutup bila ajakannya dibatalkan.
  void _changed() {
    if (_closed || !mounted) return;
    final now = widget.f.couple, start = widget.asked ? CoupleState.asked : CoupleState.none;
    if (now == start && _social.friends.contains(widget.f)) return;
    _closed = true;
    Navigator.pop(context, now != CoupleState.none);
  }

  void _touch(int finger, bool? left) {
    left == null ? _down.remove(finger) : _down[finger] = left;
    final both = _down.containsValue(true) && _down.containsValue(false);
    if (both && !_c.isAnimating) HapticFeedback.lightImpact();
    both ? _c.forward() : _c.reverse();
    setState(() {});
  }

  Widget _ear(bool left) => Expanded(
        child: Listener(
          key: ValueKey(left ? 'telinga-kiri' : 'telinga-kanan'),
          onPointerDown: (e) => _touch(e.pointer, left),
          onPointerUp: (e) => _touch(e.pointer, null),
          onPointerCancel: (e) => _touch(e.pointer, null),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 92,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _down.containsValue(left) ? AppColors.pink : AppColors.pinkBg, borderRadius: BorderRadius.vertical(top: Radius.circular(left ? 46 : 46), bottom: const Radius.circular(18))),
            child: Text(left ? tr('Telinga kiri', 'Left ear') : tr('Telinga kanan', 'Right ear'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _down.containsValue(left) ? Colors.white : AppColors.pink)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.asked ? tr('${f.name} ingin jadi pasanganmu', '${f.name} wants to be your partner') : tr('Ajak ${f.name} jadi pasangan', 'Ask ${f.name} to be your partner'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(
            widget.real ? tr('Tahan kedua telinga BOTJAH-mu bersamaan selama 3 detik.', 'Hold both of BOTJAH\'s ears together for 3 seconds.') : tr('Tahan kedua telinga di bawah bersamaan selama 3 detik.', 'Hold both ears below together for 3 seconds.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.ink2),
          ),
          const SizedBox(height: 14),
          Center(child: RepaintBoundary(child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(size: const Size.square(150), painter: _Hearts(_c.value))))),
          const SizedBox(height: 14),
          if (!widget.real) Row(children: [_ear(true), const SizedBox(width: 14), _ear(false)]),
          const SizedBox(height: 6),
          TextButton(onPressed: _finish, child: Text(widget.asked ? tr('Terima tanpa menahan telinga', 'Accept without holding') : tr('Kirim tanpa menahan telinga', 'Send without holding'))),
        ]),
      ),
    );
  }
}

/// Sama dengan Screens::vow di firmware: dua busur bertemu di atas, dua hati menyatu.
class _Hearts extends CustomPainter {
  final double p;
  _Hearts(this.p);

  static Path _heart(Offset c, double r) {
    final x = c.dx, y = c.dy;
    return Path()
      ..moveTo(x, y + r)
      ..cubicTo(x - r * 1.9, y - r * .2, x - r * .95, y - r * 1.5, x, y - r * .45)
      ..cubicTo(x + r * .95, y - r * 1.5, x + r * 1.9, y - r * .2, x, y + r)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width / 2 - 6, box = Rect.fromCircle(center: c, radius: r);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, pen..color = AppColors.pinkBg);
    if (p > 0) {
      pen.color = AppColors.pink;
      canvas.drawArc(box, pi / 2, pi * p, false, pen);
      canvas.drawArc(box, pi / 2, -pi * p, false, pen);
    }
    if (p >= 1) return canvas.drawPath(_heart(c, 34), Paint()..color = AppColors.pink);
    final d = 14 + 22 * (1 - p), h = 15 + 8 * p;
    canvas.drawPath(_heart(c.translate(-d, 0), h), Paint()..color = const Color(0xFFFF8FB0));
    canvas.drawPath(_heart(c.translate(d, 0), h), Paint()..color = AppColors.pink);
  }

  @override
  bool shouldRepaint(_Hearts o) => o.p != p;
}
