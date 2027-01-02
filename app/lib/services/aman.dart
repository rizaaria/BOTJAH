import 'package:flutter/foundation.dart';

/// Layanan dibangun ulang saat masuk atau keluar akun. Pekerjaan lama yang baru selesai sesudahnya tidak boleh bersuara lagi.
mixin Aman on ChangeNotifier {
  bool _mati = false;

  @override
  void notifyListeners() {
    if (!_mati) super.notifyListeners();
  }

  @override
  void dispose() {
    _mati = true;
    super.dispose();
  }
}
