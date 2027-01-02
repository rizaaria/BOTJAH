import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:botjah_app/main.dart' show AppRoot;
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/screens/ai_chat_screen.dart';
import 'package:botjah_app/services/ai_service.dart';
import 'package:botjah_app/services/botjah_link.dart';
import 'package:botjah_app/services/inbox.dart';
import 'package:botjah_app/services/progress.dart' hide Badge;
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/speech.dart';
import 'package:botjah_app/services/talk.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show FakeKeys, open, settle, close, reveal, jawab, isi, read, played;

Uint8List wav({int rate = 24000, int ch = 1, int bits = 16, double hz = 400, int ms = 500, int amp = 8000, bool sizeZero = false}) {
  final n = rate * ms ~/ 1000, b = ByteData(44 + n * ch * 2);
  void s(int at, String t) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(at + i, t.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  s(8, 'WAVE');
  s(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, ch, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint16(34, bits, Endian.little);
  s(36, 'data');
  b.setUint32(40, sizeZero ? 0 : n * ch * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    for (var c = 0; c < ch; c++) {
      b.setInt16(44 + (i * ch + c) * 2, (sin(2 * pi * hz * i / rate) * amp).round(), Endian.little);
    }
  }
  return b.buffer.asUint8List();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });

  test('WAV dari HP menjadi 8 kHz, keras, dan nadanya tetap', () {
    for (final (rate, ch, zero) in [(24000, 1, false), (22050, 1, true), (16000, 2, false), (8000, 1, false), (44100, 2, false)]) {
      final c = Speech.fromWav(wav(rate: rate, ch: ch, sizeZero: zero))!;
      expect(c.pcm.length, closeTo(4000, 2), reason: '$rate');
      expect(c.pcm.reduce(max), inInclusiveRange(225, 255), reason: '$rate');
      var naik = 0;
      for (var i = 1; i < c.pcm.length; i++) {
        if (c.pcm[i - 1] < 128 && c.pcm[i] >= 128) naik++;
      }
      expect(naik, closeTo(200, 3), reason: '$rate'); // 400 Hz selama 0,5 detik
    }
    for (final bad in [Uint8List(0), Uint8List(100), wav(bits: 8), wav(ms: 0), wav(rate: 96000, ms: 5)]) {
      expect(Speech.fromWav(bad), isNull);
    }
  });

  test('suara kartun: nada naik tanpa mengubah isi, versi HP tetap jernih', () {
    int naik(List<int> s) => [for (var i = 1; i < s.length; i++) if (s[i - 1] < 0 && s[i] >= 0) i].length;
    for (final g in VoiceStyle.values) {
      for (final rate in [16000, 22050, 24000, 44100]) {
        final c = Speech.fromWav(wav(rate: rate, ms: 1000), speed: g.speed)!, b = ByteData.sublistView(c.clear!);
        final r = b.getUint32(24, Endian.little), jernih = [for (var i = 44; i < c.clear!.length; i += 2) b.getInt16(i, Endian.little)];
        expect(r, min(48000, (rate * g.speed).round()));
        final dtk = jernih.length / r;
        expect(dtk, closeTo(1 / g.speed, .01));
        expect(naik(jernih) / dtk, closeTo(400 * g.speed, 8));
        expect(c.pcm.length / 8000, closeTo(1 / g.speed, .01));
        expect(naik([for (final v in c.pcm) v - 128]) / dtk, closeTo(400 * g.speed, 8));
        // Bersih: sisa di luar nada aslinya kecil (dulu jarak sampelnya tidak rata)
        final w = 2 * pi * 400 * g.speed / r;
        var ss = 0.0, cc = 0.0, all = 0.0;
        for (var i = 0; i < jernih.length; i++) {
          ss += jernih[i] * sin(w * i);
          cc += jernih[i] * cos(w * i);
          all += jernih[i] * jernih[i].toDouble();
        }
        expect(2 * (ss * ss + cc * cc) / jernih.length / all, greaterThan(.995), reason: '$rate ${g.name}');
      }
    }
  });

  testWidgets('gaya dan pengisi suara dipilih, terdengar, dan diingat', (t) async {
    final ucap = <Map>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Speech.channel, (c) async {
      if (c.method == 'daftarSuara') return [{'id': 'g|satu', 'internet': false}, {'id': 'g|dua', 'internet': true}];
      if (c.method != 'ucapkan') return null;
      ucap.add(c.arguments as Map);
      return wav();
    });
    await open(t, prefs: {'device_mac': 'DEMO'}, speech: Speech(supported: true));
    final lagi = Talk(ai: read<AiService>(t), link: read<BotjahLink>(t), progress: read<Progress>(t), speech: Speech(supported: true));
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('AI'));
    await t.tap(find.text('AI'));
    await settle(t);
    played.clear();
    await t.tap(find.text('Mungil'));
    await settle(t);
    expect((played.length, ucap.last['suara'], (ucap.last['laju'] as double).toStringAsFixed(2)), (1, null, '0.70'));
    await t.tap(find.text('Pengisi suara'));
    await settle(t);
    await t.tap(find.text('Suara 2'));
    await settle(t);
    expect((played.length, ucap.last['suara']), (2, 'g|dua'));
    await lagi.load();
    expect((lagi.speech.style, lagi.speech.chosen['id']), (VoiceStyle.mungil, 'g|dua'));
    await t.tap(find.text('Otomatis').last);
    await settle(t);
    expect(ucap.last['suara'], null);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Speech.channel, null);
    await close(t);
  });

  test('yang diucapkan: tanpa emoji, tautan, dan tanda format', () {
    expect(Speech.speakable('**Halo!** 😸 Cek https://a.b/c ya\n- satu\n- dua ❤️'), 'Halo! Cek ya. - satu. - dua');
    expect(Speech.speakable('😸❤️ ...'), '');
    final panjang = Speech.speakable('Ini kalimat biasa. ' * 60);
    expect((panjang.length <= 600, panjang.endsWith('.')), (true, true));
  });

  test('wajah mengikuti isi jawaban', () {
    for (final (t, m) in [('Aku ikut sedih 😢', MoodType.sad), ('Sayang kamu!', MoodType.love), ('Selamat ya, hebat banget!', MoodType.veryHappy), ('Selamat tidur', MoodType.sleepy), ('Besok hari Senin.', MoodType.happy)]) {
      expect(moodOf(t), m, reason: t);
    }
  });

  testWidgets('suara dari alat saat chat tertutup: dijawab, diucapkan, tersimpan; lama berselang mulai baru', (t) async {
    final ucapan = <String>[];
    final ai = AiService(keys: FakeKeys('gsk_x'), client: MockClient((r) async => r.url.path.endsWith('transcriptions') ? jawab({'text': 'kamu lagi apa'}) : jawab(isi('Lagi tiduran, hehe'))));
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await ai.load();
      await ai.configure(provider: AiProvider.groq);
    });
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'ai_provider': 'groq'}, ai: ai, speech: Speech(engine: (s, l) async {
      ucapan.add('$l:$s');
      return wav();
    }));
    final talk = read<Talk>(t);
    expect(talk.voice, isFalse); // BOTJAH virtual diam kecuali dinyalakan
    await talk.setVoice(true);
    played.clear();
    Future<void> tunggu() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    link.inbox.add(InboxItem.voice(VoiceClip.meow()));
    await tunggu();
    expect(ai.chat.msgs.map((m) => m.text), ['kamu lagi apa', 'Lagi tiduran, hehe']);
    expect(ucapan, ['id:Lagi tiduran, hehe']);
    expect((played.length, link.virtual.mood), (1, MoodType.talking));

    final lama = ai.chat;
    link.inbox.add(InboxItem.voice(VoiceClip.meow()));
    await tunggu();
    expect((ai.chat, ai.chat.msgs.length), (lama, 4)); // masih obrolan yang sama
    lama.at = DateTime.now().subtract(const Duration(hours: 1));
    link.inbox.add(InboxItem.voice(VoiceClip.meow()));
    await tunggu();
    expect((identical(ai.chat, lama), ai.chat.msgs.length), (false, 2));

    await talk.setHears(false);
    link.inbox.add(InboxItem.voice(VoiceClip.meow()));
    await tunggu();
    expect(ai.chat.msgs.length, 2);
    await t.pump(const Duration(seconds: 10));
    await close(t);
  });

  testWidgets('dengarkan jawaban dan coba suara di HP; bila belum ada, pemasangannya langsung dibuka', (t) async {
    var ada = true, pasang = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Speech.channel, (c) async {
      if (c.method == 'pasangSuara') pasang++;
      return c.method == 'pasangSuara' ? true : null;
    });
    await open(t, prefs: {'device_mac': 'DEMO', 'ai_chats': '[{"i":"1","t":"halo","a":1,"m":[[1,"halo"],[0,"Hai juga"]]}]'}, speech: Speech(engine: (_, __) async => ada ? wav() : null));
    final ai = read<AiService>(t);
    await ai.load();
    ai.openChat(ai.chats.first);
    Future<void> tunggu() async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await settle(t);
    }

    Navigator.of(t.element(find.byType(AppRoot))).push(MaterialPageRoute<void>(builder: (_) => const AiChatScreen()));
    await settle(t);
    played.clear();
    await t.tap(find.text('Dengarkan'));
    await tunggu();
    expect((played.length, find.text('Dengarkan').evaluate().length), (1, 1)); // hanya di jawaban, bukan di pesan sendiri
    await t.pageBack();
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('AI'));
    await t.tap(find.text('AI'));
    await settle(t);
    await t.tap(find.text('Coba suaranya'));
    await tunggu();
    expect(played.length, 2); // BOTJAH virtual dengan suara mati pun tetap terdengar
    ada = false;
    await t.tap(find.text('Coba suaranya'));
    await tunggu();
    await t.tap(find.text('Pasang'));
    await tunggu();
    expect(pasang, 1);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(Speech.channel, null);
    await close(t);
  });

  testWidgets('janji dua telinga: satu telinga tidak cukup, dua telinga 3 detik mengirim', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO'});
    final s = read<Social>(t);
    await t.runAsync(() => s.enable('Riko'));
    s.addPractice();
    final f = s.friends.single;
    await t.tap(find.text('Teman'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('teman-Piko')));
    await settle(t);
    await t.tap(find.byTooltip('Lainnya'));
    await settle(t);
    await t.tap(find.text('Ajak jadi pasangan'));
    await settle(t);
    final kiri = await t.startGesture(t.getCenter(find.byKey(const ValueKey('telinga-kiri'))), pointer: 11);
    await t.pump(const Duration(seconds: 4));
    expect(f.couple, CoupleState.none);
    final kanan = await t.startGesture(t.getCenter(find.byKey(const ValueKey('telinga-kanan'))), pointer: 12);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await kanan.up(); // dilepas terlalu cepat
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(f.couple, CoupleState.none);
    final lagi = await t.startGesture(t.getCenter(find.byKey(const ValueKey('telinga-kanan'))), pointer: 13);
    await t.pump();
    await t.pump(const Duration(milliseconds: 3100));
    expect(f.couple, isNot(CoupleState.none));
    await kiri.up();
    await lagi.up();
    await t.pump(const Duration(seconds: 2));
    await settle(t);
    expect(s.partner, f);
    expect(find.text('Ajak Piko jadi pasangan'), findsNothing);
    expect(link.virtual.popup?.message, 'Resmi jadi pasanganmu!');
    await t.pump(const Duration(seconds: 12));
    await close(t);
  });

  testWidgets('Wi-Fi: cari, sandi pendek ditolak, tersambung, hapus; pengaturan suara', (t) async {
    await open(t, prefs: {'device_mac': 'DEMO'}, speech: Speech(engine: (_, __) async => wav()));
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('Wi-Fi BOTJAH'));
    expect(find.text('Belum diatur'), findsOneWidget);
    await t.tap(find.text('Wi-Fi BOTJAH'));
    await settle(t);
    await t.tap(find.text('Cari Wi-Fi'));
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.text('Wi-Fi contoh'));
    await settle(t);
    await t.enterText(find.byKey(const ValueKey('sandi-wifi')), 'pendek');
    await t.pump();
    await t.tap(find.text('Sambungkan'));
    await settle(t);
    expect(find.text('Sambungkan'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('sandi-wifi')), 'rahasia123');
    await t.pump();
    await t.tap(find.text('Sambungkan'));
    await settle(t);
    await t.pump(const Duration(seconds: 3));
    await settle(t);
    expect(find.text('Online lewat Wi-Fi contoh'), findsOneWidget);
    expect(find.text('Cari Wi-Fi'), findsNothing); // daftar Wi-Fi hanya lewat Bluetooth
    await t.tap(find.text('Pakai Bluetooth'));
    await settle(t);
    expect(find.textContaining('Sekarang memakai Bluetooth'), findsOneWidget);
    expect(find.text('Pakai Wi-Fi'), findsOneWidget);
    await reveal(t, find.textContaining('Hapus semua Wi-Fi'));
    await t.tap(find.textContaining('Hapus semua Wi-Fi'));
    await settle(t);
    await t.tap(find.text('Hapus'));
    await settle(t);
    expect(find.text('Belum diatur'), findsOneWidget);
    await close(t);
  });

  test('notifikasi: tenang sebagai bawaan, seketika bila dipilih', () async {
    SharedPreferences.setMockInitialValues({'notif_on': true}); // pengguna lama
    final calls = <String>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      calls.add('${c.method} ${c.arguments}');
      return c.method == 'siap' ? {'tanpaLayar': false} : null;
    });
    final n = Notif(supported: true);
    await n.load();
    expect(calls, containsAllInOrder(['berkala true', 'jaga false']));
    calls.clear();
    await n.setInstant(true);
    expect(calls, ['berkala false', 'jaga true']);
    calls.clear();
    await n.enable(false);
    expect(calls, containsAllInOrder(['berkala false', 'jaga false']));
    m.setMockMethodCallHandler(Notif.channel, null);
  });
}
