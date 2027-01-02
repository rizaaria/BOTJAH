import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../models/aksesori.dart';
import '../models/botjah_device.dart';
import '../services/performa.dart';
import '../services/virtual_botjah.dart';
import 'botjah_lcd.dart';
import 'cat_face.dart';
import 'still_paint.dart';
import '../lang.dart';

/// Potongan 3D dari bentuk cetak asli (3D Design/BOTJAH_Cangkang/buat_mesh_app.py).
class Mesh {
  final Float32List pos, nor; // 3 angka per titik
  final Uint8List kind; // per titik: 0 badan, 1 pink, 2 bingkai layar, 3-4 hiasan kepala, 5 baju
  final Uint16List tri; // 3 nomor titik per segitiga
  Mesh(this.pos, this.nor, this.kind, this.tri);
  int get points => kind.length;
  int get length => tri.length ~/ 3;

  /// Berkasnya menyimpan 3 titik per segitiga. Titik yang sama digabung: hitungannya jauh lebih sedikit, gambarnya sama.
  factory Mesh.parse(ByteData d) {
    final n = d.getUint32(4, Endian.little), corners = n * 3, tri = Uint16List(corners);
    final at = Int32List(corners); // sudut asal tiap titik
    var size = 1024;
    while (size < corners * 2) {
      size *= 2;
    }
    final table = Int32List(size); // nomor titik + 1
    bool same(int a, int b) {
      for (var k = 0; k < 3; k++) {
        if (d.getInt16(8 + (a * 3 + k) * 2, Endian.little) != d.getInt16(8 + (b * 3 + k) * 2, Endian.little)) return false;
        if (d.getInt8(8 + n * 18 + a * 3 + k) != d.getInt8(8 + n * 18 + b * 3 + k)) return false;
      }
      return d.getUint8(8 + n * 27 + a ~/ 3) == d.getUint8(8 + n * 27 + b ~/ 3);
    }

    var m = 0;
    for (var c = 0; c < corners; c++) {
      var h = d.getUint8(8 + n * 27 + c ~/ 3);
      for (var k = 0; k < 3; k++) {
        h = (h * 31 + d.getInt16(8 + (c * 3 + k) * 2, Endian.little)) & 0x3FFFFFF;
        h = (h * 31 + d.getInt8(8 + n * 18 + c * 3 + k)) & 0x3FFFFFF;
      }
      h = (h ^ h >> 11) & (size - 1);
      while (table[h] != 0 && !same(at[table[h] - 1], c)) {
        h = (h + 1) & (size - 1);
      }
      if (table[h] == 0) {
        at[m++] = c;
        table[h] = m;
      }
      tri[c] = table[h] - 1;
    }
    final p = Float32List(m * 3), q = Float32List(m * 3), w = Uint8List(m);
    for (var i = 0; i < m; i++) {
      for (var k = 0; k < 3; k++) {
        p[i * 3 + k] = d.getInt16(8 + (at[i] * 3 + k) * 2, Endian.little) / 100;
        q[i * 3 + k] = d.getInt8(8 + n * 18 + at[i] * 3 + k) / 127;
      }
      w[i] = d.getUint8(8 + n * 27 + at[i] ~/ 3);
    }
    return Mesh(p, q, w, tri);
  }

  /// Kiri = cermin kanan. Urutan sudut ditukar supaya sisi luar tetap di luar.
  Mesh mirrored() {
    final p = Float32List.fromList(pos), q = Float32List.fromList(nor), t = Uint16List(tri.length);
    for (var i = 0; i < p.length; i += 3) {
      p[i] = -p[i];
      q[i] = -q[i];
    }
    for (var i = 0; i < t.length; i += 3) {
      t[i] = tri[i + 2];
      t[i + 1] = tri[i + 1];
      t[i + 2] = tri[i];
    }
    return Mesh(p, q, kind, t);
  }

  static Mesh join(List<Mesh> m) {
    var v = 0, t = 0;
    for (final x in m) {
      v += x.points;
      t += x.tri.length;
    }
    assert(v < 65536);
    final p = Float32List(v * 3), q = Float32List(v * 3), w = Uint8List(v), tri = Uint16List(t);
    v = t = 0;
    for (final x in m) {
      p.setAll(v * 3, x.pos);
      q.setAll(v * 3, x.nor);
      w.setAll(v, x.kind);
      for (var i = 0; i < x.tri.length; i++) {
        tri[t + i] = x.tri[i] + v;
      }
      v += x.points;
      t += x.tri.length;
    }
    return Mesh(p, q, w, tri);
  }

