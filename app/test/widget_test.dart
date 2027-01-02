import 'package:botjah_app/main.dart';
import 'package:botjah_app/screens/play_screens.dart';
import 'package:botjah_app/models/alarm_model.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/botjah_link.dart';
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:botjah_app/services/account.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/inbox.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:botjah_app/services/performa.dart';
import 'package:botjah_app/services/progress.dart' hide Badge;
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/speech.dart';
import 'package:botjah_app/services/sync.dart';
import 'package:botjah_app/services/updates.dart';
import 'package:botjah_app/services/water.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'social_test.dart' show FakeRelay, Hub, MemSeed;
import 'package:botjah_app/widgets/cat_face.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeKeys implements KeyStore {
  String? v;
  FakeKeys([this.v]);
  @override
  Future<String?> read() async => v;
  @override
  Future<void> write(String? x) async => v = x;
}

final played = <Uint8List>[];

http.Response jawab(Object o, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), code);
Map<String, Object> isi(String t) => {
      'choices': [
        {
          'message': {'role': 'assistant', 'content': t}
        }
      ]
    };

Future<BotjahLink> open(WidgetTester t, {Map<String, Object> prefs = const {}, AiService? ai, Notif? notif, Updates? updates, Speech? speech, Account? account, Sync? sync}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final device = BotjahDevice();
  await device.load();
  final progress = Progress();
  await progress.load();
  await updates?.load();
  final water = Water();
  await water.load();
  final social = Social(device: device, progress: progress, seed: MemSeed(), relay: (_) => FakeRelay(Hub()));
  await t.pumpWidget(botjahProviders(device,
      ai: ai ?? AiService(keys: FakeKeys()), progress: progress, social: social, notif: notif, updates: updates, water: water, speech: speech, account: account, sync: sync, inbox: Inbox(play: (w) async => played.add(w)), child: const BotjahApp()));
  await t.pump();
  return t.element(find.byType(AppRoot)).read<BotjahLink>();
}

/// Dengan login.
Future<BotjahLink> openWith(WidgetTester t, Account account, Sync sync, {Map<String, Object> prefs = const {}, Size? size, double scale = 1}) async {
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final l = await open(t, prefs: prefs, account: account, sync: sync);
  if (size != null) t.view.physicalSize = size;
  return l;
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

final body = find.byKey(const ValueKey('b3d'));
Offset ear(WidgetTester t, Ear e) => t.getTopLeft(body) + t.state<Botjah3DState>(body).earAt(e)!;
T read<T>(WidgetTester t) => Provider.of<T>(t.element(find.byType(AppRoot)), listen: false);

Future<void> reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).hitTestable().first);
  await t.ensureVisible(f);
  await settle(t);
}

