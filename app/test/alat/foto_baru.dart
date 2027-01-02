// Foto halaman Wi-Fi, suara, notifikasi, dan janji: flutter test --update-goldens test/alat/foto_baru.dart
import 'package:botjah_app/lang.dart';
import 'package:botjah_app/main.dart';
import 'package:botjah_app/screens/vow_sheet.dart';
import 'package:botjah_app/screens/wifi_screen.dart';
import 'package:botjah_app/services/botjah_link.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/speech.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../widget_test.dart' show open, settle, close, reveal, read;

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
  testWidgets('baru', (t) async {
    Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('baru_$n.png'));
    await open(t, notif: Notif(supported: true)..on = true, speech: Speech(engine: (_, __) async => null), prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'face_only': true});
    final s = read<Social>(t), link = read<BotjahLink>(t);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    final f = s.friends.single;
    for (final kecil in [false, true]) {
      if (kecil) {
        await t.runAsync(() => Lang.i.set('en'));
        t.view.physicalSize = const Size(320, 568);
        t.platformDispatcher.textScaleFactorTestValue = 1.4;
      }
      await settle(t);
      final k = kecil ? '_kecil' : '';
      await t.tap(find.text(kecil ? 'Settings' : 'Pengaturan').last);
      await settle(t);
      for (final (n, label) in [('ai', 'AI'), ('notif', kecil ? 'Notifications' : 'Notifikasi')]) {
        await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
        await settle(t);
        await reveal(t, find.text(label));
        await t.tap(find.text(label));
        await settle(t);
        await foto('$n$k');
        await t.pageBack();
        await settle(t);
      }
      final nav = Navigator.of(t.element(find.byType(AppRoot)));
      nav.push(MaterialPageRoute<void>(builder: (_) => const WifiScreen()));
      await settle(t);
      link.scanWifi();
      await t.pump(const Duration(seconds: 2));
      link.joinWifi(link.networks.first.name, 'rahasia123');
      await t.pump(const Duration(seconds: 3));
      await settle(t);
      await foto('wifi$k');
      nav.pop();
      await settle(t);
      showVow(nav.context, f);
      await settle(t);
      final a = await t.startGesture(t.getCenter(find.byKey(const ValueKey('telinga-kiri'))), pointer: 21);
      final b = await t.startGesture(t.getCenter(find.byKey(const ValueKey('telinga-kanan'))), pointer: 22);
      await t.pump();
      await t.pump(const Duration(milliseconds: 1600));
      await foto('janji$k');
      await a.up();
      await b.up();
      nav.pop();
      await settle(t);
    }
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await close(t);
    await t.runAsync(() => Lang.i.set('id'));
  });
}
