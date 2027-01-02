import 'aman.dart';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lang.dart';
import 'progress_en.dart';

/// Hal yang dihitung untuk misi, lencana, dan catatan harian.
enum Act {
  pet, earTap, shake, charge, dress, desk, // merawat
  chat, voiceChat, lesson, // ngobrol
  moodCheck, water, eat, focus, alarm, // sehat
  guess, guessPerfect, expression, // main
  addFriend, hug, pinch, message, walkie, answer, play, // sosial
  questDone, allDone,
}

enum Need { none, noFriend, friend, couple, virtual }

class Quest {
  final String id, _title;
  String get title => tr(_title, questEn[id] ?? _title);
  final Act act;
  final int target, xp;
  final Need need;
  const Quest(this.id, this._title, this.act, this.target, this.xp, [this.need = Need.none]);
}

class Badge {
  final String id, _title, _how;
  String get title => tr(_title, badgeEn[id]?.$1 ?? _title);
  String get how => tr(_how, badgeEn[id]?.$2 ?? _how);
  final IconData icon;
  final Act? act; // null: dihitung khusus
  final int target;
  const Badge(this.id, this._title, this._how, this.icon, this.act, this.target);
}

/// Satu misi diambil dari tiap kelompok, jadi tiap hari selalu beragam.
const questPool = <List<Quest>>[
  [
    Quest('pet3', 'Elus BOTJAH 3 kali', Act.pet, 3, 15),
    Quest('pet10', 'Manjakan BOTJAH, elus 10 kali', Act.pet, 10, 20),
    Quest('ear5', 'Mainkan telinganya 5 kali', Act.earTap, 5, 15, Need.virtual),
    Quest('shake', 'Goyangkan sampai pusing', Act.shake, 1, 15, Need.virtual),
    Quest('charge', 'Isi baterai BOTJAH', Act.charge, 1, 15, Need.virtual),
    Quest('dress', 'Ganti dandanan BOTJAH', Act.dress, 1, 15),
    Quest('desk', 'Temani kerja di mode meja', Act.desk, 1, 15),
  ],
  [
    Quest('chat1', 'Sapa BOTJAH hari ini', Act.chat, 1, 15),
    Quest('chat5', 'Ngobrol 5 pesan', Act.chat, 5, 20),
    Quest('chat10', 'Curhat panjang, 10 pesan', Act.chat, 10, 30),
    Quest('story', 'Ceritakan 3 hal tentang harimu', Act.chat, 3, 20),
    Quest('lesson1', 'Pakai satu ide obrolan', Act.lesson, 1, 15),
    Quest('lesson3', 'Coba 3 ide obrolan', Act.lesson, 3, 25),
  ],
  [
    Quest('mood', 'Catat perasaanmu', Act.moodCheck, 1, 15),
    Quest('water4', 'Minum 4 gelas air', Act.water, 4, 20),
    Quest('water8', 'Minum 8 gelas air', Act.water, 8, 30),
    Quest('eat3', 'Makan 3 kali hari ini', Act.eat, 3, 20),
    Quest('focus1', 'Selesaikan 1 sesi fokus', Act.focus, 1, 25),
    Quest('focus2', 'Selesaikan 2 sesi fokus', Act.focus, 2, 35),
    Quest('alarm', 'Rapikan alarm BOTJAH', Act.alarm, 1, 15),
  ],
  [
    Quest('guess1', 'Main tebak ekspresi', Act.guess, 1, 20),
    Quest('guess3', 'Main tebak ekspresi 3 ronde', Act.guess, 3, 30),
    Quest('perfect', 'Tebak ekspresi tanpa salah', Act.guessPerfect, 1, 30),
    Quest('face3', 'Coba 3 ekspresi BOTJAH', Act.expression, 3, 15, Need.virtual),
    Quest('face6', 'Coba 6 ekspresi BOTJAH', Act.expression, 6, 20, Need.virtual),
  ],
  [
    Quest('add', 'Tambah satu teman', Act.addFriend, 1, 30, Need.noFriend),
    Quest('hug1', 'Peluk satu teman', Act.hug, 1, 15, Need.friend),
    Quest('hug3', 'Kirim 3 pelukan', Act.hug, 3, 20, Need.friend),
    Quest('msg3', 'Kirim 3 pesan ke teman', Act.message, 3, 20, Need.friend),
    Quest('walkie', 'Kirim pesan suara', Act.walkie, 1, 25, Need.friend),
    Quest('pinch', 'Cubit teman yang lagi diam', Act.pinch, 1, 15, Need.friend),
    Quest('play1', 'Main bareng satu teman', Act.play, 1, 20, Need.friend),
    Quest('answer', 'Jawab pertanyaan berdua', Act.answer, 1, 25, Need.couple),
    Quest('lovehug', 'Peluk pasangan 3 kali', Act.hug, 3, 20, Need.couple),
    Quest('lovemsg', 'Kabari pasangan 2 kali', Act.message, 2, 20, Need.couple),
  ],
];