/// Lepas pohon widget supaya timer BOTJAH virtual berhenti.
Future<void> close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });

  testWidgets('semua ekspresi tergambar', (t) async {
    for (final m in MoodType.values) {
      await t.pumpWidget(MaterialApp(home: CatFace(mood: m, size: 240)));
      await t.pump(const Duration(milliseconds: 700));
      expect(t.takeException(), isNull, reason: m.name);
    }
  });

  testWidgets('mulai tanpa alat lalu mainkan telinga', (t) async {
    final link = await open(t);
    expect(link.isConnected, isFalse);
    await t.tap(find.text('Mulai tanpa alat'));
    await settle(t);
    expect(link.demo && link.isConnected, isTrue);
    expect(find.textContaining('virtual'), findsOneWidget);

    await t.tapAt(ear(t, Ear.right));
    await settle(t);
    expect(link.virtual.screen, LcdScreen.clock);
    await t.tapAt(ear(t, Ear.left));
    await settle(t);
    final g = await t.startGesture(ear(t, Ear.right));
    await t.pump(const Duration(milliseconds: 800));
    expect(link.device.mood, MoodType.listening);
    await g.up();
    await t.pump();
    expect(link.device.mood, MoodType.happy);
    // Diputar ke belakang, lalu kembali menghadap depan sendiri
    await t.drag(body, const Offset(150, 0));
    await t.pump(const Duration(milliseconds: 40));
    expect(t.state<Botjah3DState>(body).yaw.abs(), greaterThan(.5));
    for (var i = 0; i < 200; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(t.state<Botjah3DState>(body).yaw % 6.28318, closeTo(0, .02));
    await close(t);
  });

  testWidgets('pesan, ekspresi, dan chat lokal', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko'});
    final progress = read<Progress>(t);
    await t.tap(find.text('Tulis pesan'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'Semangat ya!');
    await t.tap(find.text('Kirim'));
    await settle(t);
    expect(link.virtual.popup?.message, 'Semangat ya!');

    await reveal(t, find.text('Ekspresi'));
    await t.tap(find.text('Ekspresi'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('mood-shy')));
    await settle(t);
    expect(link.device.mood, MoodType.shy);

    await reveal(t, find.textContaining('Ngobrol dengan'));
    await t.tap(find.textContaining('Ngobrol dengan'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('pesan-ai')), 'aku capek');
    await t.tap(find.byIcon(Icons.send_rounded));
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(find.textContaining('Istirahat dulu'), findsOneWidget);
    expect(progress.count(Act.chat), 1);
    await close(t);
  });

  testWidgets('teman: aktifkan, latihan, peluk, suara, jadi pasangan', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO'});
    final s = read<Social>(t);
    await t.tap(find.text('Teman'));
    await settle(t);
    await t.runAsync(() => s.enable('Riko'));
    await settle(t);
    await reveal(t, find.text('Coba dulu dengan teman latihan'));
    await t.tap(find.text('Coba dulu dengan teman latihan'));
    await settle(t);
    await t.tap(find.byTooltip('Peluk Piko'));
    await t.pump(const Duration(seconds: 2));
    expect((link.virtual.popup?.title, link.virtual.popup?.message), ('Piko', 'memelukmu'));
    expect(find.text('1'), findsWidgets);
    await settle(t);
    await t.pump(const Duration(seconds: 4));
    await settle(t);

    await t.tap(find.byKey(const ValueKey('teman-Piko')));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('pesan-teman')), 'halo piko');
    await t.tap(find.byTooltip('Kirim'));
    await settle(t);
    expect(find.text('halo piko'), findsOneWidget);
    await t.tap(find.byTooltip('Main dan suara'));
    await settle(t);
    await t.tap(find.text('Kirim suara'));
    await settle(t);
    await t.tap(find.text('Kirim contoh'));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(s.messages(s.friends.single).where((m) => m.kind == 'voice' && m.me), hasLength(1));
    expect(s.walkieTo, isNull);
    await t.tap(find.byTooltip('Lainnya'));
    await settle(t);
    await t.tap(find.text('Ajak jadi pasangan'));
    await settle(t);
    await t.tap(find.text('Kirim tanpa menahan telinga'));
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    expect(s.partner?.name, 'Piko');
    await t.pageBack();
    await settle(t);
    expect(find.text('Riko & Piko'), findsOneWidget);
    await reveal(t, find.text('Jawab'));
    await t.tap(find.text('Jawab'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'kamu');
    await t.tap(find.text('Kirim'));
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    expect(find.text('Piko: Yang penting bareng kamu.'), findsOneWidget);

    // Tanggal jadian
    await reveal(t, find.text('Hari ke-1 bersama'));
    await t.tap(find.text('Hari ke-1 bersama'));
    await settle(t);
    await t.tap(find.text('Simpan, hari ke-1'));
    await settle(t);
    expect(find.text('Hari ke-1 bersama'), findsOneWidget);
    // Ajak minum
    await reveal(t, find.text('Ajak minum'));
    await t.tap(find.text('Ajak minum'));
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    expect(find.text('Piko sudah minum 1 dari 8 gelas'), findsOneWidget);
    // Jawaban kemarin yang terlewat
    final p = s.partner!, d = s.questionDay - 1;
    p.answers[d] = (null, 'tebak');
    s.setSince(p, DateTime.now());
    await settle(t);
    await reveal(t, find.text('Lihat jawaban kita (2)'));
    await t.tap(find.text('Lihat jawaban kita (2)'));
    await settle(t);
    expect(find.textContaining('tebak'), findsNothing);
    await t.tap(find.text('Susulkan jawaban'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'nyusul');
    await t.tap(find.text('Kirim'));
    await settle(t);
    expect((find.text('Kamu: nyusul').evaluate().length, find.text('Piko: tebak').evaluate().length), (1, 1));
    await t.pump(const Duration(seconds: 2));
    await t.pageBack();
    await settle(t);

    // Pelukan dari telinga kiri diteruskan ke pasangan
    await t.tap(find.text('Beranda'));
    await settle(t);
    final before = s.messages(s.partner!).length;
    await t.longPressAt(ear(t, Ear.left));
    await t.pump();
    expect(s.messages(s.partner!).length, before + 1);
    await close(t);
  });

  testWidgets('misi: kerjakan, ambil hadiah, catat perasaan dan air', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO'});
    final p = read<Progress>(t);
    await reveal(t, find.byKey(const ValueKey('rasa-3')));
    await t.tap(find.byKey(const ValueKey('rasa-3')));
    await reveal(t, find.byTooltip('Tambah segelas'));
    await t.tap(find.byTooltip('Tambah segelas'));
    await settle(t);
    expect((p.moodToday, p.count(Act.water)), (3, 1));
    final q = p.daily.first;
    p.record(q.act, q.target);
    final xp = p.xp;
    await t.tap(find.text('Misi'));
    await settle(t);
    await t.tap(find.descendant(of: find.byKey(ValueKey('misi-${q.id}')), matching: find.text('+${q.xp} XP')));
    await settle(t);
    expect((p.xp, p.streak), (xp + q.xp, 1));
    await close(t);
  });

  testWidgets('dandani dan latar terkunci', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'xp': 200});
    await t.runAsync(() => Mesh.load('kelinci', 'kelinci'));
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('gaya-Kelinci')).first);
    await t.tap(find.byKey(const ValueKey('color-oren')));
    await settle(t);
    await reveal(t, find.byKey(const ValueKey('latar-1')));
    await t.tap(find.byKey(const ValueKey('latar-2')));
    await settle(t);
    expect(link.device.scene, 'langit');
    await t.tap(find.byKey(const ValueKey('latar-1')));
    await settle(t);
    final again = BotjahDevice();
    await again.load();
    expect((again.ears, again.bodyColor, again.scene), ('kelinci', 'oren', 'lemon'));
    await close(t);
  });

  testWidgets('tebak ekspresi dan fokus tercatat', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO'});
    final p = read<Progress>(t);
    await reveal(t, find.text('Tebak muka'));
    await t.tap(find.text('Tebak muka'));
    await settle(t);
    for (var i = 0; i < 5; i++) {
      final a = t.state<GuessScreenState>(find.byType(GuessScreen)).answer;
      await reveal(t, find.byKey(ValueKey('jawab-${a.name}')));
      await t.tap(find.byKey(ValueKey('jawab-${a.name}')));
      await t.pump(const Duration(seconds: 2));
    }
    expect((p.count(Act.guess), p.count(Act.guessPerfect)), (1, 1));
    expect(find.text('5 dari 5 benar'), findsOneWidget);
    await close(t);
  });

  testWidgets('pengaturan: warna dan alarm tersimpan, kembali ke alat asli', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO'});
    await reveal(t, find.text('Alarm (1)'));
    await t.tap(find.text('Alarm (1)'));
    await settle(t);
    await t.tap(find.byIcon(Icons.delete_outline_rounded));
    await settle(t);
    expect(link.virtual.alarms, isEmpty);
    await t.tap(find.text('Tambah alarm'));
    await settle(t);
    await t.tap(find.text('Simpan').last);
    await settle(t);
    expect(link.virtual.alarms.single.timeLabel, '07:00');

    final again = BotjahDevice();
    await again.load();
    expect(again.alarms.single.hour, 7);

    // Ubah: ketuk alarmnya. Tanpa hari tidak bisa disimpan
    await t.tap(find.text('07:00'));
    await settle(t);
    for (final d in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum']) {
      await t.tap(find.widgetWithText(FilterChip, d));
      await t.pump();
    }
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan')).onPressed, isNull);
    await t.tap(find.widgetWithText(FilterChip, 'Min'));
    await t.pump();
    await t.tap(find.text('Simpan').last);
    await settle(t);
    expect(link.virtual.alarms.single.daysMask, 1);
    await t.pageBack();
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    // Animasi halus: mati dari awal, pilihannya diingat
    expect(Performa.light, isTrue);
    await reveal(t, find.byKey(const ValueKey('halus')));
    await t.tap(find.byKey(const ValueKey('halus')));
    await settle(t);
    expect(Performa.light, isFalse);
    await Performa().load();
    expect(Performa.light, isFalse);
    Performa.light = true;
    await t.drag(find.byKey(const ValueKey('halus')), const Offset(0, 1500));
    await settle(t);
    await reveal(t, find.text('Pakai alat asli'));
    await t.tap(find.text('Pakai alat asli'));
    await settle(t);
    expect(find.text('Mulai tanpa alat'), findsOneWidget);
    expect(link.virtual.running, isFalse);
    await close(t);
  });

  test('alarm terhapus tetap dikirim sebagai slot mati', () async {
    SharedPreferences.setMockInitialValues({});
    final d = BotjahDevice();
    await d.setAlarms(const [AlarmModel(slot: 3, hour: 5, minute: 1, daysMask: 2, tone: 1, enabled: true)]);
    expect(d.alarmPayloads(), [
      [0, 5, 1, 2, 1, 1],
      for (var i = 1; i < 5; i++) [i, 0, 0, 0, 0, 0],
    ]);
  });

  testWidgets('pelukan dan suara dari alat masuk ke Beranda', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko'});
    await t.longPressAt(ear(t, Ear.left));
    await settle(t);
    expect(link.inbox.items.single.action, 0);
    expect(find.text('Miko memelukmu'), findsOneWidget);

    await t.longPressAt(ear(t, Ear.right));
    await settle(t);
    expect(link.inbox.items, hasLength(2));
    expect(link.inbox.items.first.voice!.lost, 0);
    expect(link.inbox.items.first.voice!.pcm.length, 8000);
    await t.ensureVisible(find.byTooltip('Putar suara'));
    await settle(t);
    await t.tap(find.byTooltip('Putar suara'));
    await t.pump();
    expect(played.single.length, 44 + 16000);
    await close(t);
  });

  testWidgets('atur AI dari Pengaturan lalu mengobrol', (t) async {
    final keys = FakeKeys();
    final sent = <http.Request>[];
    final ai = AiService(
      keys: keys,
      client: MockClient((r) async {
        sent.add(r);
        return jawab(isi('Halo dari AI'));
      }),
    );
    await open(t, prefs: {'device_mac': 'DEMO'}, ai: ai);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('AI'));
    await t.tap(find.text('AI'));
    await settle(t);
    expect(find.byKey(const ValueKey('ai-bersama')), findsNothing, reason: 'belum dipasang');
    await t.tap(find.byKey(const ValueKey('ai-groq')));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('ai-key')), 'gsk_rahasia123');
    await reveal(t, find.text('Simpan dan tes'));
    await t.tap(find.text('Simpan dan tes'));
    await settle(t);
    expect(find.textContaining('Berhasil!'), findsOneWidget);
    expect(keys.v, 'gsk_rahasia123');
    expect((await SharedPreferences.getInstance()).getKeys().any((k) => k.contains('key')), isFalse);

    await t.pageBack();
    await settle(t);
    await t.tap(find.text('Beranda'));
    await settle(t);
    await reveal(t, find.textContaining('Ngobrol dengan'));
    await t.tap(find.textContaining('Ngobrol dengan'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('pesan-ai')), 'apa kabar?');
    await t.tap(find.byIcon(Icons.send_rounded));
    await settle(t);
    expect(find.text('Halo dari AI'), findsOneWidget);
    expect(sent.last.url.toString(), 'https://api.groq.com/openai/v1/chat/completions');
    await close(t);
  });

  group('suara', () {
    List<VoiceClip> got = [];
    VoiceReceiver rx() => VoiceReceiver(onClip: got.add, idle: const Duration(milliseconds: 40));
    setUp(() => got = []);

    test('paket hilang terdeteksi', () {
      final r = rx()..start();
      for (var i = 0; i < 45; i++) {
        r.add(List.filled(160, 130));
      }
      r.end(8000);
      expect(got.single.pcm.length, 7200);
      expect(got.single.lost, closeTo(.1, .001));
    });
    test('penanda mulai dan selesai hilang', () async {
      rx().add(List.filled(4000, 128));
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(got.single.duration, const Duration(milliseconds: 500));
    });
    test('terlalu pendek diabaikan, terlalu panjang dibatasi', () {
      final r = rx()..start();
      r.add(List.filled(160, 128));
      r.end(160);
      expect(got, isEmpty);
      for (var i = 0; i < 3000; i++) {
        r.add(List.filled(160, 128));
      }
      r.end();
      expect(got.single.pcm.length, VoiceReceiver.maxBytes);
    });
    test('WAV benar', () {
      final w = VoiceClip(Uint8List.fromList([128, 148, 108])).toWav(), b = ByteData.sublistView(w);
      expect(ascii.decode(w.sublist(0, 4) + w.sublist(8, 12)), 'RIFFWAVE');
      expect((b.getUint32(24, Endian.little), b.getUint16(34, Endian.little), b.getUint32(40, Endian.little)), (8000, 16, 6));
      expect(b.getInt16(44, Endian.little), 0);
      expect(b.getInt16(46, Endian.little), -b.getInt16(48, Endian.little));
    });
  });

  group('AI', () {
    Future<AiService> groq(Future<http.Response> Function(http.Request) f) async {
      SharedPreferences.setMockInitialValues({'ai_provider': 'groq'});
      final a = AiService(client: MockClient(f), keys: FakeKeys('gsk_rahasia'));
      await a.load();
      return a;
    }

    test('riwayat dibatasi, bagian berpikir dibuang', () async {
      late Map body;
      final a = await groq((r) async {
        body = jsonDecode(r.body) as Map;
        return jawab(isi('<think>hmm</think>**Hai** 😊'));
      });
      for (var i = 0; i < 9; i++) {
        expect(await a.ask('p$i'), 'Hai 😊');
      }
      expect((body['messages'] as List).length, 12); // sistem + 10 riwayat + pertanyaan
      expect(jsonEncode(body), isNot(contains('gsk_')));
    });
    test('kesalahan jelas dan kunci tidak bocor', () async {
      for (final (code, text) in [(401, 'Kunci'), (429, 'Jatah'), (500, '500')]) {
        final a = await groq((_) async => jawab({'error': 'gsk_rahasia'}, code));
        await expectLater(a.ask('x'), throwsA(predicate((e) => '$e'.contains(text) && !'$e'.contains('gsk_'))));
      }
    });
    test('suara ke teks', () async {
      late http.Request req;
      final a = await groq((r) async {
        req = r;
        return jawab({'text': ' halo botjah '});
      });
      expect(await a.transcribe(VoiceClip.meow()), 'halo botjah');
      final s = latin1.decode(req.bodyBytes);
      expect(req.url.path, endsWith('/audio/transcriptions'));
      expect(s.contains('whisper-large-v3-turbo') && s.contains('suara.wav') && s.contains('RIFF'), isTrue);
    });
    test('laptop hanya di jaringan rumah', () {
      expect(AiService.checkLaptopUrl('http://192.168.1.5:11434/v1/'), 'http://192.168.1.5:11434/v1');
      for (final ok in ['http://localhost:11434/v1', 'http://10.0.0.2/v1', 'http://172.20.1.1/v1', 'http://laptop.local/v1']) {
        AiService.checkLaptopUrl(ok);
      }
      for (final bad in ['http://contoh.com/v1', 'http://10.jahat.com/v1', 'http://172.32.0.1/v1', 'ftp://localhost', 'http://a:b@localhost/v1', 'kosong']) {
        expect(() => AiService.checkLaptopUrl(bad), throwsA(isA<AiException>()), reason: bad);
      }
    });
  });
}
