// Foto aksesori dan permainan: flutter test --update-goldens test/alat/foto_main.dart
import 'dart:math';
import 'package:botjah_app/screens/dress_sheet.dart';
import 'package:botjah_app/screens/friend_chat_screen.dart';
import 'package:botjah_app/screens/home_screen.dart';
import 'package:botjah_app/screens/main_bareng.dart';
import 'package:botjah_app/services/permainan.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../widget_test.dart' show open, settle, close, read;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final n = FontLoader('Nunito');
    for (final w in [500, 700, 900]) {
      n.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await n.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await Mesh.load('klasik', 'kucing', 'pita', 'rok');
    await Mesh.load('klasik', 'kucing');
    await Mesh.load('kelinci', '', 'mahkota');
  });
  Future<void> foto(WidgetTester t, String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile('layar_main_$n.png'));

  testWidgets('aksesori dan permainan', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO', 'xp': 700, 'hiasan': 'pita', 'baju': 'rok', 'body_color': 'krem'});
    t.view.physicalSize = const Size(720, 1560);
    t.view.devicePixelRatio = 2;
    final s = read<Social>(t), c = t.element(find.byType(HomeScreen));
    await settle(t);
    await foto(t, 'beranda');
    showDress(c);
    await settle(t);
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -330));
    await settle(t);
    await foto(t, 'dandani');
    Navigator.pop(c);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    final f = s.friends.single;
    Navigator.push(c, MaterialPageRoute<void>(builder: (_) => FriendChatScreen(id: f.id)));
    await settle(t);
    s.playSuit(f, 1);
    await t.pump(const Duration(seconds: 2));
    final (w, d) = TebakGambar.practice(Random(4));
    s.sendDrawing(f, w, d);
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    await foto(t, 'obrolan');
    await t.tap(find.byTooltip('Main dan suara'));
    await settle(t);
    await foto(t, 'pilih');
    await t.tap(find.text('Suit'));
    await settle(t);
    await foto(t, 'suit');
    Navigator.of(t.element(find.byKey(const ValueKey('tangan-0')))).pop();
    await settle(t);
    Navigator.push(t.element(find.byType(FriendChatScreen)), MaterialPageRoute<void>(builder: (_) => DrawScreen(f.id)));
    await settle(t);
    await t.tap(find.byType(FilledButton).first);
    await settle(t);
    await t.timedDrag(find.byKey(const ValueKey('kertas')), const Offset(90, 60), const Duration(milliseconds: 300));
    await settle(t);
    await foto(t, 'gambar');
    await close(t);
  });
}