const weeklyPool = <Quest>[
  Quest('w_quest15', 'Selesaikan 15 misi harian', Act.questDone, 15, 80),
  Quest('w_quest25', 'Selesaikan 25 misi harian', Act.questDone, 25, 120),
  Quest('w_all3', 'Tuntaskan semua misi di 3 hari', Act.allDone, 3, 100),
  Quest('w_chat30', 'Ngobrol 30 pesan', Act.chat, 30, 80),
  Quest('w_focus5', 'Selesaikan 5 sesi fokus', Act.focus, 5, 90),
  Quest('w_water30', 'Minum 30 gelas air', Act.water, 30, 80),
  Quest('w_mood5', 'Catat perasaan di 5 hari', Act.moodCheck, 5, 70),
  Quest('w_guess7', 'Main tebak ekspresi 7 ronde', Act.guess, 7, 80),
  Quest('w_pet40', 'Elus 40 kali', Act.pet, 40, 60),
  Quest('w_hug10', 'Kirim 10 pelukan', Act.hug, 10, 80, Need.friend),
  Quest('w_msg20', 'Kirim 20 pesan ke teman', Act.message, 20, 80, Need.friend),
];

const badges = <Badge>[
  Badge('first', 'Langkah pertama', 'Selesaikan 1 misi', Icons.flag_rounded, Act.questDone, 1),
  Badge('q50', 'Rajin', 'Selesaikan 50 misi', Icons.task_alt_rounded, Act.questDone, 50),
  Badge('q200', 'Andalan', 'Selesaikan 200 misi', Icons.military_tech_rounded, Act.questDone, 200),
  Badge('s3', 'Tiga hari', 'Runtutan 3 hari', Icons.local_fire_department_rounded, null, 3),
  Badge('s7', 'Seminggu penuh', 'Runtutan 7 hari', Icons.whatshot_rounded, null, 7),
  Badge('s30', 'Tak terpisahkan', 'Runtutan 30 hari', Icons.auto_awesome_rounded, null, 30),
  Badge('chat100', 'Teman curhat', 'Kirim 100 pesan ke BOTJAH', Icons.forum_rounded, Act.chat, 100),
  Badge('pet100', 'Tangan lembut', 'Elus 100 kali', Icons.back_hand_rounded, Act.pet, 100),
  Badge('focus10', 'Fokus', 'Selesaikan 10 sesi fokus', Icons.timer_rounded, Act.focus, 10),
  Badge('water50', 'Segar', 'Minum 50 gelas air', Icons.water_drop_rounded, Act.water, 50),
  Badge('eat50', 'Perut kenyang', 'Catat makan 50 kali', Icons.restaurant_rounded, Act.eat, 50),
  Badge('perfect5', 'Pembaca wajah', 'Tebak tanpa salah 5 kali', Icons.psychology_rounded, Act.guessPerfect, 5),
  Badge('friend1', 'Tidak sendiri', 'Tambah teman pertama', Icons.person_add_rounded, Act.addFriend, 1),
  Badge('hug50', 'Tukang peluk', 'Kirim 50 pelukan', Icons.favorite_rounded, Act.hug, 50),
  Badge('walkie10', 'Penyiar', 'Kirim 10 pesan suara', Icons.graphic_eq_rounded, Act.walkie, 10),
  Badge('play20', 'Kawan main', 'Main bareng teman 20 kali', Icons.sports_esports_rounded, Act.play, 20),
  Badge('answer10', 'Saling kenal', 'Jawab 10 pertanyaan berdua', Icons.quiz_rounded, Act.answer, 10),
];

