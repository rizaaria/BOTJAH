import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../models/botjah_device.dart';
import '../services/virtual_botjah.dart';
import 'botjah_lcd.dart';
import 'cat_face.dart';

/// Potongan 3D dari bentuk cetak asli (3D Design/BOTJAH_Cangkang/buat_mesh_app.py).
class Mesh {
  final Float32List pos, nor; // 9 angka per segitiga
  final Uint8List kind; // 0 badan, 1 pink, 2 bingkai layar
  Mesh(this.pos, this.nor, this.kind);
  int get length => kind.length;

  factory Mesh.parse(ByteData d) {
    final n = d.getUint32(4, Endian.little);
    final p = Float32List(n * 9), q = Float32List(n * 9);
    for (var i = 0; i < n * 9; i++) {
      p[i] = d.getInt16(8 + i * 2, Endian.little) / 100;
      q[i] = d.getInt8(8 + n * 18 + i) / 127;
    }
    return Mesh(p, q, Uint8List.fromList([for (var i = 0; i < n; i++) d.getUint8(8 + n * 27 + i)]));
  }

  /// Kiri = cermin kanan. Urutan sudut ditukar supaya sisi luar tetap di luar.
  Mesh mirrored() {
    final p = Float32List(pos.length), q = Float32List(nor.length);
    for (var t = 0; t < length; t++) {
      for (var c = 0; c < 3; c++) {
        final from = t * 9 + (2 - c) * 3, to = t * 9 + c * 3;
        for (var k = 0; k < 3; k++) {
          p[to + k] = pos[from + k] * (k == 0 ? -1 : 1);
          q[to + k] = nor[from + k] * (k == 0 ? -1 : 1);
        }
      }
    }
    return Mesh(p, q, kind);
  }

  static Mesh join(List<Mesh> m) => Mesh(
        Float32List.fromList([for (final x in m) ...x.pos]),
        Float32List.fromList([for (final x in m) ...x.nor]),
        Uint8List.fromList([for (final x in m) ...x.kind]),
      );

  static final _parts = <String, Future<Mesh>>{};
  static final _whole = <String, Mesh>{};
  static Future<Mesh> _part(String n) => _parts[n] ??= rootBundle.load('assets/mesh/$n.bin').then(Mesh.parse);
  static Mesh? cached(String ears, String tail) => _whole['$ears/$tail'];
  static Future<Mesh> load(String ears, String tail) async {
    final k = '$ears/$tail';
    if (_whole[k] != null) return _whole[k]!;
    final ear = await _part('telinga_$ears');
    if (_whole.length > 3) _whole.clear();
    return _whole[k] = join([await _part('badan'), ear, ear.mirrored(), if (tail.isNotEmpty) await _part('ekor_$tail')]);
  }
}

const _skins = {
  'krem': [Color(0xFFFFF3D6), Color(0xFFF7A3AD)],
  'oren': [Color(0xFFFBAE5C), Color(0xFFFFDCCB)],
  'abu': [Color(0xFFB4BECC), Color(0xFFF7B6C2)],
  'hitam': [Color(0xFF3B3A44), Color(0xFFF08496)],
  'putih': [Color(0xFFFDFCFA), Color(0xFFFFBBC7)],
};

Color skinColor(String c) => (_skins[c] ?? _skins['krem']!).first;

/// Kamera sederhana: badan diputar yaw (kiri-kanan) dan pitch (atas-bawah).
class Cam {
  Cam(double yaw, double pitch, this.size)
      : cy = math.cos(yaw),
        sy = math.sin(yaw),
        cp = math.cos(pitch),
        sp = math.sin(pitch);
  final double cy, sy, cp, sp, size;
  static const dist = 260.0, zc = 5.0, fit = 88.0; // tinggi yang terlihat (mm)
  double get f => size / fit * dist;

  /// Objek -> kamera: x kanan, y menjauh, z atas.
  (double, double, double) turn(double x, double y, double z) {
    z -= zc;
    final x1 = x * cy - y * sy, y1 = x * sy + y * cy;
    return (x1, y1 * cp - z * sp, y1 * sp + z * cp);
  }

  Offset project(double x, double y, double z) {
    final (a, b, c) = turn(x, y, z);
    final k = f / (dist + b);
    return Offset(size / 2 + a * k, size / 2 - c * k);
  }

  /// Arah di kamera -> arah di objek.
  (double, double, double) untilt(double x, double y, double z) {
    final y1 = y * cp + z * sp, z1 = -y * sp + z * cp;
    return (x * cy + y1 * sy, -x * sy + y1 * cy, z1);
  }

