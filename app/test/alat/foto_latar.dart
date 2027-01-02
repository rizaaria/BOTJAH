// Beranda dan Dandani dengan latar foto: flutter test --update-goldens test/alat/foto_latar.dart
import 'dart:io';
import 'package:botjah_app/services/foto_latar.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/theme.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../widget_test.dart' show open, settle, close, reveal;

void main() {
  const berkas = String.fromEnvironment('FOTO');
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
  testWidgets('latar', (t) async {
    Backdrop.photo = await t.runAsync<Backdrop?>(() async => await FotoLatar.read(await File(berkas).readAsBytes()));
    await open(t, notif: Notif(supported: true), prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'latar': 'foto'});
    final c = t.element(find.byType(Scaffold).first);
    await t.runAsync(() async {
      await precacheImage(Backdrop.photo!.image!, c);
      await precacheImage(ResizeImage(Backdrop.photo!.image!, width: 220), c);
    });
    await settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('latar_beranda.png'));
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await reveal(t, find.byKey(const ValueKey('latar-foto')));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('latar_dandani.png'));
    await close(t);
  });
}
