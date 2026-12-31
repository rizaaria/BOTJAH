// Foto kartu, pengingat, dan wajah minum: flutter test --update-goldens test/alat/foto_minum.dart
import 'package:botjah_app/services/notif.dart';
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
  testWidgets('minum', (t) async {
    Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('minum_$n.png'));
    final link = await open(t, notif: Notif(supported: true), prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'minum_on': true, 'face_only': true});
    await settle(t);
    link.drink(3);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 900));
    await foto('muka');
    await reveal(t, find.byTooltip('Tambah segelas'));
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byTooltip('Tambah segelas'));
    }
    await settle(t);
    await foto('kartu');
    t.view.physicalSize = const Size(320, 568);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    await settle(t);
    await reveal(t, find.byTooltip('Tambah segelas'));
    await foto('kartu_kecil');
    await t.tap(find.textContaining('Diingatkan'));
    await settle(t);
    await foto('atur_kecil');
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await close(t);
  });
}
