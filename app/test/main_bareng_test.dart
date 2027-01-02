import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:botjah_app/models/aksesori.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/screens/friend_chat_screen.dart';
import 'package:botjah_app/screens/home_screen.dart';
import 'package:botjah_app/screens/main_bareng.dart';
import 'package:botjah_app/services/permainan.dart';
import 'package:botjah_app/services/progress.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart' hide Badge;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'social_test.dart' show Hub, Orang, wait;
import 'widget_test.dart' show open, settle, close, read, reveal;

void main() {
  test('suit: aturan menang dan isi yang rusak', () {
    expect([for (var a = 0; a < 3; a++) [for (var b = 0; b < 3; b++) Suit(a, b).result]], [[0, 1, -1], [-1, 0, 1], [1, -1, 0]]);
    expect((Suit.parse('2,').mine, Suit.parse('2,').done, Suit.parse('9,x').mine, Suit.parse('').theirs), (2, false, null, null));
    expect(Suit.parse(const Suit(null, 1).text).theirs, 1);
  });

  test('coretan: utuh setelah dikirim, kecil, dan kiriman rusak ditolak', () {
    final r = Random(1), c = Coretan();
    for (var i = 0; i < 400 && !c.full; i++) {
      c.start(i % 6, r.nextInt(256), r.nextInt(256));
      for (var k = 0; k < 300; k++) {
        c.move(r.nextInt(400) - 50, r.nextInt(256));
      }
    }
    expect((c.full, c.points <= Coretan.maxPoints + 1, c.encode().length < 5000), (true, true, true));
    final d = Coretan.parse(c.encode())!;
    expect([for (final l in d.lines) (l.$1, l.$2.toString())], [for (final l in c.lines) (l.$1, l.$2.toString())]);
    for (final x in [null, 5, '', '%%%', 'A' * 6000, base64.encode([0]), base64.encode([9, 1, 1, 1]), base64.encode([0, 5, 1, 1]), base64.encode([0, 0])]) {
      expect(Coretan.parse(x), isNull, reason: '$x');
    }
    for (var i = 0; i < 2000; i++) {
      Coretan.parse(base64.encode([for (var k = 0; k < r.nextInt(60); k++) r.nextInt(8)])); // tidak boleh melempar galat
    }
  });

  test('tebak gambar: pilihan tetap dan memuat jawabannya', () {
    for (var i = 0; i < 200; i++) {
      final g = TebakGambar(i % TebakGambar.words.length, const [], ''), o = g.options('id$i');
      expect((o.length, o.toSet().length, o.contains(g.word), g.options('id$i').toString() == o.toString()), (6, 6, true, true));
    }
    final g = TebakGambar.parse(const TebakGambar(3, [5], 'AQID').text);
    expect((g.word, g.guesses.single, g.drawing, g.done, g.guess(3).solved, g.guess(4).done, g.guess(4).solved), (3, 5, 'AQID', false, true, true, false));
    for (var i = 0; i < 20; i++) {
      final (w, c) = TebakGambar.practice(Random(i));
      expect((w < TebakGambar.words.length, Coretan.parse(c.encode()) != null), (true, true));
    }
  });

  group('dua HP', () {
    late Hub hub;
    late Orang a, b;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      hub = Hub();
      a = Orang(hub);
      b = Orang(hub);
      await a.open('Ana');
      await b.open('Budi');
      final i = await a.s.createInvite();
      await b.s.join(i.code);
      await wait();
      await a.s.accept(a.s.requests.single);
      await wait();
    });
    tearDown(() {
      a.s.dispose();
      b.s.dispose();
    });

    test('suit, gambar, aksesori, dan simpanan', () async {
      final fa = a.s.friends.single, fb = b.s.friends.single;
      expect((a.s.canPlay(fa), b.s.canPlay(fb)), (true, true));
      a.events.clear();
      b.events.clear();
      a.s.playSuit(fa, 0);
      await wait();
      final m = b.s.messages(fb).last;
      expect((m.kind, Suit.parse(m.text).mine, Suit.parse(m.text).theirs, fb.unread, b.events.last), ('suit', null, 0, 1, 'suit'));
      b.s.answerSuit(fb, m, 2);
      b.s.answerSuit(fb, m, 1); // tidak bisa diganti
      await wait();
      expect((Suit.parse(a.s.messages(fa).last.text).result, Suit.parse(m.text).result, fa.won, fa.lost, fb.won, fb.lost), (-1, 1, 0, 1, 1, 0));
      expect(a.events.last, 'play');

      final (w, c) = TebakGambar.practice(Random(2));
      b.s.sendDrawing(fb, w, c);
      await wait();
      final g = a.s.messages(fa).last;
      expect((g.kind, TebakGambar.parse(g.text).drawing == c.encode()), ('draw', true));
      a.s.guessDrawing(fa, g, w == 0 ? 1 : 0);
      await wait();
      expect(TebakGambar.parse(b.s.messages(fb).last.text).done, false); // menunggu tebakan terakhir
      a.s.guessDrawing(fa, g, w);
      await wait();
      expect((TebakGambar.parse(b.s.messages(fb).last.text).solved, TebakGambar.parse(b.s.messages(fb).last.text).guesses.length), (true, 2));
      expect((a.s.progress.count(Act.play), b.s.progress.count(Act.play)), (2, 2));

      for (var i = 0; i < 15; i++) {
        b.s.sendDrawing(fb, w, c);
      }
      await wait();
      int berisi(Iterable<SocialMsg> l) => l.where((m) => m.kind == 'draw' && TebakGambar.parse(m.text).drawing.isNotEmpty).length;
      expect((berisi(b.s.messages(fb)), berisi(a.s.messages(fa))), (Social.keptDrawings, Social.keptDrawings));

      await a.s.device.setLook(hat: 'pita', outfit: 'rok');
      await wait();
      expect((fb.hat, fb.outfit), ('pita', 'rok'));
      await b.s.saveNow();
      final f = Friend.fromJson(jsonDecode(jsonEncode(fb.toJson())) as Map);
      expect((f.hat, f.outfit, f.won, f.plays), ('pita', 'rok', 1, true));
    });
  });

  test('simpanan lama tanpa aksesori tetap terbaca', () {
    final j = jsonDecode(jsonEncode(Friend(id: 'x', pub: Uint8List(32), name: 'A').toJson())) as Map;
    for (final k in ['ht', 'of', 'wn', 'ls', 'pl']) {
      j.remove(k);
    }
    final f = Friend.fromJson(j);
    expect((f.hat, f.outfit, f.won, f.plays), ('', '', 0, false));
  });

  testWidgets('semua aksesori punya bentuk 3D untuk tiap telinga, dan file cetaknya ada', (t) async {
    await t.runAsync(() async {
      for (final e in BotjahDevice.earNames.keys) {
        final polos = await Mesh.load(e, 'kucing');
        expect(polos.kind.reduce(max), 2);
        for (final a in Aksesori.all) {
          final m = await Mesh.load(e, '', a.outfit ? '' : a.id, a.outfit ? a.id : '');
          expect((m.kind.reduce(max), m.points < 65536), (a.outfit ? 5 : 2 + a.colors.length, true), reason: '$e ${a.id}');
        }
      }
    });
    final stl = Directory('../3D Design/BOTJAH_Cangkang/STL_aksesori').listSync().map((f) => f.uri.pathSegments.last).toSet();
    for (final a in Aksesori.all) {
      expect(stl.any((f) => f.startsWith(a.id)), true, reason: a.id);
    }
  });

  testWidgets('aksesori: yang terkunci tidak bisa dipakai, sisanya tersimpan', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO', 'xp': 0});
    final d = read<BotjahDevice>(t);
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await reveal(t, find.byKey(const ValueKey('aksesori-pita')));
    await t.tap(find.byKey(const ValueKey('aksesori-pita')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('aksesori-mahkota')), warnIfMissed: false);
    await settle(t);
    expect((d.hat, d.outfit, find.text('Mahkota · Level 8').evaluate().length), ('pita', '', 1));
    expect((await SharedPreferences.getInstance()).getString('hiasan'), 'pita');
    await t.tap(find.byKey(const ValueKey('aksesori-pita')));
    await settle(t);
    expect(d.hat, '');
    await close(t);
  });

  testWidgets('main dengan teman latihan dari layar obrolan', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO'});
    final s = read<Social>(t);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    final f = s.friends.single;
    Navigator.push(t.element(find.byType(HomeScreen)), MaterialPageRoute<void>(builder: (_) => FriendChatScreen(id: f.id)));
    await settle(t);
    await t.tap(find.byTooltip('Main dan suara'));
    await settle(t);
    await t.tap(find.text('Suit'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('tangan-0')));
    await settle(t);
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    expect(Suit.parse(s.messages(f).single.text).done, true);

    await t.tap(find.byTooltip('Main dan suara'));
    await settle(t);
    await t.tap(find.text('Tebak gambar'));
    await settle(t);
    await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('kata-')).first);
    await settle(t);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Kirim gambar')).onPressed, isNull);
    await t.timedDrag(find.byKey(const ValueKey('kertas')), const Offset(90, 60), const Duration(milliseconds: 300));
    await settle(t);
    await t.timedDrag(find.byKey(const ValueKey('kertas')), const Offset(-60, 60), const Duration(milliseconds: 300));
    await settle(t);
    await t.tap(find.byTooltip('Urungkan'));
    await settle(t);
    await t.tap(find.text('Kirim gambar'));
    await settle(t);
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    final punyaku = s.messages(f).where((m) => m.kind == 'draw' && m.me).single, punyanya = s.messages(f).last;
    expect((Coretan.parse(TebakGambar.parse(punyaku.text).drawing)!.lines.length, TebakGambar.parse(punyaku.text).done), (1, true));
    final g = TebakGambar.parse(punyanya.text);
    await reveal(t, find.byKey(ValueKey('tebak-${g.word}')));
    await t.tap(find.byKey(ValueKey('tebak-${g.word}')));
    await settle(t);
    expect((TebakGambar.parse(punyanya.text).solved, find.text('Benar, ${TebakGambar.wordOf(g.word)}!').evaluate().length, find.byType(GameBubble).evaluate().isNotEmpty), (true, 1, true));
    await t.pump(const Duration(seconds: 5));
    await close(t);
  });
}
