import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/botjah_device.dart';
import 'voice_clip.dart';

/// Teks menjadi suara BOTJAH, memakai mesin suara bawaan HP: gratis, tanpa internet, teksnya tidak keluar dari HP.
class Speech {
  Speech({Future<Uint8List?> Function(String text, String lang)? engine, bool? supported})
      : _engine = engine ?? _android,
        supported = supported ?? engine != null || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  static const channel = MethodChannel('botjah/notif');
  final Future<Uint8List?> Function(String, String) _engine;
  final bool supported;

  static Future<Uint8List?> _android(String text, String lang) => channel.invokeMethod<Uint8List>('ucapkan', {'teks': text, 'bahasa': lang}).timeout(const Duration(seconds: 40));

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
      final wav = await _engine(t, lang);
      return wav == null ? null : fromWav(wav);
    } catch (e) {
      debugPrint('[Bicara] $e');
      return null;
    }
  }

  /// WAV PCM 16-bit menjadi format speaker alat: 8 kHz, 8-bit, mono, dikeraskan.
  static VoiceClip? fromWav(Uint8List w) {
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
    final frame = channels * 2, count = size ~/ frame;
    // Jumlah kumulatif: rata-rata sepanjang satu sampel keluaran, sekaligus penyaring nada tinggi
    final sum = Float64List(count + 1);
    for (var i = 0; i < count; i++) {
      sum[i + 1] = sum[i] + b.getInt16(start + i * frame, Endian.little);
    }
    final step = rate / VoiceClip.rate, n = (count / step).floor(), out = Float64List(n);
    var peak = 1.0;
    for (var i = 0; i < n; i++) {
      final a = (i * step).floor(), z = min(count, max(a + 1, ((i + 1) * step).ceil()));
      out[i] = (sum[z] - sum[a]) / (z - a);
      peak = max(peak, out[i].abs());
    }
    final gain = min(8.0, 30000 / peak) / 256;
    return VoiceClip(Uint8List.fromList([for (final v in out) (v * gain).round().clamp(-127, 127) + 128]));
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
