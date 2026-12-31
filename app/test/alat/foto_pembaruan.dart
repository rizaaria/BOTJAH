// Foto layar pembaruan dan latar tambahan: flutter test --update-goldens test/alat/foto_pembaruan.dart
import 'dart:io';
import 'package:botjah_app/services/updates.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import '../widget_test.dart' show open, settle, close;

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
  testWidgets('pembaruan', (t) async {
    Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('pembaruan_$n.png'));
    final kat = File('../pembaruan/katalog.json').readAsStringSync().replaceFirst('"versi": "$appVersion"', '"versi": "9.0.0"');
    final u = Updates(client: MockClient((_) async => http.Response(kat, 200)));
    await open(t, updates: u, prefs: {'device_mac': 'AA:BB', 'botjah_name': 'Miko', 'xp': 3000, 'latar': 'permen', 'device_info': ['1', '10', '177', '194', '211', '228', '245', '4', '2']});
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await foto('beranda');
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -900));
    await settle(t);
    await foto('latar');
    Navigator.of(t.element(find.text('Permen'))).pop();
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await foto('ada');
    u.progress = .42;
    u.notifyListeners();
    await t.pump(const Duration(seconds: 1));
    t.view.physicalSize = const Size(640, 1136);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    await settle(t);
    await foto('kirim_kecil');
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await close(t);
  });
}