  static final _parts = <String, Future<Mesh>>{};
  static final _whole = <String, Mesh>{};
  static Future<Mesh> _part(String n) => _parts[n] ??= rootBundle.load('assets/mesh/$n.bin').then(Mesh.parse);
  static String _key(String ears, String tail, String hat, String outfit) => '$ears/$tail/$hat/$outfit';
  static Mesh? cached(String ears, String tail, [String hat = '', String outfit = '']) => _whole[_key(ears, tail, hat, outfit)];
  static Future<Mesh> load(String ears, String tail, [String hat = '', String outfit = '']) async {
    final k = _key(ears, tail, hat, outfit), h = Aksesori.of(hat), o = Aksesori.of(outfit);
    if (_whole[k] != null) return _whole[k]!;
    final ear = await _part('telinga_$ears');
    if (_whole.length > 3) _whole.clear();
    return _whole[k] = join([await _part('badan'), ear, ear.mirrored(), // Baju memakai lubang ekor, jadi ekornya dilepas
      if (o != null) await _part(o.mesh(ears)) else if (tail.isNotEmpty) await _part('ekor_$tail'),
      if (h != null) await _part(h.mesh(ears)),
    ]);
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
  final List<Color> skin; // urutannya sama dengan Mesh.kind
  final Color floor;
  _BodyPainter(this.mesh, this.cam, this.yaw, this.pitch, this.skin, this.floor);

  static Float32List _xy = Float32List(0), _depth = Float32List(0);
  static Int32List _color = Int32List(0), _vis = Int32List(0);
  static Uint16List _front = Uint16List(0), _out = Uint16List(0);
  static final _bucket = Int32List(2049);

  @override
  void paint(Canvas canvas, Size s) {
    final n = mesh.length, np = mesh.points, p = mesh.pos, q = mesh.nor, tri = mesh.tri;
    if (_depth.length < np) {
      _xy = Float32List(np * 2);
      _depth = Float32List(np);
      _color = Int32List(np);
    }
    if (_vis.length < n) {
      _vis = Int32List(n);
      _front = Uint16List(n * 3);
      _out = Uint16List(n * 3);
    }
    // Bayangan di lantai
    final g = cam.project(0, 0, -32.6);
    canvas.drawOval(Rect.fromCenter(center: g, width: s.width * .62, height: s.width * (.1 + .3 * cam.sp.abs())),
        Paint()..color = floor.withValues(alpha: .75)..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * .025));

    final f = cam.f, h = cam.size / 2;
    final (lx, ly, lz) = cam.untilt(-.42, -.62, .66); // lampu utama kiri atas depan
    final (vx, vy, vz) = cam.untilt(-.2, -.88, .42); // arah kilap
    final cr = [for (final c in skin) c.r * 255], cg = [for (final c in skin) c.g * 255], cb = [for (final c in skin) c.b * 255];
    final cy = cam.cy, sy = cam.sy, cp = cam.cp, sp = cam.sp;
    int ch(double v) => v < 0 ? 0 : v > 255 ? 255 : v.toInt();
    for (var o = 0; o < np; o++) {
      final i = o * 3, x = p[i], y = p[i + 1], z = p[i + 2] - Cam.zc;
      final y1 = x * sy + y * cy, b = y1 * cp - z * sp, k = f / (Cam.dist + b);
      _xy[o * 2] = h + (x * cy - y * sy) * k;
      _xy[o * 2 + 1] = h - (y1 * sp + z * cp) * k;
      _depth[o] = b;
      final nx = q[i], ny = q[i + 1], nz = q[i + 2], w = mesh.kind[o];
      final dot = nx * lx + ny * ly + nz * lz;
      final l = .5 + .5 * dot, li = (.5 + .55 * l * l + .06 * nz).clamp(0.0, 1.06);
      final sh = nx * vx + ny * vy + nz * vz, spec = sh > .9 ? (sh - .9) * (sh - .9) * 1900.0 : 0.0;
      // Bagian teduh sedikit keunguan, bukan abu-abu
      final cool = (1 - li) * 26;
      _color[o] = 0xFF000000 | ch(cr[w] * li + spec) << 16 | ch(cg[w] * li + spec - cool * .2) << 8 | ch(cb[w] * li + spec + cool);
    }
    // Sisi depan saja, diurutkan dari jauh ke dekat (counting sort)
    _bucket.fillRange(0, 2049, 0);
    var m = 0;
    for (var t = 0; t < n * 3; t += 3) {
      final a = tri[t], b = tri[t + 1], c = tri[t + 2], ax = _xy[a * 2], ay = _xy[a * 2 + 1];
      // Sumbu y layar ke bawah
      if ((_xy[b * 2] - ax) * (_xy[c * 2 + 1] - ay) - (_xy[c * 2] - ax) * (_xy[b * 2 + 1] - ay) >= 0) continue;
      _front[m * 3] = a;
      _front[m * 3 + 1] = b;
      _front[m * 3 + 2] = c;
      final key = (2047 - ((_depth[a] + _depth[b] + _depth[c] + 150) * (2047 / 300)).toInt()).clamp(0, 2047);
      _vis[m++] = key;
      _bucket[key + 1]++;
    }
    for (var i = 0; i < 2048; i++) {
      _bucket[i + 1] += _bucket[i];
    }
    for (var i = 0; i < m; i++) {
      final to = _bucket[_vis[i]]++ * 3;
      _out[to] = _front[i * 3];
      _out[to + 1] = _front[i * 3 + 1];
      _out[to + 2] = _front[i * 3 + 2];
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_xy, 0, np * 2), colors: Int32List.sublistView(_color, 0, np), indices: Uint16List.sublistView(_out, 0, m * 3));
    canvas.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
  }

  @override
  bool shouldRepaint(_BodyPainter o) => o.yaw != yaw || o.pitch != pitch || o.mesh != mesh || !listEquals(o.skin, skin) || o.cam.size != cam.size || o.floor != floor;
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
  final String color, ears, tail, hat, outfit;
  final MoodType mood;
  final double size;
  final VirtualBotjah? virtual;
  final VoidCallback? onPet;
  final void Function(Ear)? onEar;

  /// true: bisa juga diputar atas-bawah (hanya bila tidak di dalam daftar gulir).
  final bool freeTurn;
  final Color floor;
  const Botjah3D({super.key, required this.color, required this.mood, required this.size, this.ears = 'klasik', this.tail = 'kucing', this.hat = '', this.outfit = '', this.virtual, this.onPet, this.onEar, this.freeTurn = false, this.floor = const Color(0xFFB7BEDA)});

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
    _load();
  }

  @override
  void didUpdateWidget(Botjah3D old) {
    super.didUpdateWidget(old);
    if (old.ears != widget.ears || old.tail != widget.tail || old.hat != widget.hat || old.outfit != widget.outfit) _load();
  }

  void _load() {
    (String, String, String, String) now() => (widget.ears, widget.tail, widget.hat, widget.outfit);
    final want = now();
    _mesh = Mesh.cached(want.$1, want.$2, want.$3, want.$4) ?? _mesh;
    Mesh.load(want.$1, want.$2, want.$3, want.$4).then((m) {
      if (mounted && want == now()) setState(() => _mesh = m);
    }, onError: (Object e) => debugPrint('[3D] $e'));
  }

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  /// Berhenti total saat diam: tidak ada gambar ulang sama sekali.
  void _wake() {
    if (_tick.isAnimating) return;
    _last = Duration.zero;
    _tick.repeat();
    setState(() {});
  }

  bool get _resting => !_held && _speed == 0 && _hop == 0 && pitch == restPitch && yaw == _from && _idle > 0;

  void _step() {
    final now = _tick.lastElapsedDuration ?? Duration.zero;
    if (Performa.light && now - _last < const Duration(milliseconds: 30) && now > _last) return; // 30 gambar per detik sudah cukup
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
    if (_resting) {
      _tick.stop();
      setState(() {}); // sekarang boleh disimpan sebagai gambar jadi
    } else if (yaw != y0 || pitch != p0 || _hop != h0) {
      setState(() {});
    }
  }

  void _turn(double dx, double dy) {
    setState(() {
      yaw += dx * 3.2 / widget.size;
      if (widget.freeTurn) pitch = (pitch + dy * 2.4 / widget.size).clamp(-.35, 1.1);
      _idle = 0;
    });
    _wake();
  }

  void _grab() {
    _held = true;
    _speed = 0;
    _wake();
  }

  void _release(double v) {
    _held = false;
    _idle = 0;
    _speed = (v * 3.2 / widget.size).clamp(-9.0, 9.0);
  }

  void look(double y, double p) {
    setState(() {
      yaw = y;
      pitch = p;
      _idle = 0;
    });
    _wake();
  }

  static const _rim = Color(0xFF1A1820);
  List<Color> get _colors {
    final h = Aksesori.of(widget.hat)?.colors, o = Aksesori.of(widget.outfit)?.colors;
    return [...?_skins[_skins.containsKey(widget.color) ? widget.color : 'krem'], _rim, h?.first ?? _rim, h?.last ?? _rim, o?.first ?? _rim];
  }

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
      _wake();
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
      label: tr('BOTJAH ${widget.color}, ${BotjahDevice.moodName(widget.mood)}. Geser untuk memutar.', 'BOTJAH in ${BotjahDevice.colorName(widget.color)}, ${BotjahDevice.moodName(widget.mood)}. Drag to turn.'),
      button: touch,
      customSemanticsActions: {
        if (v != null) ...{
          CustomSemanticsAction(label: tr('Ketuk telinga kiri', 'Tap left ear')): () => v.tapEar(Ear.left),
          CustomSemanticsAction(label: tr('Ketuk telinga kanan', 'Tap right ear')): () => v.tapEar(Ear.right),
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
                    Positioned.fill(child: RepaintBoundary(child: StillPaint(still: !_tick.isAnimating || _hop > 0 && _speed == 0 && yaw == _from, painter: _BodyPainter(m, c, yaw, pitch, _colors, widget.floor)))),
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
