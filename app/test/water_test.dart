import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/progress.dart' hide Badge;
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:botjah_app/services/water.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:botjah_app/widgets/cat_face.dart';
import 'package:botjah_app/widgets/care_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show open, settle, close, reveal, read;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });

  test('jadwal: bawaan mati, disimpan, dibatasi, data rusak', () async {
    SharedPreferences.setMockInitialValues({});
    final w = Water();
    await w.load();
    expect((w.on, w.active.length, w.times.length), (false, 0, 4));
    await w.enable(true);
    await w.add(10 * 60 + 30);
    await w.add(10 * 60 + 30); // kembar diabaikan
    expect(w.times.map(Water.label).join(' '), '09:00 10:30 12:00 15:00 18:00');
    expect(w.payload(3), [0x10, 1, 3, 5, 9, 0, 10, 30, 12, 0, 15, 0, 18, 0]);
    for (var i = 0; i < 9; i++) {
      await w.add(i);
    }
    expect((w.times.length, w.payload(0).length), (8, 20)); // 20 byte muat di paket BLE terkecil
    final again = Water();
    await again.load();
    expect((again.on, again.times.length), (true, 8));
    for (final t in [...again.times]) {
      await again.remove(t);
    }
    expect((again.on, again.times), (false, Water.defaults));
    SharedPreferences.setMockInitialValues({'minum_on': true, 'minum_jam': ['x', '-4', '5000', '600']});
    await w.load();
    expect(w.times, [600]);
  });

  test('BOTJAH virtual: mengingatkan sekali, ikut minum lalu senang, berhenti di 8 gelas', () {
    var now = DateTime(2027, 1, 4, 9, 59, 59);
    final v = VirtualBotjah(clock: () => now);
    void lewat(int s) {
      for (var i = 0; i < s; i++) {
        now = now.add(const Duration(seconds: 1));
        v.tick();
      }
    }

    v.setWater([0x10, 1, 3, 1, 10, 0]);
    lewat(1);
    expect((v.popup?.title, v.popup?.message), ('Waktunya minum', 'Kamu sudah 3 dari 8 gelas'));
    v.drink();
    expect((v.popup, v.mood), (null, MoodType.drinking));
    lewat(4);
    expect(v.mood, MoodType.happy);
    lewat(3);
    expect((v.popup, v.mood), (null, MoodType.idle));
    for (final p in [[0x10, 1, 8, 1, 10, 0], [0x10, 0, 0, 1, 10, 0]]) {
      now = DateTime(2027, 1, 5 + p[2], 9, 59, 59);
      v.setWater(p);
      lewat(2);
      expect(v.popup, isNull);
    }
    v.dispose();
  });

  testWidgets('catat minum, BOTJAH ikut minum, atur pengingat', (t) async {
    final calls = <Map<Object?, Object?>>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      if (c.method == 'ingatkan' && (c.arguments as Map)['apa'] == 'minum') calls.add(c.arguments as Map<Object?, Object?>);
      return null;
    });
    final link = await open(t, prefs: {'device_mac': 'DEMO'}, notif: Notif(supported: true));
    expect(calls.last['jam'], isEmpty);
    expect(calls.last['jumlah'], 0);
    await reveal(t, find.byTooltip('Tambah segelas'));
    expect(find.text('Kamu belum minum hari ini'), findsOneWidget);
    await t.tap(find.byTooltip('Tambah segelas'));
    await settle(t);
    expect(find.text('Kamu sudah minum 1 dari 8 gelas'), findsOneWidget);
    expect((link.virtual.mood, calls.last['jumlah']), (MoodType.drinking, 1));
    expect(find.descendant(of: find.byType(WaterCard), matching: find.byType(CatFace)), findsOneWidget);

    await t.tap(find.text('Ingatkan aku minum'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('minum')));
    await settle(t);
    expect(calls.last['jam'], Water.defaults);
    await t.tap(find.byTooltip('Hapus jam 09:00'));
    await settle(t);
    expect(calls.last['jam'], [720, 900, 1080]);
    await t.tap(find.text('Tambah jam'));
    await settle(t);
    expect(find.text('Jam pengingat'), findsOneWidget);
    await t.tap(find.text('Simpan'));
    await settle(t);
    expect(calls.last['jam'], [600, 720, 900, 1080]);
    Navigator.of(t.element(find.text('Tambah jam'))).pop();
    await settle(t);
    expect(find.text('Diingatkan 10:00, 12:00, 15:00, 18:00'), findsOneWidget);

    await t.tap(find.byTooltip('Kurangi segelas'));
    await settle(t);
    expect(calls.last['jumlah'], 0);
    final p = read<Progress>(t);
    p.record(Act.water, 7);
    await settle(t);
    await t.tap(find.byTooltip('Tambah segelas'));
    await settle(t);
    expect(find.textContaining('tercapai!'), findsOneWidget);
    m.setMockMethodCallHandler(Notif.channel, null);
    await close(t);
  });
}
