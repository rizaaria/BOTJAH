// Foto layar pasangan: flutter test --update-goldens test/alat/foto_pasangan.dart
import 'package:botjah_app/services/social.dart';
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
    await Mesh.load('beruang', 'beruang');
  });
  testWidgets('pasangan', (t) async {
    Future<void> foto(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('pasangan_$n.png'));
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko', 'face_only': true});
    final s = read<Social>(t);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    final f = s.friends.single;
    s.askCouple(f);
    await t.pump(const Duration(seconds: 2));
    s.setSince(f, DateTime(2024, 8, 17));
    for (final (i, a) in const [(1, ('Pantai, sambil bakar jagung.', 'Yang penting bareng kamu.')), (2, (null, 'Rahasia')), (3, ('Bakso', null))]) {
      f.answers[s.questionDay - i] = a;
    }
    link.coupleAction(0, 'Piko');
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 1500));
    await foto('muka');
    await t.pump(const Duration(seconds: 6));
    await t.tap(find.text('Teman'));
    await settle(t);
    await foto('kartu');
    await reveal(t, find.text('Ajak minum'));
    await foto('kartu2');
    await reveal(t, find.textContaining('Lihat jawaban'));
    await t.tap(find.textContaining('Lihat jawaban'));
    await settle(t);
    await foto('riwayat');
    await t.pageBack();
    await settle(t);
    t.view.physicalSize = const Size(320, 568);
    t.platformDispatcher.textScaleFactorTestValue = 1.4;
    await settle(t);
    await reveal(t, find.text('Ajak minum'));
    await foto('kecil');
    await reveal(t, find.textContaining('bersama'));
    await t.tap(find.textContaining('bersama'));
    await settle(t);
    await foto('tanggal_kecil');
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await close(t);
  });
}
