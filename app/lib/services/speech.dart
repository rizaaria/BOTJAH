import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/botjah_device.dart';
import '../lang.dart';
import 'voice_clip.dart';

/// [speed] menaikkan nada; pembacaannya diperlambat sebesar itu supaya kecepatan bicaranya tetap wajar.
enum VoiceStyle {
  mungil(1.5),
  lucu(1.32),
  kalem(1.12);

  const VoiceStyle(this.speed);
  final double speed;
  String get label => switch (this) { mungil => tr('Mungil', 'Tiny'), lucu => tr('Lucu', 'Cute'), kalem => tr('Kalem', 'Calm') };
}

/// Teks menjadi suara BOTJAH, memakai mesin suara bawaan HP: gratis. Teksnya tidak keluar dari HP, kecuali pengguna memilih suara yang butuh internet.
class Speech {
  Speech({Future<Uint8List?> Function(String text, String lang)? engine, bool? supported})
      : _engine = engine,
        supported = supported ?? engine != null || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  static const channel = MethodChannel('botjah/notif');
  final Future<Uint8List?> Function(String, String)? _engine;
  final bool supported;

  VoiceStyle style = VoiceStyle.lucu;

  /// Pengisi suara per bahasa, dari [voices]. Tidak ada: dipilihkan yang terbaik tanpa internet.
  final Map<String, String> chosen = {};

  /// Yang tersedia di HP ini: (id, butuh internet).
  Future<List<(String, bool)>> voices(String lang) async {
    try {
      final l = await channel.invokeMethod<List<Object?>>('daftarSuara', lang).timeout(const Duration(seconds: 12));
      return [for (final v in l ?? const []) if (v is Map && v['id'] is String) (v['id'] as String, v['internet'] == true)];
    } catch (_) {
      return const [];
    }
  }

  Future<Uint8List?> _android(String text, String lang) => channel.invokeMethod<Uint8List>('ucapkan', {'teks': text, 'bahasa': lang, 'laju': 1.05 / style.speed, 'suara': chosen[lang]}).timeout(const Duration(seconds: 40));

  /// Buka pemasangan suara di HP. false bila tidak bisa dibuka.
  Future<bool> install() async {
    try {
      return await channel.invokeMethod<bool>('pasangSuara') == true;
    } catch (_) {
      return false;
    }
  }

  static const maxChars = 600;

