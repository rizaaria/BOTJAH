import 'dart:async';
import 'dart:convert';
import 'package:botjah_app/screens/ai_chats_screen.dart';
import 'package:botjah_app/services/ai_chat.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:botjah_app/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show FakeKeys, open, settle, close, read, reveal, jawab, isi;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
    await Mesh.load('beruang', 'beruang');
  });

  Future<AiService> ai([Future<http.Response> Function(http.Request)? f]) async {
    final a = AiService(client: MockClient(f ?? (_) async => jawab(isi('ya'))), keys: FakeKeys('gsk_rahasia'));
    await a.load();
    return a;
  }

  test('riwayat tersimpan, catatan kesalahan tidak, dan obrolan lama dilanjutkan dengan ingatannya', () async {
    SharedPreferences.setMockInitialValues({'ai_provider': 'groq'});
    final a = await ai(), c = a.chat;
    await a.add(c, const AiMsg('Namaku Riko', me: true));
    await a.add(c, const AiMsg('Halo Riko'));
    await a.add(c, const AiMsg('Tidak bisa menghubungi Groq', note: true));
    a.newChat();
    await a.add(a.chat, const AiMsg('yang kedua', me: true));

    late List sent;
    final b = await ai((r) async {
      sent = (jsonDecode(r.body) as Map)['messages'] as List;
      return jawab(isi('Riko'));
    });
    expect(b.chats.map((c) => (c.title, c.msgs.length)), [('yang kedua', 1), ('Namaku Riko', 2)]);
    expect(b.chat.msgs, isEmpty);
    b.openChat(b.chats.last);
    await b.ask('siapa aku?');
    expect(sent.skip(1).map((m) => (m as Map)['content']), ['Namaku Riko', 'Halo Riko', 'siapa aku?']);
    b.newChat();
    await b.ask('baru');
    expect(sent.length, 2, reason: 'obrolan baru tidak membawa isi obrolan lain');
    b.openChat(b.chats.last);
    await b.configure(provider: AiProvider.groq);
    await b.ask('x');
    expect(sent.length, 2, reason: 'ganti AI: isi lama tidak ikut terkirim');
  });

  test('batas jumlah, hapus, dan data rusak', () async {
    SharedPreferences.setMockInitialValues({'ai_chats': '[{"i":1}]'});
    final a = await ai();
    expect(a.chats, isEmpty);
    for (var i = 0; i < AiChat.maxChats + 5; i++) {
      a.newChat();
      await a.add(a.chat, AiMsg('obrolan $i', me: true));
    }
    for (var i = 0; i < AiChat.maxMsgs + 5; i++) {
      await a.add(a.chat, AiMsg('p$i'));
    }
    expect((a.chats.length, a.chat.msgs.length, a.chat.title), (AiChat.maxChats, AiChat.maxMsgs, 'obrolan 54'));
    final c = a.chat;
    await a.deleteChat(c);
    await a.add(c, const AiMsg('jawaban telat'));
    expect(a.chats.contains(c), isFalse);
    expect(AiChat.titleFrom('🐱' * 80), '${'🐱' * 60}...');
    await a.deleteAll();
    expect((await ai()).chats, isEmpty);
  });

  testWidgets('obrolan: baru, lanjutkan, jawaban tidak salah tempat, hapus', (t) async {
    final wait = <Completer<http.Response>>[];
    final a = AiService(client: MockClient((_) => (wait..add(Completer())).last.future), keys: FakeKeys('gsk_x'))..provider = AiProvider.groq;
    await open(t, prefs: {'device_mac': 'DEMO'}, ai: a);
    await a.load();
    a.provider = AiProvider.groq;
    await settle(t);
    await reveal(t, find.textContaining('Ngobrol dengan'));
    await t.tap(find.textContaining('Ngobrol dengan'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('pesan-ai')), 'pertama');
    await t.tap(find.byIcon(Icons.send_rounded));
    await settle(t);
    // Pindah ke obrolan baru selagi jawabannya ditunggu
    await t.tap(find.byTooltip('Obrolan baru'));
    await settle(t);
    expect(find.text('pertama'), findsNothing);
    wait.single.complete(jawab(isi('jawaban satu')));
    await settle(t);
    expect(find.text('jawaban satu'), findsNothing);
    await t.pageBack();
    await settle(t);
    expect(find.byType(AiChatsScreen), findsOneWidget);
    expect(find.text('jawaban satu'), findsOneWidget);
    await t.tap(find.text('pertama'));
    await settle(t);
    expect(find.text('jawaban satu'), findsOneWidget);
    await t.pageBack();
    await settle(t);
    await t.tap(find.byTooltip('Atur obrolan'));
    await settle(t);
    await t.tap(find.text('Hapus'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await settle(t);
    expect(find.text('pertama'), findsNothing);
    expect(a.chats, isEmpty);
    await close(t);
  });

  testWidgets('kontak: cari, akhiri pasangan, hapus teman', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO'});
    final s = read<Social>(t);
    await t.tap(find.text('Teman'));
    await settle(t);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    s.askCouple(s.friends.single);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    expect(s.partner, isNotNull);
    await t.tap(find.descendant(of: find.byType(Segments), matching: find.text('Teman')));
    await settle(t);
    await reveal(t, find.text('Kontak teman (1)'));
    await t.tap(find.text('Kontak teman (1)'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('cari-teman')), 'zz');
    await settle(t);
    expect(find.text('Tidak ada teman dengan nama itu.'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('cari-teman')), 'PIK');
    await settle(t);
    await t.tap(find.byKey(const ValueKey('kontak-Piko')));
    await settle(t);
    await reveal(t, find.text('Akhiri status pasangan'));
    await t.tap(find.text('Akhiri status pasangan'));
    await settle(t);
    await t.tap(find.text('Batal'));
    await settle(t);
    expect(s.partner, isNotNull);
    await t.tap(find.text('Akhiri status pasangan'));
    await settle(t);
    await t.tap(find.text('Akhiri'));
    await settle(t);
    expect((s.partner, s.friends.length), (null, 1));
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    await reveal(t, find.text('Hapus teman'));
    await t.tap(find.text('Hapus teman'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await settle(t);
    expect(s.friends, isEmpty);
    expect(find.text('Belum ada teman'), findsOneWidget);
    await close(t);
  });
}