/// Ringkasan satu bulan. Satu isi per tanggal, mulai tanggal 1.
class MonthRecap {
  const MonthRecap(this.month, this.days, this.moods);
  final DateTime month;
  final List<Map<String, int>> days;
  final List<int?> moods; // urutannya sama dengan moodChoices di Beranda

  List<int> per(Act a) => [for (final d in days) d[a.name] ?? 0];
  int sum(Act a) => per(a).fold(0, (x, y) => x + y);
  int daysWith(Act a, int least) => per(a).where((n) => n >= least).length;

  /// Rata-rata di hari yang dicatat saja.
  double average(Act a) => daysWith(a, 1) == 0 ? 0 : sum(a) / daysWith(a, 1);
  int moodDays(int m) => moods.where((x) => x == m).length;
  bool get empty => moods.every((m) => m == null) && days.every((d) => d.values.every((n) => n == 0));
}

/// XP, level, runtutan, misi, dan catatan harian. Semua tersimpan di HP ini.
class Progress extends ChangeNotifier with Aman {
  Progress({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;

  static const levels = [0, 150, 400, 800, 1500, 2400, 3500, 4800, 6300, 8000];
  static List<String> get levelNames => [tr('Kenalan', 'Acquaintance'), tr('Teman', 'Friend'), tr('Dekat', 'Close'), tr('Sahabat', 'Good friend'), tr('Bestie', 'Bestie'), tr('Keluarga', 'Family'), tr('Belahan jiwa', 'Soulmate'), tr('Pelindung', 'Guardian'), tr('Legenda', 'Legend'), tr('Abadi', 'Eternal')];
  static const allBonus = 25;

  int xp = 0;
  Map<String, int> _today = {}, _week = {}, _total = {};
  List<String> dailyIds = [], weeklyIds = [];
  Set<String> claimed = {}, claimedWeek = {}, owned = {};
  bool bonusClaimed = false, swapped = false;
  int _streak = 0, bestStreak = 0;
  String _day = '', _weekKey = '', _streakDay = '', _salt = '';
  Map<String, int> moods = {};
  List<String> _yesterday = [];

  /// Catatan hari-hari sebelumnya untuk rekap. Hari ini ada di [_today].
  Map<String, Map<String, int>> _days = {};
  static const _keepDays = 400;

  /// Kapan terakhir makan dan minum (menit terjaga), dan nilai sebelum itu untuk membatalkan.
  Map<String, int> _last = {}, _before = {};

  // Diisi dari luar: menentukan misi apa yang mungkin dikerjakan
  bool hasFriend = false, hasCouple = false, isVirtual = true;

  /// Lencana baru, untuk dirayakan di layar.
  void Function(Badge)? onBadge;
  void Function(int level)? onLevel;

  /// Bulan berganti dan bulan lalu punya catatan.
  void Function(DateTime month)? onMonth;

  int get level => levelOf(xp);
  static int levelOf(int xp) {
    var l = 1;
    while (l < levels.length && xp >= levels[l]) {
      l++;
    }
    return l;
  }

  String get levelName => levelNames[level - 1];
  bool get maxed => level >= levels.length;
  int get levelStart => levels[level - 1];
  int get levelEnd => maxed ? xp : levels[level];
  double get levelProgress => maxed ? 1 : (xp - levelStart) / (levelEnd - levelStart);

  static String key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  DateTime get _date {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  String get today => key(_date);
  static DateTime _shift(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

  /// Runtutan putus bila kemarin tidak ada misi yang selesai.
  int get streak => _streakDay == today || _streakDay == key(_shift(_date, -1)) ? _streak : 0;
  bool get streakSafe => _streakDay == today;

  int count(Act a) => _today[a.name] ?? 0;
  int total(Act a) => _total[a.name] ?? 0;
  int? get moodToday => moods[today];
  List<(DateTime, int?)> get moodWeek => [for (var i = 6; i >= 0; i--) (_shift(_date, -i), moods[key(_shift(_date, -i))])];

  // ── Lapar dan haus ──────────────────────────────────────────
  static const _span = {Act.eat: 6 * 60, Act.water: 3 * 60}; // dari penuh sampai habis, menit
  static const low = .25;

  /// Menit antara jam 6 dan 22 sejak 1970: malam hari tidak membuat lapar.
  static int _awake(DateTime t) => DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000 * 960 + (t.hour * 60 + t.minute - 360).clamp(0, 960);

  /// 1 penuh, 0 habis. Setengah selama belum pernah dicatat, supaya BOTJAH tidak langsung lapar.
  double need(Act a) {
    final l = _last[a.name];
    return l == null ? .5 : (1 - (_awake(_clock()) - l) / _span[a]!).clamp(0, 1);
  }

  int? lastAt(Act a) => _last[a.name];
  void tick() => notifyListeners();
  bool isLow(Act a) => need(a) < low;

  /// Menit dari sekarang sampai mulai lapar atau haus. null: belum pernah dicatat.
  int? minutesToLow(Act a) {
    final l = _last[a.name];
    if (l == null) return null;
    final now = _clock(), end = l + (_span[a]! * (1 - low)).ceil() + 1, day = end ~/ 960, left = end % 960;
    final at = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
    return DateTime(at.year, at.month, at.day, 6, left).difference(now).inMinutes.clamp(0, 20000);
  }

  // ── Rekap bulanan ───────────────────────────────────────────
  Map<String, int> dayLog(DateTime d) => key(d) == today ? _today : _days[key(d)] ?? const {};

  MonthRecap recap(DateTime month) {
    final n = DateTime(month.year, month.month + 1, 0).day;
    return MonthRecap(DateTime(month.year, month.month), [for (var i = 1; i <= n; i++) dayLog(DateTime(month.year, month.month, i))], [for (var i = 1; i <= n; i++) moods[key(DateTime(month.year, month.month, i))]]);
  }

  /// Bulan pertama yang punya catatan.
  DateTime get firstMonth {
    final all = [..._days.keys, ...moods.keys, today]..sort();
    final d = DateTime.parse(all.first);
    return DateTime(d.year, d.month);
  }

  static final _all = {for (final g in questPool) for (final q in g) q.id: q, for (final q in weeklyPool) q.id: q};
  List<Quest> get daily => [for (final id in dailyIds) if (_all[id] != null) _all[id]!];
  List<Quest> get weekly => [for (final id in weeklyIds) if (_all[id] != null) _all[id]!];

  bool isWeekly(Quest q) => q.id.startsWith('w_');
  int progressOf(Quest q) => min((isWeekly(q) ? _week : _today)[q.act.name] ?? 0, q.target);
  bool isDone(Quest q) => progressOf(q) >= q.target;
  bool isClaimed(Quest q) => (isWeekly(q) ? claimedWeek : claimed).contains(q.id);
  int get doneToday => daily.where(isClaimed).length;
  bool get allClaimed => daily.isNotEmpty && doneToday == daily.length;
  int get waiting => [...daily, ...weekly].where((q) => isDone(q) && !isClaimed(q)).length + (allClaimed && !bonusClaimed ? 1 : 0);

  bool _fits(Quest q) => switch (q.need) {
        Need.none => true,
        Need.noFriend => !hasFriend,
        Need.friend => hasFriend,
        Need.couple => hasCouple,
        Need.virtual => isVirtual,
      };

  void _pickDaily() {
    final r = Random(_hash('$_salt$_day'));
    dailyIds = [
      for (final g in questPool)
        () {
          var c = g.where((q) => _fits(q) && !_yesterday.contains(q.id)).toList();
          if (hasCouple && c.any((q) => q.need == Need.couple)) c = c.where((q) => q.need == Need.couple).toList();
          if (c.isEmpty) c = g.where(_fits).toList();
          return c[r.nextInt(c.length)].id;
        }()
    ];
  }

  void _pickWeekly() {
    final c = weeklyPool.where(_fits).toList()..shuffle(Random(_hash('$_salt$_weekKey')));
    final acts = <Act>{};
    weeklyIds = [for (final q in c) if (acts.length < 3 && acts.add(q.act)) q.id];
  }

  /// Sama di web dan Android (tidak seperti String.hashCode).
  static int _hash(String s) => s.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x3fffffff);

  /// Pergantian hari dan minggu. Aman dipanggil kapan saja.
  void roll() {
    final t = today;
    final d = _date, w = key(_shift(d, 1 - d.weekday));
    var changed = false;
    DateTime? ended;
    if (t != _day) {
      if (_day.isNotEmpty) {
        if (_today.isNotEmpty) _days[_day] = _today;
        final old = key(_shift(d, -_keepDays));
        _days.removeWhere((k, _) => k.compareTo(old) < 0);
        if (_day.substring(0, 7) != t.substring(0, 7)) ended = DateTime.parse('${_day.substring(0, 7)}-01');
        _saveDays();
      }
      _yesterday = dailyIds;
      _day = t;
      _today = {};
      claimed = {};
      bonusClaimed = swapped = false;
      _pickDaily();
      changed = true;
    }
    if (w != _weekKey) {
      _weekKey = w;
      _week = {};
      claimedWeek = {};
      _pickWeekly();
      changed = true;
    }
    if (changed) _done();
    if (ended != null && !recap(ended).empty) onMonth?.call(ended);
  }

  /// Teman/pasangan/alat berubah: ganti misi yang tidak lagi bisa dikerjakan.
  void setContext({required bool friend, required bool couple, required bool virtual}) {
    if (friend == hasFriend && couple == hasCouple && virtual == isVirtual) return;
    final before = '$hasFriend$hasCouple$isVirtual$dailyIds$weeklyIds';
    hasFriend = friend;
    hasCouple = couple;
    isVirtual = virtual;
    if (_day.isEmpty) return;
    for (var i = 0; i < dailyIds.length; i++) {
      final q = _all[dailyIds[i]];
      if (q == null || (!_fits(q) && !isDone(q))) dailyIds[i] = _other(i);
    }
    for (var i = 0; i < weeklyIds.length; i++) {
      final q = _all[weeklyIds[i]];
      if (q != null && (_fits(q) || isDone(q))) continue;
      weeklyIds[i] = weeklyPool.firstWhere((x) => _fits(x) && !weeklyIds.contains(x.id)).id;
    }
    if (before != '$hasFriend$hasCouple$isVirtual$dailyIds$weeklyIds') _done();
  }

  String _other(int group) {
    final c = questPool[group].where((q) => _fits(q) && !dailyIds.contains(q.id) && !isDone(q)).toList();
    return c.isEmpty ? questPool[group].firstWhere(_fits, orElse: () => questPool[group].first).id : c[Random().nextInt(c.length)].id;
  }

  /// Sekali sehari, misi yang belum selesai boleh ditukar.
  bool swap(Quest q) {
    final i = dailyIds.indexOf(q.id);
    if (swapped || i < 0 || isDone(q) || questPool[i].where((x) => _fits(x) && x.id != q.id && !isDone(x)).isEmpty) return false;
    dailyIds[i] = _other(i);
    swapped = true;
    _done();
    return true;
  }

  void record(Act a, [int n = 1]) {
    roll();
    for (final m in [_today, _week, _total]) {
      m[a.name] = (m[a.name] ?? 0) + n;
    }
    if (_span.containsKey(a)) {
      _last[a.name] == null ? _before.remove(a.name) : _before[a.name] = _last[a.name]!;
      _last[a.name] = _awake(_clock());
    }
    _checkBadges();
    _done();
  }

  /// Salah catat makan atau minum.
  void undo(Act a) {
    if (count(a) == 0) return;
    for (final m in [_today, _week, _total]) {
      m[a.name] = max(0, (m[a.name] ?? 0) - 1);
    }
    final b = _before.remove(a.name);
    b == null ? _last.remove(a.name) : _last[a.name] = b;
    _done();
  }

  void setMood(int v) {
    final first = moodToday == null;
    moods[today] = v;
    moods.removeWhere((k, _) => k.compareTo(key(_shift(_date, -_keepDays))) < 0);
    first ? record(Act.moodCheck) : _done();
  }

  /// Ambil hadiah misi. Mengembalikan XP yang didapat.
  int claim(Quest q) {
    roll();
    final current = (isWeekly(q) ? weeklyIds : dailyIds).contains(q.id);
    if (!current || !isDone(q) || isClaimed(q)) return 0;
    if (isWeekly(q)) {
      claimedWeek.add(q.id);
    } else {
      claimed.add(q.id);
      if (_streakDay != today) {
        _streak = streak + 1;
        _streakDay = today;
        bestStreak = max(bestStreak, _streak);
      }
      record(Act.questDone);
      if (allClaimed) record(Act.allDone);
    }
    addXp(q.xp);
    return q.xp;
  }

  int claimBonus() {
    if (!allClaimed || bonusClaimed) return 0;
    bonusClaimed = true;
    addXp(allBonus);
    return allBonus;
  }

  void addXp(int n) {
    final before = level;
    xp += n;
    if (level > before) onLevel?.call(level);
    _checkBadges();
    _done();
  }

  int badgeProgress(Badge b) => min(b.act == null ? bestStreak : total(b.act!), b.target);

  void _checkBadges() {
    for (final b in badges) {
      if (badgeProgress(b) >= b.target && owned.add(b.id)) onBadge?.call(b);
    }
  }

  // ── Simpan ──────────────────────────────────────────────────
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    xp = p.getInt('xp') ?? 0;
    try {
      final j = jsonDecode(p.getString('progress') ?? '{}') as Map;
      Map<String, int> m(String k) => Map<String, int>.from(j[k] as Map? ?? {});
      List<String> l(String k) => List<String>.from(j[k] as List? ?? []);
      _today = m('today');
      _week = m('week');
      _total = m('total');
      moods = m('moods');
      _last = m('last');
      _before = m('before');
      dailyIds = l('daily');
      weeklyIds = l('weekly');
      _yesterday = l('yesterday');
      claimed = l('claimed').toSet();
      claimedWeek = l('claimedWeek').toSet();
      owned = l('owned').toSet();
      _streak = j['streak'] as int? ?? 0;
      bestStreak = j['best'] as int? ?? 0;
      _streakDay = j['streakDay'] as String? ?? '';
      _day = j['day'] as String? ?? '';
      _weekKey = j['weekKey'] as String? ?? '';
      _salt = j['salt'] as String? ?? '';
      bonusClaimed = j['bonus'] == true;
      swapped = j['swapped'] == true;
    } catch (_) {} // data rusak: mulai baru, XP tetap ada
    try {
      _days = {for (final e in (jsonDecode(p.getString('catatan_harian') ?? '{}') as Map).entries) if (DateTime.tryParse('${e.key}') != null) '${e.key}': Map<String, int>.from(e.value as Map)};
    } catch (_) {}
    moods.removeWhere((k, _) => DateTime.tryParse(k) == null);
    if (_salt.isEmpty) _salt = Random().nextInt(1 << 30).toString();
    roll();
    notifyListeners();
  }

  void _done() {
    notifyListeners();
    _save();
  }

  Future<void> _saveDays() async {
    final data = jsonEncode(_days);
    await (await SharedPreferences.getInstance()).setString('catatan_harian', data);
  }

  Future<void> _save() async {
    final data = jsonEncode({
      'today': _today, 'week': _week, 'total': _total, 'moods': moods, 'last': _last, 'before': _before, 'daily': dailyIds, 'weekly': weeklyIds, 'yesterday': _yesterday,
      'claimed': [...claimed], 'claimedWeek': [...claimedWeek], 'owned': [...owned], 'streak': _streak, 'best': bestStreak,
      'streakDay': _streakDay, 'day': _day, 'weekKey': _weekKey, 'salt': _salt, 'bonus': bonusClaimed, 'swapped': swapped,
    });
    final x = xp, p = await SharedPreferences.getInstance();
    await p.setInt('xp', x);
    await p.setString('progress', data);
  }
}
