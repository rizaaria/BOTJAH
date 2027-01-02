import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

/// Peristiwa dari alat (karakteristik quick action), sama dengan BLEManager.h.
/// 0-2 = pelukan, cubitan, mood ring.
const evVoiceStart = 0x10;
const evVoiceEnd = 0x11; // diikuti jumlah byte suara, 3 byte, kecil dulu

const evVoiceStop = 0x12; // telinganya disentuh: jangan lanjutkan bicara
const evVow = 0x13; // kedua telinga ditahan 3 detik
const evListen = 0x14; // telinga kanan diketuk: putar suara teman

/// Suara dari mic alat: PCM 8-bit tanpa tanda, mono, 8 kHz.
class VoiceClip {
  static const rate = 8000;
  final Uint8List pcm;

  /// Bagian yang hilang di perjalanan, 0-1.
  final double lost;

  /// Versi jernih untuk speaker HP, sudah berupa WAV. [pcm] dibatasi kemampuan speaker alat.
  final Uint8List? clear;
  const VoiceClip(this.pcm, {this.lost = 0, this.clear});

  Duration get duration => Duration(milliseconds: pcm.length * 1000 ~/ rate);

  double get _gain {
    var peak = 1;
    for (final v in pcm) {
      peak = max(peak, (v - 128).abs());
    }
    return min(6.0, 115 / peak);
  }

  /// Rekaman mic biasanya pelan: dikeraskan untuk speaker alat. Beberapa rekaman disambung dengan jeda 0,6 detik.
  static VoiceClip loud(List<VoiceClip> clips) {
    final b = BytesBuilder();
    for (final c in clips) {
      if (b.isNotEmpty) b.add(List.filled(rate * 6 ~/ 10, 128));
      final g = c._gain;
      b.add([for (final v in c.pcm) ((v - 128) * g).round().clamp(-127, 127) + 128]);
    }
    return VoiceClip(b.takeBytes());
  }

  /// Berkas WAV 16-bit; gain mengeraskan suara pelan tanpa membuatnya pecah.
  Uint8List toWav() {
    final gain = _gain, n = pcm.length * 2, b = ByteData(44 + n);
    void tag(int at, String s) {
      for (var i = 0; i < 4; i++) {
        b.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    b.setUint32(4, 36 + n, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    b.setUint32(40, n, Endian.little);
    for (var i = 0; i < pcm.length; i++) {
      b.setInt16(44 + i * 2, ((pcm[i] - 128) * gain * 256).round().clamp(-32768, 32767), Endian.little);
    }
    return b.buffer.asUint8List();
  }

  /// Contoh suara "meong" untuk BOTJAH virtual, yang tidak punya mic.
  factory VoiceClip.meow() {
    final out = Uint8List(rate);
    var phase = 0.0;
    for (var i = 0; i < out.length; i++) {
      final t = i / out.length;
      phase += 2 * pi * (420 + 380 * sin(pi * min(1, t * 1.25))) / rate;
      final env = min(1.0, t * 12) * pow(1 - t, .8);
      out[i] = (128 + 105 * env * (.6 * sin(phase) + .28 * sin(2 * phase) + .12 * sin(3 * phase))).round().clamp(0, 255);
    }
    return VoiceClip(out);
  }
}

/// Menyusun potongan suara menjadi satu rekaman. Tetap selesai walau penanda mulai
/// atau selesai hilang, misalnya karena Bluetooth terputus.
class VoiceReceiver {
  VoiceReceiver({required this.onClip, this.idle = const Duration(milliseconds: 1500)});
  final void Function(VoiceClip) onClip;
  final Duration idle;

  static const minBytes = VoiceClip.rate * 3 ~/ 10; // di bawah 0,3 detik = tidak sengaja
  static const maxBytes = VoiceClip.rate * 35; // alat berhenti sendiri di 30 detik

  final _buf = BytesBuilder(copy: true);
  Timer? _timer;

  void start() {
    _finish();
    _arm();
  }

  void add(List<int> data) {
    if (_buf.length + data.length > maxBytes) return;
    _buf.add(data);
    _arm();
  }

  void end([int? expected]) => _finish(expected);

  void _arm() {
    _timer?.cancel();
    _timer = Timer(idle, _finish);
  }

  void _finish([int? expected]) {
    _timer?.cancel();
    _timer = null;
    final pcm = _buf.takeBytes();
    if (pcm.length < minBytes) return;
    onClip(VoiceClip(pcm, lost: expected == null || expected <= pcm.length ? 0 : 1 - pcm.length / expected));
  }

  void dispose() {
    _timer?.cancel();
    _buf.clear();
  }
}
