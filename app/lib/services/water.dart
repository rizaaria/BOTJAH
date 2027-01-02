import 'aman.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pengingat harian untuk pengguna. Jadwalnya dikirim ke BOTJAH dan ke alarm Android,
/// jadi keduanya bisa mengingatkan sendiri walau aplikasinya ditutup.
abstract class Reminder extends ChangeNotifier with Aman {
  Reminder(this._key, this._sync, this._defaults) : times = _defaults;
  static const maxTimes = 8;
  final String _key; // juga nama pengingat di sisi Android
  final int _sync;
  final List<int> _defaults;
  int get target;

  bool on = false;
  List<int> times; // menit sejak tengah malam, urut

  /// Yang benar-benar mengingatkan.
  List<int> get active => on ? times : const [];

  static String label(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    on = p.getBool('${_key}_on') ?? false;
    final t = [for (final x in p.getStringList('${_key}_jam') ?? const <String>[]) int.tryParse(x) ?? -1].where((x) => x >= 0 && x < 1440).toSet().toList()..sort();
    times = t.isEmpty ? _defaults : t.take(maxTimes).toList();
    if (on) notifyListeners();
  }

  Future<void> enable(bool v) => _set(v, times);

  Future<void> add(int m) async {
    if (times.length < maxTimes && !times.contains(m)) await _set(on, [...times, m]..sort());
  }

  /// Jam terakhir dihapus berarti pengingatnya mati.
  Future<void> remove(int m) {
    final t = times.where((x) => x != m).toList();
    return t.isEmpty ? _set(false, _defaults) : _set(on, t);
  }

  Future<void> _set(bool v, List<int> t) async {
    on = v;
    times = t;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('${_key}_on', v);
    await p.setStringList('${_key}_jam', [for (final x in t) '$x']);
  }

  /// Format firmware: [jenis, aktif, jumlah hari ini, banyak jam, jam, menit, ...]
  List<int> payload(int count) => [_sync, on ? 1 : 0, count.clamp(0, 255), times.length, for (final m in times) ...[m ~/ 60, m % 60]];
}

/// Target sama dengan WATER_GOAL di firmware dan Pengingat.kt.
class Water extends Reminder {
  Water() : super('minum', sync, defaults);
  static const label = Reminder.label;
  static const sync = 0x10, goal = 8, defaults = [9 * 60, 12 * 60, 15 * 60, 18 * 60];
  @override
  int get target => goal;
}

/// Target sama dengan MEAL_GOAL di firmware dan Pengingat.kt.
class Meals extends Reminder {
  Meals() : super('makan', sync, defaults);
  static const sync = 0x11, goal = 3, defaults = [7 * 60, 12 * 60 + 30, 18 * 60 + 30];
  @override
  int get target => goal;
}
