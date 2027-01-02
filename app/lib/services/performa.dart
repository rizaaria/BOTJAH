import 'aman.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Animasi hemat menyala dari awal supaya ringan di semua HP. Tampilannya sama, hanya gerakannya
/// lebih jarang digambar. Yang ingin lebih halus menyalakannya di Pengaturan.
class Performa extends ChangeNotifier with Aman {
  static bool light = true; // dibaca langsung oleh animasi
  bool get smooth => !light;

  Future<void> load() async {
    light = (await SharedPreferences.getInstance()).getBool('animasi_hemat') ?? true;
    notifyListeners();
  }

  Future<void> setSmooth(bool v) async {
    light = !v;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('animasi_hemat', light);
  }
}