  static const lcdY = -13.28, lcdZ = 4.0, lcdR = 16.2, rimY = -14.9, rimR = 17.0;
  bool get lcdVisible {
    final (_, b, _) = turn(0, lcdY - 1, lcdZ);
    final (_, b0, _) = turn(0, lcdY, lcdZ);
    return b - b0 < -.12;
  }

  /// Menempelkan kotak 240 x 240 ke bidang layar, lengkap dengan perspektif.
  Matrix4 lcdMatrix() {
    final (ax, ay, az) = turn(-lcdR, lcdY, lcdZ + lcdR);
    final (ux, uy, uz) = turn(-lcdR + 1, lcdY, lcdZ + lcdR);
    final (vx, vy, vz) = turn(-lcdR, lcdY, lcdZ + lcdR - 1);
    const s = lcdR * 2 / 240;
    final h = size / 2, w = dist + ay;
    List<double> row(double a, double b, double wc) => [f * a + h * wc, -f * b + h * wc, 0, wc];
    final c0 = row((ux - ax) * s, (uz - az) * s, (uy - ay) * s), c1 = row((vx - ax) * s, (vz - az) * s, (vy - ay) * s), c3 = row(ax, az, w);
    return Matrix4(c0[0], c0[1], 0, c0[3], c1[0], c1[1], 0, c1[3], 0, 0, 1, 0, c3[0], c3[1], 0, c3[3]);
  }

  Path ring(double y, double r) => Path()..addPolygon([for (var i = 0; i < 48; i++) project(math.cos(i * math.pi / 24) * r, y, lcdZ + math.sin(i * math.pi / 24) * r)], true);
}

class _BodyPainter extends CustomPainter {
  final Mesh mesh;
  final Cam cam;
  final double yaw, pitch;
  final List<Color> skin;
  final Color floor;
  _BodyPainter(this.mesh, this.cam, this.yaw, this.pitch, this.skin, this.floor);

  static Float32List _xy = Float32List(0), _depth = Float32List(0);
  static Int32List _color = Int32List(0), _order = Int32List(0), _vis = Int32List(0), _col = Int32List(0);
  static Float32List _out = Float32List(0);
  static final _bucket = Int32List(2049);

  @override
  void paint(Canvas canvas, Size s) {
    final n = mesh.length, p = mesh.pos, q = mesh.nor;
    if (_depth.length < n) {
      _xy = Float32List(n * 6);
      _depth = Float32List(n);
      _color = Int32List(n * 3);
      _order = Int32List(n);
      _vis = Int32List(n);
    }
    // Bayangan di lantai
    final g = cam.project(0, 0, -32.6);
    canvas.drawOval(Rect.fromCenter(center: g, width: s.width * .62, height: s.width * (.1 + .3 * cam.sp.abs())),
        Paint()..color = floor.withValues(alpha: .75)..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * .025));

