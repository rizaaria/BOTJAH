import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/botjah_device.dart';
import '../services/performa.dart';
import '../lang.dart';

/// Wajah kucing 240x240 seperti di LCD bulat. Gambar dan koordinatnya sama
/// dengan Ekspresi/lcd_kucing/gen_ekspresi.py, ditambah animasi.
class CatFace extends StatefulWidget {
  final MoodType mood;
  final double size;
  const CatFace({super.key, required this.mood, required this.size});

  @override
  State<CatFace> createState() => _CatFaceState();
}

class _CatFaceState extends State<CatFace> with WidgetsBindingObserver {
  /// Detik, 0 sampai 60 lalu berulang. Memakai timer, bukan ticker: ticker membuat HP
  /// menggambar ulang seluruh layar 60-120 kali per detik walau wajahnya hampir diam.
  final _clock = ValueNotifier(0.0);
  ValueListenable<TickerModeData>? _mode;
  Timer? _timer;
  bool _shown = true, _still = false;

  double _start = 0; // detik saat ekspresi ini mulai

  static const _calm = {MoodType.idle, MoodType.happy, MoodType.sleepy, MoodType.sleeping, MoodType.annoyed, MoodType.confused, MoodType.shy, MoodType.hungry, MoodType.thirsty, MoodType.sad, MoodType.surprised};

  /// Jeda gambar berikutnya: pelan saat tenang, rapat saat berkedip atau bergerak lincah.
  Duration get _step {
    final t = _clock.value % 4, blink = t > 3.3 && t < 3.95, calm = _calm.contains(widget.mood) && !blink;
    return Duration(milliseconds: Performa.light ? (calm ? 125 : 50) : (calm ? 66 : 33));
  }

  void _run() {
    final on = _shown && !_still && (_mode?.value.enabled ?? true);
    if (!on) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      final d = _step;
      _timer = Timer(d, () {
        _timer = null;
        _clock.value = (_clock.value + d.inMilliseconds / 1000) % 60;
        _run();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final s = WidgetsBinding.instance.lifecycleState;
    _shown = s == null || s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _mode?.removeListener(_run);
    _mode = TickerMode.getValuesNotifier(context)..addListener(_run);
    _run();
  }

  /// Timer tidak ikut berhenti saat aplikasi ditutup, jadi dihentikan di sini.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _shown = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _run();
  }

  @override
  void didUpdateWidget(CatFace old) {
    super.didUpdateWidget(old);
    if (old.mood == widget.mood) return;
    _start = _clock.value;
    _timer?.cancel();
    _timer = null;
    _run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mode?.removeListener(_run);
    _timer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('Wajah BOTJAH: ${widget.mood.name}', 'BOTJAH\'s face: ${BotjahDevice.moodName(widget.mood)}'),
      child: RepaintBoundary(
        child: CustomPaint(size: Size.square(widget.size), painter: CatFacePainter(widget.mood, _still ? null : _clock, _start)),
      ),
    );
  }
}

const _yellow = Color(0xFFFFDD1C);
const _grey = Color(0xFF4A4A50);
const _dark = Color(0xFF060608);
const _white = Color(0xFFFFFFFF);
const _pink = Color(0xFFFF4F7B);
const _pinkSoft = Color(0xFFFF8FB0);
const _throat = Color(0xFF8A2348);
const _red = Color(0xFFFF2E3A);
const _blue = Color(0xFF6CC8FF);

final _tok = RegExp(r'[MLHVQCTZhlz]|-?\d*\.?\d+');

final _paths = <String, Path>{};

/// Path yang sudah pernah dibaca dipakai lagi; jangan diubah oleh pemakainya.
Path svgPath(String d) {
  if (_paths.length > 400) _paths.clear(); // bentuk yang ikut bergerak membuat isi baru terus
  return _paths[d] ??= _parse(d);
}