  /// Tanpa emoji dan tanda format; berhenti di akhir kalimat bila terlalu panjang.
  static String speakable(String s) {
    var t = s
        .replaceAll(RegExp(r'https?://\S+'), '')
        .replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2190}-\u{2BFF}\u{FE0F}\u{200D}\u{20E3}\u{E0000}-\u{E007F}]', unicode: true), '')
        .replaceAll(RegExp(r'[*_#`>|~]'), ' ')
        .replaceAll(RegExp(r'\s*\n\s*'), '. ')
        .replaceAllMapped(RegExp(r'([.!?,:;])\s*\.'), (m) => m[1]!)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (t.length > maxChars) {
      t = t.substring(0, maxChars);
      final end = t.lastIndexOf(RegExp(r'[.!?]'));
      t = end > maxChars ~/ 2 ? t.substring(0, end + 1) : t;
    }
    return RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(t) ? t : '';
  }

  /// null bila HP tidak punya suara untuk bahasa ini.
  Future<VoiceClip?> say(String text, String lang) async {
    final t = speakable(text);
    if (!supported || t.isEmpty) return null;
    try {
      final wav = await (_engine ?? _android)(t, lang);
      return wav == null ? null : fromWav(wav, speed: style.speed);
    } catch (e) {
      debugPrint('[Bicara] $e');
      return null;
    }
  }

  /// WAV PCM 16-bit menjadi suara BOTJAH. [speed] di atas 1: diputar lebih cepat, jadi nadanya naik seperti suara kartun.
  /// Alat mendapat 8 kHz 8-bit, HP mendapat versi jernihnya.
  static VoiceClip? fromWav(Uint8List w, {double speed = 1}) {
    final b = ByteData.sublistView(w);
    if (w.length < 44 || String.fromCharCodes(w.take(4)) != 'RIFF') return null;
    var at = 12, rate = 0, channels = 1, bits = 0, start = 0, size = 0;
    while (at + 8 <= w.length) {
      final id = String.fromCharCodes(w.sublist(at, at + 4)), n = b.getUint32(at + 4, Endian.little);
      if (id == 'fmt ' && at + 24 <= w.length) {
        channels = b.getUint16(at + 10, Endian.little);
        rate = b.getUint32(at + 12, Endian.little);
        bits = b.getUint16(at + 22, Endian.little);
      }
      if (id == 'data') {
        start = at + 8;
        size = min(n, w.length - start); // sebagian mesin menulis ukuran 0 atau terlalu besar
        if (n == 0) size = w.length - start;
        break;
      }
      at += 8 + n + (n & 1);
    }
    if (rate < 8000 || rate > 48000 || bits != 16 || channels < 1 || size < 4) return null;
    final frame = channels * 2, count = size ~/ frame, fast = rate * speed;
    // Jumlah kumulatif: rata-rata sepanjang satu sampel keluaran, sekaligus penyaring nada tinggi
    final sum = Float64List(count + 1);
    for (var i = 0; i < count; i++) {
      sum[i + 1] = sum[i] + b.getInt16(start + i * frame, Endian.little);
    }
    double until(double x) {
      final i = min(x.floor(), count - 1);
      return sum[i] + (sum[i + 1] - sum[i]) * min(1, x - i);
    }

    (Float64List, double) shape(double to) {
      final step = fast / to, out = Float64List((count / step).floor());
      var peak = 1.0;
      for (var i = 0; i < out.length; i++) {
        out[i] = (until((i + 1) * step) - until(i * step)) / step;
        peak = max(peak, out[i].abs());
      }
      return (out, min(8.0, 30000 / peak));
    }

    final (low, gain) = shape(VoiceClip.rate.toDouble());
    final clearRate = min(48000, fast.round());
    final (high, loud) = shape(clearRate.toDouble());
    final n = high.length * 2, h = ByteData(44 + n);
    void tag(int at, String s) => h.buffer.asUint8List().setAll(at, s.codeUnits);
    tag(0, 'RIFF');
    h.setUint32(4, 36 + n, Endian.little);
    tag(8, 'WAVEfmt ');
    h
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, clearRate, Endian.little)
      ..setUint32(28, clearRate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    tag(36, 'data');
    h.setUint32(40, n, Endian.little);
    for (var i = 0; i < high.length; i++) {
      h.setInt16(44 + i * 2, (high[i] * loud).round().clamp(-32767, 32767), Endian.little);
    }
    return VoiceClip(Uint8List.fromList([for (final v in low) (v * gain / 256).round().clamp(-127, 127) + 128]), clear: h.buffer.asUint8List());
  }
}

/// Wajah BOTJAH sesudah menjawab, ditebak dari isi jawabannya.
MoodType moodOf(String answer) {
  final t = answer.toLowerCase();
  for (final (m, r) in _moods) {
    if (r.hasMatch(t)) return m;
  }
  return MoodType.happy;
}

final _moods = [
  (MoodType.sad, RegExp(r'😢|😭|🥺|😞|😔|💔|turut (sedih|berduka)|ikut sedih|maaf kamu|sorry (to hear|you)|that sounds (hard|tough)|pasti berat|semoga (cepat|lekas) sembuh', unicode: true)),
  (MoodType.love, RegExp(r'❤|🥰|😍|😘|💕|💖|🤗|sayang kamu|love you|peluk', unicode: true)),
  (MoodType.veryHappy, RegExp(r'🎉|🥳|🤩|✨|😆|selamat ya|hore|hebat banget|congrat|hooray|amazing', unicode: true)),
  (MoodType.wink, RegExp(r'😉|😜|😂|🤣|hehe|haha|wkwk|tebak', unicode: true)),
  (MoodType.sleepy, RegExp(r'😴|🌙|💤|selamat tidur|good night|sweet dreams', unicode: true)),
  (MoodType.hungry, RegExp(r'🍜|🍚|🍕|🍗|🍔|laper|lapar', unicode: true)),
  (MoodType.surprised, RegExp(r'😮|😲|🤯|😱|wow|wah!', unicode: true)),
];