    final f = cam.f, h = cam.size / 2;
    final (lx, ly, lz) = cam.untilt(-.42, -.62, .66); // lampu utama kiri atas depan
    final (vx, vy, vz) = cam.untilt(-.2, -.88, .42); // arah kilap
    final cr = [for (final c in skin) c.r * 255, 26.0], cg = [for (final c in skin) c.g * 255, 24.0], cb = [for (final c in skin) c.b * 255, 32.0];
    var m = 0;
    final cy = cam.cy, sy = cam.sy, cp = cam.cp, sp = cam.sp;
    for (var t = 0; t < n; t++) {
      var d = 0.0;
      final at = m * 6;
      for (var c = 0; c < 3; c++) {
        final i = t * 9 + c * 3, x = p[i], y = p[i + 1], z = p[i + 2] - Cam.zc;
        final y1 = x * sy + y * cy, b = y1 * cp - z * sp, k = f / (Cam.dist + b);
        _xy[at + c * 2] = h + (x * cy - y * sy) * k;
        _xy[at + c * 2 + 1] = h - (y1 * sp + z * cp) * k;
        d += b;
      }
      // Sisi belakang tidak digambar (sumbu y layar ke bawah)
      final area = (_xy[at + 2] - _xy[at]) * (_xy[at + 5] - _xy[at + 1]) - (_xy[at + 4] - _xy[at]) * (_xy[at + 3] - _xy[at + 1]);
      if (area >= 0) continue;
      final w = mesh.kind[t], r = cr[w], gg = cg[w], bb = cb[w];
      for (var c = 0; c < 3; c++) {
        final i = t * 9 + c * 3, nx = q[i], ny = q[i + 1], nz = q[i + 2];
        final dot = nx * lx + ny * ly + nz * lz;
        final l = .5 + .5 * dot, li = (.5 + .55 * l * l + .06 * nz).clamp(0.0, 1.06);
        final sh = nx * vx + ny * vy + nz * vz, spec = sh > .9 ? (sh - .9) * (sh - .9) * 1900.0 : 0.0;
        // Bagian teduh sedikit keunguan, bukan abu-abu
        final cool = (1 - li) * 26;
        int ch(double v) => v < 0 ? 0 : v > 255 ? 255 : v.toInt();
        _color[m * 3 + c] = 0xFF000000 | ch(r * li + spec) << 16 | ch(gg * li + spec - cool * .2) << 8 | ch(bb * li + spec + cool);
      }
      _depth[m++] = d;
    }
    // Urutkan dari jauh ke dekat (counting sort)
    _bucket.fillRange(0, 2049, 0);
    int key(double d) => (2047 - ((d + 150) * (2047 / 300)).toInt()).clamp(0, 2047);
    for (var i = 0; i < m; i++) {
      _bucket[(_vis[i] = key(_depth[i])) + 1]++;
    }
    for (var i = 0; i < 2048; i++) {
      _bucket[i + 1] += _bucket[i];
    }
    for (var i = 0; i < m; i++) {
      _order[_bucket[_vis[i]]++] = i;
    }
    if (_out.length != m * 6) {
      _out = Float32List(m * 6);
      _col = Int32List(m * 3);
    }
    for (var i = 0; i < m; i++) {
      final o = _order[i];
      for (var k = 0; k < 6; k++) {
        _out[i * 6 + k] = _xy[o * 6 + k];
      }
      for (var k = 0; k < 3; k++) {
        _col[i * 3 + k] = _color[o * 3 + k];
      }
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, _out, colors: _col);
    canvas.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
  }

  @override
  bool shouldRepaint(_BodyPainter o) => o.yaw != yaw || o.pitch != pitch || o.mesh != mesh || o.skin != skin || o.cam.size != cam.size || o.floor != floor;
}

class _RimClip extends CustomClipper<Path> {
  final Cam cam;
  _RimClip(this.cam);
  @override
  Path getClip(Size size) => Path.combine(PathOperation.intersect, cam.ring(Cam.rimY, Cam.rimR), cam.ring(Cam.lcdY, Cam.lcdR));
  @override
  bool shouldReclip(_RimClip o) => o.cam != cam;
}

/// BOTJAH 3D: geser untuk memutar, sentuh telinga dan muka seperti alat asli.
class Botjah3D extends StatefulWidget {
  final String color, ears, tail;
  final MoodType mood;
  final double size;
  final VirtualBotjah? virtual;
  final VoidCallback? onPet;
  final void Function(Ear)? onEar;

  /// true: bisa juga diputar atas-bawah (hanya bila tidak di dalam daftar gulir).
  final bool freeTurn;
  final Color floor;
  const Botjah3D({super.key, required this.color, required this.mood, required this.size, this.ears = 'klasik', this.tail = 'kucing', this.virtual, this.onPet, this.onEar, this.freeTurn = false, this.floor = const Color(0xFFB7BEDA)});

  @override
  State<Botjah3D> createState() => Botjah3DState();
}

class Botjah3DState extends State<Botjah3D> with SingleTickerProviderStateMixin {
  static const restPitch = .1;
  late final _tick = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  double yaw = 0, pitch = restPitch, _speed = 0, _from = 0;
  Duration _last = Duration.zero;
  double _idle = 0, _hop = 0;
  bool _held = false;
  Mesh? _mesh;
  Ear? _heldEar;

  @override
  void initState() {
    super.initState();
    _tick.addListener(_step);
    _tick.repeat();
    _load();
  }

  @override
  void didUpdateWidget(Botjah3D old) {
    super.didUpdateWidget(old);
    if (old.ears != widget.ears || old.tail != widget.tail) _load();
  }

  void _load() {
    _mesh = Mesh.cached(widget.ears, widget.tail) ?? _mesh;
    final want = (widget.ears, widget.tail);
    Mesh.load(want.$1, want.$2).then((m) {
      if (mounted && want == (widget.ears, widget.tail)) setState(() => _mesh = m);
    }, onError: (Object e) => debugPrint('[3D] $e'));
  }

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  void _step() {
    final now = _tick.lastElapsedDuration ?? Duration.zero;
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    if (dt == 0 || _held) return;
    final y0 = yaw, p0 = pitch, h0 = _hop;
    _idle += dt;
    yaw += _speed * dt;
    _speed *= math.exp(-3 * dt);
    if (_speed.abs() < .02) _speed = 0;
    // Setelah 3 detik dibiarkan, menghadap ke depan lagi
    if (_idle > 3) {
      _from = (yaw / (2 * math.pi)).round() * 2 * math.pi;
      yaw += (_from - yaw) * (1 - math.exp(-3 * dt));
      pitch += (restPitch - pitch) * (1 - math.exp(-3 * dt));
      if ((yaw - _from).abs() < .001) yaw = _from;
      if ((pitch - restPitch).abs() < .001) pitch = restPitch;
    }
    _hop = math.max(0, _hop - dt * 2.5);
    if (yaw != y0 || pitch != p0 || _hop != h0) setState(() {});
  }