/// Pembaca path SVG kecil: hanya perintah yang dipakai gambar di file ini.
Path _parse(String d) {
  final t = _tok.allMatches(d).map((m) => m[0]!).toList();
  final p = Path();
  var i = 0, x = 0.0, y = 0.0, qx = 0.0, qy = 0.0, sx = 0.0, sy = 0.0, cmd = 'M';
  double n() => double.parse(t[i++]);
  while (i < t.length) {
    final c = t[i].codeUnitAt(0);
    if (c >= 65 && c <= 122) cmd = t[i++];
    switch (cmd) {
      case 'M':
        p.moveTo(x = sx = n(), y = sy = n());
        cmd = 'L';
      case 'L':
        p.lineTo(x = n(), y = n());
      case 'l':
        p.lineTo(x += n(), y += n());
      case 'H':
        p.lineTo(x = n(), y);
      case 'h':
        p.lineTo(x += n(), y);
      case 'V':
        p.lineTo(x, y = n());
      case 'Q':
        p.quadraticBezierTo(qx = n(), qy = n(), x = n(), y = n());
        continue;
      case 'T':
        qx = 2 * x - qx;
        qy = 2 * y - qy;
        p.quadraticBezierTo(qx, qy, x = n(), y = n());
        continue;
      case 'C':
        p.cubicTo(n(), n(), n(), n(), x = n(), y = n());
      case 'Z' || 'z':
        p.close();
        x = sx;
        y = sy;
    }
    qx = x;
    qy = y;
  }
  return p;
}

class CatFacePainter extends CustomPainter {
  final MoodType mood;
  final ValueListenable<double>? anim; // detik, null = diam
  final double start;
  CatFacePainter(this.mood, [this.anim, this.start = 0]) : super(repaint: anim);

  static const _l = 70.0, _r = 170.0, _ey = 102.0;

  late Canvas _k;
  double _t = 0;
  double _open = 1; // 1 = mata terbuka, 0 = berkedip

