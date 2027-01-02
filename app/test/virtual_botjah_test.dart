import 'package:botjah_app/models/alarm_model.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late VirtualBotjah v;
  void wait(Duration d) {
    now = now.add(d);
    v.tick();
  }

  setUp(() {
    now = DateTime(2026, 1, 5, 6, 29, 30); // Senin
    v = VirtualBotjah(clock: () => now);
  });

  test('ketuk telinga menggeser layar dan berhenti di ujung', () {
    v.tapEar(Ear.left);
    expect(v.screen, LcdScreen.face);
    for (final s in [LcdScreen.clock, LcdScreen.alarms, LcdScreen.status, LcdScreen.status]) {
      v.tapEar(Ear.right);
      expect(v.screen, s);
    }
  });

  test('menu: volume berputar 20-100, tahan dua telinga kembali', () {
    v.tapEar(Ear.both);
    v.tapEar(Ear.right);
    expect(v.volume, 60);
    for (final x in [80, 100, 20]) {
      v.tapEar(Ear.both);
      expect(v.volume, x);
    }
    v.holdEar(Ear.both);
    expect(v.screen, LcdScreen.face);
  });

  test('menu: lupakan HP ditanya dulu', () {
    v.tapEar(Ear.both);
    for (var i = 0; i < 3; i++) {
      v.tapEar(Ear.right);
    }
    v.tapEar(Ear.both);
    expect((v.phones, v.asking), (1, true));
    v.tapEar(Ear.right);
    v.tapEar(Ear.left);
    expect(v.asking, isFalse);
    v.tapEar(Ear.both);
    v.tapEar(Ear.both);
    expect((v.phones, v.asking), (0, false));
  });

  test('tahan kanan mendengar, lepas jadi senang lalu santai', () {
    v.holdEar(Ear.right);
    expect(v.mood, MoodType.listening);
    v.releaseEar(Ear.right);
    expect(v.mood, MoodType.happy);
    wait(const Duration(seconds: 3));
    expect(v.mood, MoodType.idle);
  });

  test('alarm berbunyi sekali, berhenti saat telinga disentuh', () {
    v.setAlarms(const [AlarmModel(slot: 0, hour: 6, minute: 30, daysMask: 2, tone: 0, enabled: true)]);
    wait(const Duration(seconds: 1));
    expect(v.ringing, isNull);
    wait(const Duration(seconds: 30));
    expect(v.screen, LcdScreen.ringing);
    v.tapEar(Ear.right);
    expect(v.ringing, isNull);
    wait(const Duration(seconds: 5));
    expect(v.ringing, isNull);
  });

  test('alarm tidak bunyi di hari lain', () {
    v.setAlarms(const [AlarmModel(slot: 0, hour: 6, minute: 30, daysMask: 1, tone: 0, enabled: true)]);
    wait(const Duration(seconds: 40));
    expect(v.ringing, isNull);
  });

  test('ngantuk, tidur, lalu bangun saat disentuh', () {
    wait(VirtualBotjah.sleepyAfter);
    expect(v.mood, MoodType.sleepy);
    wait(VirtualBotjah.sleepAfter);
    expect(v.mood, MoodType.sleeping);
    v.tapEar(Ear.right);
    expect(v.mood, MoodType.surprised);
    expect(v.screen, LcdScreen.face);
  });

  test('pesan muncul 5 detik, baterai rendah jadi lapar, charger mengisi', () {
    v.notifyMessage('Pesan', 'Halo');
    expect(v.popup!.message, 'Halo');
    wait(const Duration(seconds: 6));
    expect(v.popup, isNull);
    v.setBattery(10);
    wait(const Duration(seconds: 1));
    expect(v.mood, MoodType.hungry);
    v.setCharging(true);
    for (var i = 0; i < 20; i++) {
      wait(const Duration(seconds: 1));
    }
    expect(v.battery, 20);
  });

  test('suara teman: ditawarkan 60 detik, diputar hanya bila telinga kanan diketuk', () {
    var now = DateTime(2027, 1, 4, 9);
    final v = VirtualBotjah(clock: () => now), ev = <int>[];
    v.onDeviceEvent = (d) => ev.add(d.first);
    void tawar() => v.walkieIncoming('Ana');
    tawar();
    now = now.add(const Duration(seconds: 50));
    v.tick();
    expect((v.popup?.title, ev.length), ('Ana', 0));
    v.tapEar(Ear.right);
    expect((v.popup, '$ev'), (null, '[$evListen]'));
    v.tapEar(Ear.right);
    tawar();
    v.tapEar(Ear.left);
    tawar();
    v.notifyMessage('Ibu', 'Halo'); // pesan lain menggantikan tawarannya
    v.tapEar(Ear.right);
    tawar();
    now = now.add(const Duration(seconds: 61));
    v.tick();
    expect((v.popup, ev.length), (null, 1));
    v.dispose();
  });

  test('pelukan, cubitan, kangen: nama pengirim dan reaksi berbeda', () {
    var now = DateTime(2027, 1, 4, 9);
    final v = VirtualBotjah(clock: () => now);
    for (final (type, text, first, then) in const [(0, 'memelukmu', MoodType.love, MoodType.love), (1, 'mencubitmu', MoodType.surprised, MoodType.shy), (2, 'kangen kamu', MoodType.shy, MoodType.love)]) {
      v.coupleAction(type, 'Ana');
      expect((v.popup!.title, v.popup!.message, v.mood), ('Ana', text, first));
      now = now.add(const Duration(seconds: 2));
      v.tick();
      expect(v.mood, then);
    }
    v.dispose();
  });
}
