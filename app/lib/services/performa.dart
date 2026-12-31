import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notif.dart';

/// Animasi hemat untuk HP lemah. Tampilannya sama, hanya gerakannya lebih jarang digambar.
class Performa extends ChangeNotifier {
  static bool light = false; // dibaca langsung oleh animasi
  bool get on => light;

  /// Menyala sendiri di HP ber-RAM 3 GB ke bawah, sampai pengguna memilih sendiri.
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    var v = p.getBool('animasi_hemat');
    if (v == null && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        v = await Notif.channel.invokeMethod<bool>('hpLemah');
      } catch (_) {}
    }
    light = v ?? false;
    notifyListeners();
  }

  Future<void> set(bool v) async {
    light = v;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('animasi_hemat', v);
  }
}