  void _turn(double dx, double dy) => setState(() {
        yaw += dx * 3.2 / widget.size;
        if (widget.freeTurn) pitch = (pitch + dy * 2.4 / widget.size).clamp(-.35, 1.1);
        _idle = 0;
      });

  void _grab() {
    _held = true;
    _speed = 0;
  }

  void _release(double v) {
    _held = false;
    _idle = 0;
    _speed = (v * 3.2 / widget.size).clamp(-9.0, 9.0);
  }

  void look(double y, double p) => setState(() {
        yaw = y;
        pitch = p;
        _idle = 0;
      });

  Cam get cam => Cam(yaw, pitch, widget.size);

  /// Titik tengah telinga di layar, null bila terlalu ke belakang.
  Offset? earAt(Ear e) => cam.project(e == Ear.left ? -18.5 : 18.5, -7, widget.ears == 'kelinci' ? 36 : 29);

  Ear? _earHit(Offset p) {
    for (final e in [Ear.left, Ear.right]) {
      if ((earAt(e)! - p).distance < widget.size * .13) return e;
    }
    return null;
  }

  void _tap(Offset p) {
    _idle = 0;
    HapticFeedback.selectionClick();
    final e = _earHit(p);
    if (e != null) {
      widget.virtual?.tapEar(e);
      widget.onEar?.call(e);
    } else {
      setState(() => _hop = 1);
      widget.virtual?.pet();
      widget.onPet?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = cam, s = widget.size, v = widget.virtual, m = _mesh;
    final hop = MediaQuery.of(context).disableAnimations ? 0.0 : math.sin(_hop * math.pi) * s * .035;
    final touch = v != null || widget.onPet != null;
    return Semantics(
      label: 'BOTJAH ${widget.color}, ${BotjahDevice.moodName(widget.mood)}. Geser untuk memutar.',
      button: touch,
      customSemanticsActions: {
        if (v != null) ...{
          const CustomSemanticsAction(label: 'Ketuk telinga kiri'): () => v.tapEar(Ear.left),
          const CustomSemanticsAction(label: 'Ketuk telinga kanan'): () => v.tapEar(Ear.right),
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: touch ? (d) => _tap(d.localPosition) : null,
        onLongPressStart: v == null
            ? null
            : (d) {
                _heldEar = _earHit(d.localPosition);
                if (_heldEar != null) v.holdEar(_heldEar!);
              },
        onLongPressEnd: v == null
            ? null
            : (_) {
                if (_heldEar != null) v.releaseEar(_heldEar!);
                _heldEar = null;
              },
        onHorizontalDragStart: widget.freeTurn ? null : (_) => _grab(),
        onHorizontalDragUpdate: widget.freeTurn ? null : (d) => _turn(d.delta.dx, 0),
        onHorizontalDragEnd: widget.freeTurn ? null : (d) => _release(d.velocity.pixelsPerSecond.dx),
        onHorizontalDragCancel: widget.freeTurn ? null : () => _held = false,
        onPanStart: widget.freeTurn ? (_) => _grab() : null,
        onPanUpdate: widget.freeTurn ? (d) => _turn(d.delta.dx, d.delta.dy) : null,
        onPanEnd: widget.freeTurn ? (d) => _release(d.velocity.pixelsPerSecond.dx) : null,
        child: SizedBox.square(
          dimension: s,
          child: m == null
              ? null
              : Transform.translate(
                  offset: Offset(0, -hop),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _BodyPainter(m, c, yaw, pitch, _skins[widget.color] ?? _skins['krem']!, widget.floor)))),
                    if (c.lcdVisible)
                      Positioned.fill(
                        child: ClipPath(
                          clipper: _RimClip(c),
                          child: OverflowBox(
                            alignment: Alignment.topLeft,
                            minWidth: 240,
                            maxWidth: 240,
                            minHeight: 240,
                            maxHeight: 240,
                            child: Transform(transform: c.lcdMatrix(), child: v == null ? CatFace(mood: widget.mood, size: 240) : BotjahLcd(virtual: v, size: 240)),
                          ),
                        ),
                      ),
                  ]),
                ),
        ),
      ),
    );
  }
}
