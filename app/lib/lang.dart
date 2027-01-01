import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bahasa aplikasi. Semua tulisan ditulis berpasangan di tempatnya: tr('Indonesia', 'English').
class Lang extends ChangeNotifier {
  Lang._();
  static final i = Lang._();
  static bool en = false;
  static const names = {'id': 'Bahasa Indonesia', 'en': 'English'};
  static String get code => en ? 'en' : 'id';

  Future<void> load() async {
    en = (await SharedPreferences.getInstance()).getString('bahasa') == 'en';
    notifyListeners();
  }

  Future<void> set(String code) async {
    if (code == Lang.code) return;
    en = code == 'en';
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString('bahasa', code);
  }
}

String tr(String id, String en) => Lang.en ? en : id;

List<String> get shortDays => Lang.en ? const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'] : const ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
List<String> get longDays => Lang.en ? const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'] : const ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
List<String> get longMonths => Lang.en
    ? const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
    : const ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
