// Dua akun acak lewat broker sungguhan. Bukan bagian dari `flutter test`.
//   flutter test test/teman_langsung.dart
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/progress.dart';
import 'package:botjah_app/services/relay.dart';
import 'package:botjah_app/services/social.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'social_test.dart' show MemSeed;

void main() {
  test('dua akun: kode, terima, kirim, pasangan, susulan', () async {
    SharedPreferences.setMockInitialValues({});
    Future<Social> buka(String n) async {
      final s = Social(device: BotjahDevice(), progress: Progress(), seed: MemSeed());
      await s.progress.load();
      await s.enable(n);
      return s;
    }

    final sw = Stopwatch()..start();
    Future<void> sampai(String apa, bool Function() f) async {
      sw.reset();
      while (!f() && sw.elapsed.inSeconds < 15) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      print('${f() ? 'OK   ' : 'GAGAL'} $apa ${sw.elapsedMilliseconds} ms');
      expect(f(), isTrue, reason: apa);
    }

    final a = await buka('Uji A'), b = await buka('Uji B');
    await sampai('tersambung', () => a.online && b.online);
    final i = await a.createInvite();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await b.join(i.code);
    await sampai('permintaan masuk', () => a.requests.length == 1);
    await a.accept(a.requests.single);
    await sampai('berteman', () => b.friends.length == 1);
    final fb = a.friends.single, fa = b.friends.single;
    a.sendText(fb, 'uji');
    await sampai('pesan terkonfirmasi', () => a.messages(fb).last.delivered);
    a.sendVoice(fb, VoiceClip.meow());
    await sampai('suara terkonfirmasi', () => a.messages(fb).last.delivered);
    a.askCouple(fb);
    await sampai('ajakan pasangan', () => fa.couple == CoupleState.asked);
    b.acceptCouple(fa);
    await sampai('jadi pasangan', () => a.partner != null && b.partner != null);
    a.answer(fb, 'satu');
    b.answer(fa, 'dua');
    await sampai('jawaban terbuka', () => fb.love > 0 && fa.love > 0);
    a.dispose();
    b.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));
  test('alamat broker aman', () => expect(Uri.parse(Social.brokerUrl).scheme, 'wss'));
  assert(MqttRelay != Relay);
}
