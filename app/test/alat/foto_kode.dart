// Foto layar kode pairing: flutter test --update-goldens test/alat/foto_kode.dart
import 'package:botjah_app/services/ble_service.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../widget_test.dart' show open, settle, close, reveal;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final n = FontLoader('Nunito');
    for (final w in [500, 700, 900]) {
      n.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await n.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await Mesh.load('klasik', 'kucing');
  });
  Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('kode_$n.png'));
  void ubah(BleService b, {bool pairing = false, bool code = false}) {
    b
      ..pairing = pairing
      ..needsCode = code
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ..notifyListeners();
  }

  testWidgets('mulai', (t) async {
    final link = await open(t);
    t.view.physicalSize = const Size(320, 640);
    ubah(link.ble, pairing: true);
    await settle(t);
    await reveal(t, find.textContaining('6 angkanya'));
    await foto('mulai');
    await close(t);
  });

  testWidgets('pengaturan', (t) async {
    final link = await open(t, prefs: {'device_mac': 'AA:BB:CC:DD:EE:FF', 'botjah_name': 'Miko', 'face_only': true});
    t.view.physicalSize = const Size(320, 640);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    ubah(link.ble, code: true);
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('Masukkan kode'));
    await foto('pengaturan');
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await close(t);
  });
}
