import 'dart:convert';
import 'dart:io';
import 'package:botjah_app/lang.dart';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/screens/recap_screen.dart';
import 'package:botjah_app/services/net_io.dart';
import 'package:botjah_app/services/progress.dart';
import 'package:botjah_app/services/progress_en.dart';
import 'package:botjah_app/services/questions.dart';
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:botjah_app/services/water.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:botjah_app/widgets/care_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Badge;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show open, settle, close, reveal, read;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });
  tearDown(() => Lang.en = false);

  test('lapar dan haus: turun saat terjaga saja, penuh lagi, bisa dibatalkan', () async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2027, 1, 4, 19);
    final p = Progress(clock: () => now);
    await p.load();
    expect((p.need(Act.eat), p.minutesToLow(Act.eat)), (.5, null));
    p.record(Act.eat);
    expect(p.need(Act.eat), 1);
    now = DateTime(2027, 1, 4, 22);
    expect(p.need(Act.eat), .5);
    now = DateTime(2027, 1, 5, 5, 50); // malam tidak dihitung
    expect(p.need(Act.eat), .5);
    expect(p.minutesToLow(Act.eat), 10 + 91);
    now = now.add(const Duration(minutes: 101));
    expect(p.isLow(Act.eat), isTrue);
    expect(p.minutesToLow(Act.eat), 0);
    now = DateTime(2027, 1, 5, 9);
    expect(p.need(Act.eat), 0);
    p.record(Act.eat);
    expect(p.need(Act.eat), 1);
    p.undo(Act.eat);
    expect((p.need(Act.eat), p.count(Act.eat)), (0, 0));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final again = Progress(clock: () => now);
    await again.load();
    expect(again.need(Act.eat), 0);
  });

  test('rekap: per hari, bulan lalu, batas simpan, dan kabar ganti bulan', () async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2027, 1, 30, 9);
    final p = Progress(clock: () => now), told = <DateTime>[];
    await p.load();
    p.onMonth = told.add;
    p.record(Act.water, 8);
    p.setMood(4);
    now = DateTime(2027, 1, 31, 9);
    p.roll();
    p.record(Act.water, 2);
    p.setMood(4);
    expect(told, isEmpty);
    now = DateTime(2027, 2, 1, 9);
    p.roll();
    expect(told, [DateTime(2027, 1)]);
    final r = p.recap(DateTime(2027, 1));
    expect((r.days.length, r.sum(Act.water), r.average(Act.water), r.daysWith(Act.water, 8), r.moodDays(4)), (31, 10, 5.0, 1, 2));
    expect(p.recap(DateTime(2027, 2)).empty, isTrue);
    p.record(Act.eat);
    expect(p.recap(DateTime(2027, 2)).per(Act.eat).first, 1);
    final again = Progress(clock: () => now);
    await again.load();
    expect((again.recap(DateTime(2027, 1)).sum(Act.water), again.firstMonth), (10, DateTime(2027, 1)));
    now = DateTime(2028, 6, 1);
    again.roll();
    expect(again.recap(DateTime(2027, 1)).sum(Act.water), 0);
  });

  test('BOTJAH virtual: lapar, haus, ikut makan, diingatkan makan', () {
    var now = DateTime(2027, 1, 4, 12, 29, 59);
    final v = VirtualBotjah(clock: () => now);
    v.setNeeds(0, null);
    v.tick();
    expect(v.mood, MoodType.hungry);
    v.setNeeds(null, 0);
    v.tick();
    expect(v.mood, MoodType.thirsty);
    v.setNeeds(null, null);
    v.setMeals([Meals.sync, 1, 1, 1, 12, 30]);
    now = now.add(const Duration(seconds: 1));
    v.tick();
    expect((v.popup?.title, v.popup?.message), ('Waktunya makan', 'Kamu sudah makan 1 dari 3 kali'));
    v.eat();
    expect((v.popup, v.mood), (null, MoodType.eating));
    v.dispose();
  });

  test('jalur cadangan saat DNS operator tidak menjawab', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((r) => r.response
        ..write(jsonEncode({'host': r.headers.host}))
        ..close());
      final asked = <String>[];
      final c = netClient(lookup: (h) async {
        asked.add(h);
        return ['127.0.0.1'];
      }, patience: const Duration(milliseconds: 200));
      final r = await c.get(Uri.parse('http://botjah-tidak-ada.invalid:${server.port}/'));
      expect(jsonDecode(r.body), {'host': 'botjah-tidak-ada.invalid'});
      await c.get(Uri.parse('http://127.0.0.1:${server.port}/'));
      expect(asked, ['botjah-tidak-ada.invalid']);
      final bad = netClient(lookup: (_) async => throw const SocketException('x'), patience: const Duration(milliseconds: 200));
      await expectLater(bad.get(Uri.parse('http://botjah-tidak-ada.invalid/')), throwsA(anything));
      await server.close(force: true);
    }, _Real());
  });

  test('bahasa Inggris lengkap', () {
    expect((coupleQuestionsEn.length, coupleQuestionsEn.toSet().length), (coupleQuestions.length, 120));
    for (final q in [...questPool.expand((g) => g), ...weeklyPool]) {
      expect(questEn, contains(q.id));
    }
    for (final b in badges) {
      expect(badgeEn, contains(b.id));
    }
    final server = File('../server/ai/worker.js').readAsStringSync();
    expect(server, contains('Always reply in casual, warm English.'));
  });

  test('lisensi font bisa dibaca', () async {
    final l = await LicenseRegistry.licenses.toList();
    expect(l, isNotNull);
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/fonts/OFL.txt'));
  });

  testWidgets('makan dari Beranda, rekap, lalu ganti bahasa', (t) async {
    final link = await open(t, prefs: {'device_mac': 'DEMO'});
    await reveal(t, find.byTooltip('Aku sudah makan'));
    await t.tap(find.byTooltip('Aku sudah makan'));
    await settle(t);
    expect(link.virtual.mood, MoodType.eating);
    expect(find.text('Kamu sudah makan 1 dari 3 kali'), findsOneWidget);
    expect(find.byType(MealCard), findsOneWidget);
    await reveal(t, find.text('Rekap bulanan'));
    await t.tap(find.text('Rekap bulanan'));
    await settle(t);
    expect(find.byType(RecapScreen), findsOneWidget);
    expect(find.text('rata-rata per hari'), findsOneWidget);
    Navigator.of(t.element(find.byType(RecapScreen))).pop();
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await t.tap(find.text('Bahasa'));
    await settle(t);
    await t.tap(find.text('English'));
    await settle(t);
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Language'), findsOneWidget);
    await t.tap(find.text('Missions').last);
    await settle(t);
    expect(find.text('This week', skipOffstage: false), findsWidgets);
    expect(read<Progress>(t).count(Act.eat), 1);
    await close(t);
  });
}

class _Real extends HttpOverrides {}
