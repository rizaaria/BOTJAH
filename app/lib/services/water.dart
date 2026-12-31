import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pengingat minum untuk pengguna. Jadwal ini dikirim ke BOTJAH dan ke alarm Android,
/// jadi keduanya bisa mengingatkan sendiri walau aplikasinya ditutup.
class Water extends ChangeNotifier {
  static const goal = 8; // sama dengan WATER_GOAL di firmware dan TARGET di Minum.kt
  static const maxTimes = 8;
  static const defaults = [9 * 60, 12 * 60, 15 * 60, 18 * 60];

  bool on = false;
  List<int> times = defaults; // menit sejak tengah malam, urut

  /// Yang benar-benar mengingatkan.
  List<int> get active => on ? times : const [];

  static String label(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    on = p.getBool('minum_on') ?? false;
    final t = [for (final x in p.getStringList('minum_jam') ?? const <String>[]) int.tryParse(x) ?? -1].where((x) => x >= 0 && x < 1440).toSet().toList()..sort();
    times = t.isEmpty ? defaults : t.take(maxTimes).toList();
    if (on) notifyListeners();
  }

  Future<void> enable(bool v) => _set(v, times);

  Future<void> add(int m) async {
    if (times.length < maxTimes && !times.contains(m)) await _set(on, [...times, m]..sort());
  }

  /// Jam terakhir dihapus berarti pengingatnya mati.
  Future<void> remove(int m) {
    final t = times.where((x) => x != m).toList();
    return t.isEmpty ? _set(false, defaults) : _set(on, t);
  }

  Future<void> _set(bool v, List<int> t) async {
    on = v;
    times = t;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('minum_on', v);
    await p.setStringList('minum_jam', [for (final x in t) '$x']);
  }

  /// Format firmware: [0x10, aktif, gelas hari ini, jumlah, jam, menit, ...]
  List<int> payload(int glasses) => [0x10, on ? 1 : 0, glasses.clamp(0, 255), times.length, for (final m in times) ...[m ~/ 60, m % 60]];
}
