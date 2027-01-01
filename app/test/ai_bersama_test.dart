import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/ble_types.dart';
import 'package:botjah_app/services/updates.dart';
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show FakeKeys, open, settle, close, reveal, jawab, isi;

const url = 'https://botjah-ai.contoh.workers.dev';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });

  test('aturan di perantara sama dengan di aplikasi', () {
    final js = File('../server/ai/prompt.js').readAsStringSync().replaceAll('\r\n', '\n');
    expect(js.split('export default `').last, '${AiService.systemPrompt}`;\n');
  });

  test('kunci Groq tidak ada di kode', () {
    final key = RegExp(r'gsk_[A-Za-z0-9]{20,}');
    for (final d in ['lib', 'test', 'assets', 'android/app/src', '../server', '../pembaruan']) {
      for (final f in Directory(d).listSync(recursive: true).whereType<File>()) {
        expect(key.hasMatch(latin1.decode(f.readAsBytesSync())), isFalse, reason: f.path);
      }
    }
  });

  test('dipakai dari awal, tanpa kunci, dan tidak menimpa pilihan sendiri', () async {
    SharedPreferences.setMockInitialValues({});
    final sent = <http.Request>[];
    final a = AiService(
      keys: FakeKeys('gsk_rahasia'),
      client: MockClient((r) async {
        sent.add(r);
        return r.url.path.endsWith('transcriptions') ? jawab({'text': 'halo'}) : jawab(isi('hai'));
      }),
    );
    await a.load();
    expect((a.provider, a.ready), (AiProvider.off, false));
    a.sharedUrl = url;
    expect((a.provider, a.ready, a.canHear), (AiProvider.bersama, true, true));
    await a.ask('apa kabar?');
    await a.transcribe(VoiceClip.meow());
    expect(sent.map((r) => '${r.url}'), ['$url/chat/completions', '$url/audio/transcriptions']);
    expect(sent.any((r) => r.headers.keys.any((k) => k.toLowerCase() == 'authorization')), isFalse);
    expect((jsonDecode(sent.first.body) as Map), {'messages': [{'role': 'user', 'content': 'apa kabar?'}], 'lang': 'id'});
    a.sharedUrl = null;
    expect(a.provider, AiProvider.off);
    await a.configure(provider: AiProvider.groq);
    a.sharedUrl = url;
    expect(a.provider, AiProvider.groq);
    final b = AiService(keys: FakeKeys('gsk_x'))..sharedUrl = url;
    await b.load();
    expect(b.provider, AiProvider.groq);
  });

  test('pesan saat jatah habis dan saat perantara dilepas', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AiService(keys: FakeKeys(), client: MockClient((_) async => jawab({'error': 429}, 429)))..sharedUrl = url;
    await expectLater(a.ask('x'), throwsA(predicate((e) => '$e'.contains('jatah hari ini habis'))));
    await a.configure(provider: AiProvider.bersama);
    a.sharedUrl = null;
    await expectLater(a.ask('x'), throwsA(predicate((e) => '$e'.contains('tidak tersedia'))));
  });

  test('alamat dari katalog hanya https', () async {
    for (final (v, ok) in [('$url/', true), ('', false), ('http://a.com', false), ('https://a:b@c.com', false), ('bukan', false)]) {
      SharedPreferences.setMockInitialValues({'katalog': jsonEncode({'ai': v})});
      final u = Updates(enabled: false);
      await u.load();
      expect(u.ai, ok ? url : null, reason: v);
    }
  });

  test('BOTJAH virtual: selesai bicara lalu senang, menu dan rekaman tidak diganggu', () {
    var now = DateTime(2027, 1, 4, 9);
    final v = VirtualBotjah(clock: () => now)..start();
    v.ai(aiThinking, 0);
    expect(v.mood, MoodType.thinking);
    v.ai(aiAnswer, 3);
    now = now.add(const Duration(seconds: 2));
    v.tick();
    expect(v.mood, MoodType.talking);
    now = now.add(const Duration(seconds: 1));
    v.tick();
    expect(v.mood, MoodType.happy);
    v.tapEar(Ear.both);
    v.ai(aiThinking, 0);
    expect(v.screen, LcdScreen.menu);
    v.dispose();
  });

  testWidgets('mengetik: BOTJAH mikir, lalu bicara atau bingung', (t) async {
    var wait = Completer<http.Response>();
    final a = AiService(keys: FakeKeys(), client: MockClient((_) => wait.future))..sharedUrl = url;
    final link = await open(t, prefs: {'device_mac': 'DEMO'}, ai: a);
    await reveal(t, find.textContaining('Ngobrol dengan'));
    await t.tap(find.textContaining('Ngobrol dengan'));
    await settle(t);
    expect(find.textContaining('dikirim ke AI Groq'), findsOneWidget);
    Future<void> kirim(String s) async {
      await t.enterText(find.byKey(const ValueKey('pesan-ai')), s);
      await t.tap(find.byIcon(Icons.send_rounded));
      await settle(t);
    }

    await kirim('halo');
    expect(link.device.mood, MoodType.thinking);
    wait.complete(jawab(isi('Hai juga!')));
    await settle(t);
    expect((link.device.mood, link.virtual.popup), (MoodType.talking, null));
    wait = Completer()..complete(jawab({}, 502));
    await kirim('lagi');
    expect(link.device.mood, MoodType.confused);
    await close(t);
  });
}
