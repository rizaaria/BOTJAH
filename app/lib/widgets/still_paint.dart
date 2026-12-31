import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

/// Gambar rumit yang jarang berubah: digambar sekali, disimpan sebagai gambar jadi, lalu
/// ditempel. Tanpa ini GPU menghitung ulang semuanya tiap kali wajah di atasnya berkedip.
class StillPaint extends StatefulWidget {
  final CustomPainter painter;

  /// false selama bergerak: langsung digambar tanpa disimpan.
  final bool still;

  /// Ruang di luar kotak yang ikut disimpan, sebagai bagian dari lebarnya.
  final double margin;
  const StillPaint({super.key, required this.painter, this.still = true, this.margin = .04});
  @override
  State<StillPaint> createState() => StillPaintState();
}

class StillPaintState extends State<StillPaint> with WidgetsBindingObserver {
  final _ready = ValueNotifier(0);
  ui.Image? image;
  CustomPainter? _of; // yang tergambar di image
  Size _size = Size.zero;
  double _dpr = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = MediaQuery.devicePixelRatioOf(context);
    if (d != _dpr) _drop();
    _dpr = d;
  }

  /// Memori GPU bisa dikosongkan selama aplikasi di latar belakang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    _drop();
    _ready.value++;
  }

  void _drop() {
    image?.dispose();
    image = null;
    _of = null;
  }

  bool _fits(Size s) => image != null && _size == s && !widget.painter.shouldRepaint(_of!);

  Future<void> _capture(Size s) async {
    if (_busy || !mounted || !widget.still || s.isEmpty || _fits(s)) return;
    _busy = true;
    final p = widget.painter, m = s.width * widget.margin, dpr = _dpr;
    final r = ui.PictureRecorder(), c = Canvas(r)
      ..scale(dpr)
      ..translate(m, m);
    p.paint(c, s);
    final pic = r.endRecording();
    ui.Image? i;
    try {
      i = await pic.toImage(((s.width + 2 * m) * dpr).ceil(), ((s.height + 2 * m) * dpr).ceil());
    } catch (e) {
      debugPrint('[Gambar] $e'); // tetap digambar langsung
    }
    pic.dispose();
    _busy = false;
    if (i == null) return;
    if (!mounted || dpr != _dpr) return i.dispose();
    _drop();
    image = i;
    _of = p;
    _size = s;
    _ready.value++;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drop();
    _ready.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _Paste(this, widget.painter, widget.still));
}

class _Paste extends CustomPainter {
  final StillPaintState s;
  final CustomPainter painter;
  final bool still;
  _Paste(this.s, this.painter, this.still) : super(repaint: s._ready);

  @override
  void paint(Canvas canvas, Size size) {
    if (still && s._fits(size)) {
      final i = s.image!, m = size.width * s.widget.margin;
      canvas.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), Rect.fromLTWH(-m, -m, i.width / s._dpr, i.height / s._dpr), Paint()..filterQuality = FilterQuality.low);
      return;
    }
    painter.paint(canvas, size);
    if (still) WidgetsBinding.instance.addPostFrameCallback((_) => s._capture(size));
  }

  @override
  bool shouldRepaint(_Paste o) => o.still != still || painter.shouldRepaint(o.painter);
}
