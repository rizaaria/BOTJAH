import 'package:botjah_app/services/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;
  Future<Progress> open() async {
    final p = Progress(clock: () => now);
    await p.load();
    return p;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 3, 2, 9); // Senin
  });

  int finish(Progress p) {
    for (final q in p.daily) {
      p.record(q.act, q.target);
    }
    return p.daily.fold(0, (s, q) => s + p.claim(q));
  }

  test('5 misi berbeda kelompok, tidak mengulang kemarin, bervariasi', () async {
    final p = await open();
    final seen = <String>{};
    var last = <String>[];
    for (var i = 0; i < 40; i++) {
      expect(p.daily, hasLength(5));
      for (var g = 0; g < 5; g++) {
        expect(questPool[g].map((q) => q.id), contains(p.dailyIds[g]));
      }
      // Kelompok sosial hanya punya satu misi selama belum ada teman
      expect(p.dailyIds.take(4).toSet().intersection(last.take(4).toSet()), isEmpty);
      seen.addAll(last = [...p.dailyIds]);
      now = now.add(const Duration(days: 1));
      p.roll();
    }
    expect(seen.length, greaterThan(20));
  });

  test('misi menyesuaikan teman, pasangan, dan alat', () async {
    final p = await open();
    expect(p.dailyIds.last, 'add');
    p.setContext(friend: true, couple: false, virtual: false);
    for (var i = 0; i < 40; i++) {
      expect(p.daily.any((q) => q.need == Need.virtual || q.need == Need.noFriend || q.need == Need.couple), isFalse);
      now = now.add(const Duration(days: 1));
      p.roll();
    }
    p.setContext(friend: true, couple: true, virtual: false);
    now = now.add(const Duration(days: 1));
    p.roll();
    expect(p.daily.last.need, Need.couple);
  });

  test('hadiah hanya sekali dan hanya bila selesai', () async {
    final p = await open();
    final q = p.daily.first;
    expect(p.claim(q), 0);
    p.record(q.act, q.target);
    expect(p.claim(q), q.xp);
    expect(p.claim(q), 0);
    expect(p.xp, q.xp);
    expect(p.claimBonus(), 0);
    finish(p);
    expect(p.claimBonus(), Progress.allBonus);
    expect(p.claimBonus(), 0);
    expect(p.owned, contains('first'));
  });

  test('runtutan naik, bertahan, lalu putus', () async {
    final p = await open();
    for (var i = 1; i <= 3; i++) {
      finish(p);
      expect(p.streak, i);
      now = now.add(const Duration(days: 1));
      p.roll();
    }
    expect((p.streak, p.streakSafe), (3, false));
    now = now.add(const Duration(days: 1));
    p.roll();
    expect(p.streak, 0);
    expect((p.bestStreak, p.owned.contains('s3')), (3, true));
    finish(p);
    expect(p.streak, 1);
  });

  test('misi mingguan ganti hari Senin, hitungan harian ganti tiap hari', () async {
    final p = await open();
    final w = [...p.weeklyIds];
    expect(w, hasLength(3));
    p.record(Act.pet, 4);
    now = now.add(const Duration(days: 6));
    p.roll();
    expect((p.count(Act.pet), p.total(Act.pet), p.weeklyIds.join()), (0, 4, w.join()));
    p.claimedWeek.add(w.first);
    now = now.add(const Duration(days: 1));
    p.roll();
    expect(p.claimedWeek, isEmpty);
  });

  test('tukar misi sekali sehari, tersimpan setelah dibuka lagi', () async {
    final p = await open();
    final q = p.daily[1];
    expect(p.swap(q), isTrue);
    expect(p.dailyIds, isNot(contains(q.id)));
    expect(p.swap(p.daily[2]), isFalse);
    p.setMood(3);
    p.setMood(1);
    await Future<void>.delayed(Duration.zero);
    final b = await open();
    expect((b.dailyIds.join(), b.moodToday, b.count(Act.moodCheck), b.swapped), (p.dailyIds.join(), 1, 1, true));
  });

  test('level dan data rusak', () async {
    SharedPreferences.setMockInitialValues({'xp': 160, 'progress': '{rusak'});
    final p = await open();
    expect((p.level, p.levelName, p.daily.length), (2, 'Teman', 5));
    var naik = 0;
    p.onLevel = (l) => naik = l;
    p.addXp(300);
    expect(naik, 3);
    p.addXp(99999);
    expect((p.level, p.levelProgress), (10, 1.0));
  });
}
