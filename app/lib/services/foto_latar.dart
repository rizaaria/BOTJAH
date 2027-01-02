import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import '../theme.dart';
import 'notif.dart' show Notif;

/// Foto pengguna sebagai latar (Android, Foto.kt). Hanya di HP ini: tidak ikut ke akun dan tidak terlihat teman.
class FotoLatar {
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<Object?> _call(String m) async {
    if (!supported) return null;
    try {
      return await Notif.channel.invokeMethod<Object?>(m);
    } catch (e) {
      debugPrint('[Foto] $m: $e');
      return null;
    }
  }

  static Future<void> load() async {
    final b = await _call('fotoBaca');
    Backdrop.photo = b is Uint8List ? await read(b) : null;
  }

  /// true: terpasang, false: dibatalkan, null: fotonya tidak terbaca.
  static Future<bool?> pick() async {
    final b = await _call('fotoPilih');
    if (b == 'batal') return false;
    final p = b is Uint8List ? await read(b) : null;
    if (p == null) return null;
    Backdrop.photo = p;
    return true;
  }

  static Future<void> remove() async {
    Backdrop.photo = null;
    await _call('fotoHapus');
  }

  /// Warna lantai dan tulisan mengikuti rata-rata warna fotonya.
  static Future<Backdrop?> read(Uint8List bytes) async {
    try {
      final c = await ui.instantiateImageCodec(bytes, targetWidth: 16, targetHeight: 16);
      final img = (await c.getNextFrame()).image, d = (await img.toByteData())!;
      img.dispose();
      c.dispose();
      var r = 0, g = 0, b = 0;
      final n = d.lengthInBytes ~/ 4;
      for (var i = 0; i < n; i++) {
        r += d.getUint8(i * 4);
        g += d.getUint8(i * 4 + 1);
        b += d.getUint8(i * 4 + 2);
      }
      final avg = Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n);
      final dark = (.299 * r + .587 * g + .114 * b) / n < 140;
      return Backdrop('Fotoku', 1, avg, avg, Color.lerp(avg, const Color(0xFF000000), .3)!, id: Backdrop.photoId, english: 'My photo', dark: dark, image: MemoryImage(bytes));
    } catch (e) {
      debugPrint('[Foto] $e');
      return null;
    }
  }
}
