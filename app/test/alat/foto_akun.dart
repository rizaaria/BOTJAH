// Foto halaman masuk dan akun: flutter test --update-goldens test/alat/foto_akun.dart
import 'package:botjah_app/lang.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../akun_test.dart' show Hp, Awan;
import '../widget_test.dart' show openWith, reveal, settle, close;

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
  for (final kecil in [false, true]) {
    testWidgets('akun $kecil', (t) async {
      final k = kecil ? '_kecil' : '';
      Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('akun_$n$k.png'));
      final h = Hp(Awan());
      await openWith(t, h.account, h.sync, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'xp': 500}, size: kecil ? const Size(320, 568) : null, scale: kecil ? 1.4 : 1);
      if (kecil) await t.runAsync(() => Lang.i.set('en'));
      await settle(t);
      await foto('masuk');
      h.sync.relaunch = (f) => f();
      await reveal(t, find.byKey(const ValueKey('masuk')));
      await t.tap(find.byKey(const ValueKey('masuk')));
      await settle(t);
      await t.tap(find.text(kecil ? 'Settings' : 'Pengaturan').last);
      await settle(t);
      await reveal(t, find.text('ana@x.id'));
      await foto('pengaturan');
      await t.tap(find.text('ana@x.id'));
      await settle(t);
      await foto('panel');
      await reveal(t, find.text(kecil ? 'Privacy policy' : 'Kebijakan privasi'));
      await t.tap(find.text(kecil ? 'Privacy policy' : 'Kebijakan privasi'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await settle(t);
      await foto('privasi');
      await close(t);
      if (kecil) await t.runAsync(() => Lang.i.set('id'));
    });
  }
}