  Paint _fill(Color c) => Paint()..color = c;
  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Rect _oval(double x, double y, double rx, double ry) =>
      Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry);
  void _el(double x, double y, double rx, double ry, Color c, {Color? stroke, double w = 0}) {
    _k.drawOval(_oval(x, y, rx, ry), _fill(c));
    if (stroke != null) _k.drawOval(_oval(x, y, rx, ry), _line(stroke, w));
  }

  void _s(String d, {Color c = _white, double w = 4}) => _k.drawPath(svgPath(d), _line(c, w));
  void _f(String d, Color c, {Color? stroke, double w = 0}) {
    final p = svgPath(d);
    _k.drawPath(p, _fill(c));
    if (stroke != null) _k.drawPath(p, _line(stroke, w));
  }

  /// Gambar dengan geseran, untuk ikon yang mengambang.
  void _at(double dx, double dy, void Function() draw, {double scale = 1, double cx = 0, double cy = 0}) {
    _k.save();
    _k.translate(dx + cx, dy + cy);
    _k.scale(scale);
    _k.translate(-cx, -cy);
    draw();
    _k.restore();
  }

  double _wave(double hz, [double phase = 0]) => math.sin((_t * hz + phase) * 2 * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    _k = canvas;
    _t = anim?.value ?? 0;
    // kedip tiap 4 detik, tiap kedip ketiga dobel
    final b = _t % 4, dbl = (_t ~/ 4) % 3 == 2;
    double blink(double at) => (1 - ((b - at).abs() / .09)).clamp(0.0, 1.0);
    _open = anim == null ? 1 : 1 - math.max(blink(3.5), dbl ? blink(3.8) : 0);

    canvas.save();
    canvas.clipPath(Path()..addOval(Offset.zero & size));
    canvas.scale(size.width / 240);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 240, 240), _fill(const Color(0xFF000000)));
    canvas.translate(0, 7 + _wave(.25) * 1.2);
    _draw();
    canvas.restore();
  }

  // ── Bagian wajah ────────────────────────────────────────────
  void _eye(double cx,
      {double cy = _ey, double rx = 33, double ry = 35, double dx = 0, double dy = 0, double p = 1, List<double>? lid, double? cheek, bool spiral = false}) {
    _k.save();
    _k.translate(0, cy);
    _k.scale(1, math.max(.06, _open));
    _k.translate(0, -cy);
    _k.save();
    _k.clipPath(Path()..addOval(_oval(cx, cy, rx, ry)));
    _el(cx, cy, rx, ry, _yellow);
    if (spiral) {
      final s = cx < 120 ? 1 : -1, path = Path();
      for (var k = 0; k < 90; k++) {
        final a = k * .2, r = 1 + k * .29, q = a - s * _t * 5 * s;
        final o = Offset(cx + s * r * math.cos(q), cy + r * math.sin(q));
        k == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      _k.drawPath(path, _line(_dark, 4));
    } else {
      final px = cx + dx, py = cy + dy;
      _el(px, py, 27 * p, 30 * p, _grey);
      _el(px, py + 1, 23 * p, 26.5 * p, _dark);
      _el(px - 8 * p, py - 11 * p, 8.5 * p, 9.5 * p, _white);
      _el(px + 9 * p, py + 11 * p, 4 * p, 4.4 * p, _white);
    }
    _k.restore();
    _k.drawOval(_oval(cx, cy, rx, ry), _line(_white, 3.5));
    final a = cx - rx - 6, b = cx + rx + 6;
    double half(double y) => rx * math.sqrt(math.max(.05, 1 - math.pow((y - cy) / ry, 2)));
    if (lid != null) {
      final m = (lid[0] + lid[1]) / 2 - 5;
      _f('M$a ${cy - ry - 8}H${b}V${lid[1]}Q$cx $m $a ${lid[0]}Z', const Color(0xFF000000));
      _s('M${cx - half(lid[0]) - 1} ${lid[0]}Q$cx $m ${cx + half(lid[1]) + 1} ${lid[1]}', w: 5);
    }
    if (cheek != null) {
      final h = half(cheek);
      _f('M$a ${cy + ry + 8}H${b}V${cheek + 2}Q$cx ${cheek - 14} $a ${cheek + 2}Z', const Color(0xFF000000));
      _s('M${cx - h} ${cheek}Q$cx ${cheek - 14} ${cx + h} $cheek');
    }
    _k.restore();
  }

  void _eyes({double cy = _ey, double rx = 33, double ry = 35, double dx = 0, double dy = 0, double p = 1, List<double>? lid, double? cheek, bool cross = false, bool spiral = false, bool look = false}) {
    // lirikan pelan saat santai
    final g = look && anim != null ? (_t % 11 > 6 && _t % 11 < 8 ? (_t ~/ 11).isEven ? 5.0 : -5.0 : 0.0) : 0.0;
    _eye(_l, cy: cy, rx: rx, ry: ry, dx: dx + g, dy: dy, p: p, lid: lid, cheek: cheek, spiral: spiral);
    _eye(_r, cy: cy, rx: rx, ry: ry, dx: (cross ? -dx : dx) + g, dy: dy, p: p, lid: lid == null ? null : [lid[1], lid[0]], cheek: cheek, spiral: spiral);
  }

  void _nose({double y = 139}) => _f(
      'M111 ${y - 5}Q120 ${y - 10} 129 ${y - 5}Q130 ${y + 1} 120 ${y + 7}Q110 ${y + 1} 111 ${y - 5}Z', _pink,
      stroke: _white, w: 1.5);

  void _omega({double w = 15, double h = 11}) {
    const y = 148.0;
    _s('M${120 - 2 * w} ${y + 1}Q${120 - 1.6 * w} ${y + h + 5} ${120 - w} ${y + h + 1}Q118 ${y + h - 3} 120 ${y - 1}'
        'Q122 ${y + h - 3} ${120 + w} ${y + h + 1}Q${120 + 1.6 * w} ${y + h + 5} ${120 + 2 * w} ${y + 1}');
  }

  void _openMouth({double w = 19, double h = 30}) {
    const y = 151.0;
    final l = 120 - w, r = 120 + w;
    final d = 'M$l ${y}Q120 ${y + 7} $r ${y}Q${r + 1} ${y + h} 120 ${y + h}Q${l - 1} ${y + h} $l ${y}Z', p = svgPath(d);
    _k.drawPath(p, _fill(_throat));
    _k.save();
    _k.clipPath(p);
    _el(120, y + h, w * .8, h * .42, _pink);
    _f('M${l + 3} ${y}l4 8l4 -7zM${r - 3} ${y}l-4 8l-4 -7z', _white);
    _k.restore();
    _k.drawPath(p, _line(_white, 4));
    _s('M120 145V154M${l - 6} 149Q$l 153 $l 151M${r + 6} 149Q$r 153 $r 151');
  }

  void _round({double x = 120, double y = 164, double rx = 9, double ry = 12}) {
    _el(x, y, rx, ry, _throat, stroke: _white, w: 4);
    _el(x, y + ry * .5, rx * .55, ry * .35, _pink);
  }

  void _whiskers([double a = 0]) {
    final w = a + _wave(.4) * 1.5;
    for (final s in const [-1, 1]) {
      for (final q in const [[148, 142, 72, 101], [158, 159, 73, 102], [168, 176, 70, 95]]) {
        _k.drawLine(Offset(120.0 + s * q[2], q[0].toDouble()), Offset(120.0 + s * q[3], q[1] + w), _line(_white, 2.6));
      }
    }
  }

  void _blush({double o = .75, double y = 148, Color c = _pinkSoft}) {
    for (final x in const [58.0, 182.0]) {
      _el(x, y, 14, 7.5, c.withValues(alpha: o));
    }
  }

  /// Bentuk satu ukuran yang digeser dan dibesarkan, supaya path-nya cukup dibaca sekali.
  void _stamp(String d, double x, double y, double r, Color c, {Color? stroke, double w = 0}) {
    _k.save();
    _k.translate(x, y);
    _k.scale(r / 100);
    _f(d, c, stroke: stroke, w: w * 100 / r);
    _k.restore();
  }

  void _heart(double x, double y, double r, Color c, {Color? stroke, double w = 0}) =>
      _stamp('M0 95C-170 -10 -90 -125 0 -42C90 -125 170 -10 0 95Z', x, y, r, c, stroke: stroke, w: w);

  void _star(double x, double y, double r) => _stamp('M0 -100Q20 -20 100 0Q20 20 0 100Q-20 20 -100 0Q-20 -20 0 -100Z', x, y, r, _yellow);

  void _zzz(double x, double y, double k, double w) => _s('M$x ${y}h${k}l${-k} ${k}h$k', w: w);

  void _drop(double x, double y, double k) => _f(
      'M$x ${y - 9 * k}Q${x + 8 * k} ${y + 2 * k} $x ${y + 8 * k}Q${x - 8 * k} ${y + 2 * k} $x ${y - 9 * k}Z', _blue,
      stroke: _white, w: 1.5);

  // ── Ekspresi ────────────────────────────────────────────────
  void _draw() {
    final up = _wave(.5) * 3; // ikon mengambang
    switch (mood) {
      case MoodType.idle:
        _whiskers();
        _eyes(look: true);
        _blush();
        _nose();
        _omega();
      case MoodType.happy:
        _whiskers(-5);
        for (final x in const [_l, _r]) {
          _s('M${x - 27} 108Q$x 60 ${x + 27} 108', w: 7);
        }
        _blush(o: 1);
        _nose();
        _omega(w: 17);
      case MoodType.veryHappy:
        _whiskers(-9);
        _eyes(rx: 35, ry: 37, p: 1.08);
        _star(120, 52, 17 + _wave(1) * 2);
        _star(98, 34, 8 - _wave(1) * 1.5);
        _star(143, 33, 8 - _wave(1, .3) * 1.5);
        _blush(o: 1, y: 152);
        _nose();
        _openMouth(h: 28 + _wave(1.5) * 3);
      case MoodType.sad:
        _whiskers(12);
        _eyes(cy: 106, dy: 5, p: 1.02);
        _s('M36 66Q58 62 80 50M204 66Q182 62 160 50', w: 5);
        _el(56, 134, 8, 6, _blue);
        _el(184, 134, 8, 6, _blue);
        _drop(56, 146 + (_t * .6 % 1) * 34, 1.15);
        _nose();
        _s('M120 147V157M101 169Q107 157 120 157Q133 157 139 169');
      case MoodType.angry:
        _whiskers(-3);
        _eyes(p: .72, dx: 5, dy: 4, cross: true, lid: const [80, 101]);
        _at(120, 48, () => _s('M-4 -20Q-3 -5 -20 -4M4 -20Q3 -5 20 -4M-20 5Q-4 4 -4 20M20 5Q4 4 4 20', c: _red, w: 6), scale: 1 + _wave(1.5) * .1);
        _nose();
        _s('M96 166L104 158L112 166L120 158L128 166L136 158L144 166');
      case MoodType.annoyed:
        _whiskers(4);
        _eye(_l, dx: 9, dy: 12, p: .85, lid: const [97, 97]);
        _eye(_r, dx: 9, dy: 12, p: .85, lid: const [97, 97]);
        _nose();
        _s('M120 147V153M102 163Q112 154 121 160T140 158');
      case MoodType.dizzy:
        _whiskers(8);
        _eyes(spiral: true);
        for (var i = 0; i < 3; i++) {
          final a = _t * 3 + i * 2.1;
          _star(120 + 46 * math.cos(a), 38 + 9 * math.sin(a), 9.0 + math.sin(a) * 2);
        }
        _nose();
        _s('M96 164Q102 154 108 162T120 162T132 162T144 160');
      case MoodType.confused:
        _whiskers(3);
        _eye(_l, rx: 35, ry: 37, dx: 3, dy: -6, p: .95);
        _eye(_r, cy: 106, rx: 29, ry: 28, dx: 2, dy: -6, p: .75);
        _at(0, up, () {
          _s('M108 40Q109 26 122 27Q135 29 131 41Q128 49 121 53V60', w: 7);
          _el(121, 73, 4.5, 4.5, _white);
        });
        _nose();
        _round(x: 126, y: 161, rx: 7, ry: 7);
      case MoodType.sleepy:
        _whiskers(9);
        _eyes(dy: 17, lid: const [110, 107]);
        _nose();
        _round(y: 167, rx: 13 + _wave(.3), ry: 15 + _wave(.3) * 3);
        _at(0, up, () {
          _zzz(150, 42, 14, 4.5);
          _zzz(132, 62, 8, 3.5);
        });
      case MoodType.sleeping:
        _whiskers(8);
        for (final x in const [_l, _r]) {
          _s('M${x - 27} 106Q$x 136 ${x + 27} 106', w: 6);
          _s('M${x - 23} 111l-7 6M${x + 23} 111l7 6');
        }
        _blush();
        _nose();
        _omega(w: 11, h: 8);
        _at(0, up, () {
          _zzz(130, 56, 10, 4);
          _zzz(147, 36, 14, 5);
        });
        final r = 10 + _wave(.3) * 4;
        _el(127 + r, 150, r, r, _blue.withValues(alpha: .85), stroke: _white, w: 2);
        _el(123 + r, 146, r * .27, r * .27, _white);
      case MoodType.love:
        _whiskers(-6);
        for (final x in const [_l, _r]) {
          _at(0, 0, () {
            _heart(x, _ey, 31, _pink, stroke: _white, w: 3.5);
            _el(x - 13, _ey - 11, 6, 8, _white);
          }, scale: 1 + _wave(1.2) * .06, cx: x, cy: _ey);
        }
        _heart(120, 48 + up, 12, _pinkSoft);
        _heart(144, 34 - up, 7, _pinkSoft);
        _blush(o: 1, y: 152);
        _nose();
        _omega(w: 16);
        if (anim != null) {
          // hati melayang di kiri dan kanan, sama dengan FaceEngine.cpp
          for (final (x, phase, r) in const [(26.0, 0, 9.0), (46.0, 92, 7.0), (36.0, 176, 11.0), (214.0, 48, 11.0), (196.0, 136, 7.0), (206.0, 220, 9.0)]) {
            final s = (((_t - start) % 60) * 80 + phase) % 256;
            _heart(x + 3 * math.sin(s / 128 * 2 * math.pi), 246 - s, r, r > 8 ? _pinkSoft : _pink);
          }
        }
      case MoodType.walkieRecv:
        _whiskers(-4);
        _eyes(dx: 6, dy: -7, cross: true);
        _at(0, up * .6, () {
          final r = RRect.fromRectAndRadius(const Rect.fromLTWH(94, 24, 52, 36), const Radius.circular(7));
          _k.drawRRect(r, _fill(_pinkSoft));
          _k.drawRRect(r, _line(_white, 3.5));
          _s('M97 29L120 46L143 29', w: 3.5);
        });
        _blush();
        _nose();
        _round(y: 161, rx: 8, ry: 8);
      case MoodType.listening:
        _whiskers();
        _eyes(cy: 106, dy: -3);
        final m = RRect.fromRectAndRadius(const Rect.fromLTWH(111, 24, 18, 29), const Radius.circular(9));
        _k.drawRRect(m, _fill(_pink));
        _k.drawRRect(m, _line(_white, 3));
        _s('M103 43Q104 60 120 60Q136 60 137 43M120 60V68', w: 3.5);
        for (var k = 0; k < 3; k++) {
          final a = anim == null ? 1.0 : .25 + .75 * math.max(0, _wave(1, -k * .2));
          for (final s in const [-1, 1]) {
            final x = 120 + s * (30 + k * 9), q = s * (6 + k * 2);
            _s('M$x ${36 - k * 6}Q${x + q} 42 $x ${48 + k * 6}', c: _blue.withValues(alpha: a));
          }
        }
        _nose();
        _omega(w: 12, h: 8);
      case MoodType.talking:
        _whiskers(-3);
        _eyes();
        _blush();
        _nose();
        _openMouth(w: 15, h: 16 + (_wave(2.6) + _wave(4.1, .3)) * 4);
        _s('M166 186l10 7M158 196l6 10M172 174l12 1', w: 3.5);
      case MoodType.wink:
        _whiskers(-6);
        _eye(_l);
        _s('M196 86L150 103L196 119', w: 7);
        _star(208, 72, 10 + _wave(1) * 2);
        _blush(o: 1);
        _nose();
        _omega();
        _f('M112 164Q113 180 121 180Q129 180 129 164Q124 163 120 158Q117 163 112 164Z', _pink, stroke: _white, w: 2.5);
      case MoodType.shy:
        _whiskers(2);
        _eyes(dx: -7, dy: 8, p: .95, cheek: 128);
        _blush(o: .95, y: 146, c: _pink);
        for (final x in const [48, 56, 64, 172, 180, 188]) {
          _s('M$x 150l5 -9', w: 2.5);
        }
        _nose(y: 141);
        _s('M108 160Q114 153 120 160T132 160');
        _heart(120, 50 + up, 10, _pinkSoft);
      case MoodType.surprised:
        _whiskers(-10);
        _eyes(rx: 36, ry: 39, p: .5);
        _at(0, up * .5, () {
          _s('M120 24V48', c: _red, w: 9);
          _el(120, 63, 5, 5, _red);
        });
        _nose(y: 141);
        _round(y: 170, rx: 12, ry: 16);
      case MoodType.hungry:
        _whiskers(-4);
        _eyes(dy: 5, p: 1.05);
        _at(120 + _wave(.4) * 5, 44, () {
          _f('M-22 0Q-6 -17 12 -2L25 -12Q21 0 25 12L12 2Q-6 17 -22 0Z', _blue, stroke: _white, w: 3);
          _el(-10, -2, 2.6, 2.6, _dark);
        });
        _blush();
        _nose();
        _omega(w: 16);
        _f('M141 163Q149 176 145 182Q139 186 136 180Q134 172 137 164Z', _blue, stroke: _white, w: 2);
      case MoodType.drinking:
        final t = (_t - start) % 60, sip = anim == null ? .35 : (t / 2.8).clamp(0.0, 1.0);
        _whiskers(-5);
        for (final x in const [_l, _r]) {
          _s('M${x - 27} 108Q$x 60 ${x + 27} 108', w: 7);
        }
        _blush(o: 1);
        _nose();
        final g = sip < 1 && anim != null ? math.max(0, _wave(2)).toDouble() : 0.0; // meneguk
        _round(y: 159, rx: 7 - g, ry: 6 + g);
        const glass = 'M97 178L102 218Q102 220 105 220H135Q138 220 138 218L143 178';
        _f(glass, _dark);
        final top = 184 + 30 * sip, h = 21 - (top - 178) / 8;
        _f('M${120 - h} ${top}H${120 + h}L136 217H104Z', _blue);
        _s(glass, w: 3.5);
        _s('M120 161V215', c: _pinkSoft, w: 5);
      case MoodType.eating: // gigitan dan kunyahannya sama dengan FaceEngine.cpp
        final t = (_t - start) % 60, bite = anim == null ? 1 : (t / .7).floor().clamp(0, 4), open = anim == null || (bite < 4 && (t / .175).floor().isEven);
        _whiskers(-4);
        for (final x in const [_l, _r]) {
          _s('M${x - 27} 108Q$x 60 ${x + 27} 108', w: 7);
        }
        _blush(o: 1);
        _nose();
        open ? _openMouth(w: 13, h: 12) : _omega(w: 12, h: 7);
        if (bite < 4) {
          _f('M120 184Q127 184 131 191L143 211Q148 222 136 222H104Q92 222 97 211L109 191Q113 184 120 184Z', _white);
          _f('M111 207H129V222H111Z', _dark);
          for (final (i, (x, y)) in const [(140.0, 194.0), (101.0, 192.0), (121.0, 186.0)].indexed) {
            if (i < bite) _el(x, y, 15, 14, const Color(0xFF000000));
          }
        }
      case MoodType.thirsty:
        _whiskers(-4);
        _eyes(dy: 5, p: 1.05);
        _at(120, 40 + (anim == null ? 0 : _wave(.5) * 3), () {
          _f('M0 -19Q14 -1 14 7Q14 21 0 21Q-14 21 -14 7Q-14 -1 0 -19Z', _blue, stroke: _white, w: 3);
        });
        _blush();
        _nose();
        _omega(w: 14);
      case MoodType.thinking: // lirikan dan titiknya sama dengan FaceEngine.cpp
        final t = (_t - start) % 60;
        _whiskers();
        _eyes(dx: (t / 1.4).floor().isEven ? -9 : 9);
        for (var i = 0; i < 3; i++) {
          final p = anim == null ? (i == 1 ? 1.0 : 0.0) : math.max(0.0, math.sin((t / 1.32 - i * .25) * 2 * math.pi));
          _el(94 + i * 26, 35, 5 + 4 * p, 5 + 4 * p, p > .1 ? _yellow : const Color(0xFFADB2C4));
        }
        _blush();
        _nose();
        _omega();
    }
  }

  @override
  bool shouldRepaint(CatFacePainter old) => old.mood != mood || old.anim != anim || old.start != start;
}
