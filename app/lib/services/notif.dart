import 'aman.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notifikasi saat aplikasi ditutup (Android). Kiriman teman membangunkan aplikasi lewat Firebase (Dorong.kt).
/// Cadangannya CekService.kt (berkala), dan JagaService.kt menjaga BOTJAH di dekat HP tetap tersambung.
class Notif extends ChangeNotifier with Aman {
  Notif({bool? supported}) : supported = supported ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  static const channel = MethodChannel('botjah/notif');
  final bool supported;

  /// Menyala di latar belakang, dipilih pengguna.
  bool on = false;

  /// Kiriman masuk seketika, dengan satu notifikasi tetap (syarat Android). Mati: dicek kira-kira tiap 15 menit, tanpa notifikasi tetap.
  bool instant = false;
  bool allowed = false; // izin menampilkan notifikasi
  bool unlimited = false; // bebas dari penghemat baterai
  bool _asked = false;

  /// Dinyalakan sistem tanpa layar, misalnya sesudah HP dihidupkan ulang.
  bool headless = false;

  /// Tujuan notifikasi yang diketuk: id teman, 'botjah', 'minum', atau 'makan'.
  void Function(String target)? _onOpen;
  String? _opened;
  VoidCallback? onBeat;

  /// Alamat FCM HP ini. null: belum diketahui, kosong: notifikasi mati.
  String? push;
  void Function(String? address)? onAddress;

  /// Kiriman terenkripsi dari teman yang dibawa FCM.
  Future<void> Function(String data)? _onPush;
  set onPush(Future<void> Function(String data)? f) {
    _onPush = f;
    if (f != null && supported) _collect();
  }

  /// Nilai dari google-services.json, null bila aplikasi dibangun tanpa Firebase.
  Future<Map<Object?, Object?>?> firebase() async => supported ? await _call<Map<Object?, Object?>>('firebase') : null;

  bool _collecting = false, _again = false;
  Future<void> _collect() async {
    if (_collecting) {
      _again = true;
      return;
    }
    _collecting = true;
    do {
      _again = false;
      for (final d in await _call<List<Object?>>('ambil') ?? const []) {
        try {
          await _onPush?.call('$d');
        } catch (_) {}
      }
    } while (_again);
    _collecting = false;
    await _call<void>('selesai');
  }

  Future<void> _address() async {
    final t = on ? await _call<String>('alamat') : '';
    if (t == null || t == push) return;
    push = t;
    onAddress?.call(t);
    notifyListeners();
  }

  set onOpen(void Function(String target)? f) {
    _onOpen = f;
    final o = _opened;
    if (f == null || o == null) return;
    _opened = null;
    f(o);
  }

  Future<void> load() async {
    if (!supported) return;
    final p = await SharedPreferences.getInstance();
    _asked = p.containsKey('notif_on');
    on = p.getBool('notif_on') ?? false;
    instant = p.getBool('notif_seketika') ?? false;
    channel.setMethodCallHandler((c) async {
      if (c.method == 'denyut') onBeat?.call();
      if (c.method == 'dorong' && _onPush != null) await _collect();
      if (c.method == 'alamat') await _address();
      if (c.method == 'buka') {
        _opened = c.arguments as String;
        onOpen = _onOpen;
      }
    });
    final s = await _call<Map<Object?, Object?>>('siap');
    headless = s?['tanpaLayar'] == true;
    _opened = s?['buka'] as String? ?? _opened;
    if (on && !headless) await _apply();
    _address().ignore();
    await refresh();
  }

  /// Dicek ulang tiap aplikasi dibuka, karena izin bisa diubah di pengaturan HP.
  Future<void> refresh() async {
    if (!supported) return;
    try {
      allowed = await Permission.notification.isGranted;
      unlimited = await Permission.ignoreBatteryOptimizations.isGranted;
    } catch (_) {}
    notifyListeners();
  }

  /// Ditawarkan sekali saat fitur teman atau alat pertama dipakai.
  Future<void> offer() async {
    if (supported && !_asked) await enable(true);
  }

  Future<void> enable(bool v) async {
    if (!supported) return;
    on = v;
    _asked = true;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('notif_on', v);
    try {
      if (v && !await Permission.notification.isGranted) await Permission.notification.request();
    } catch (_) {}
    await _apply();
    _address().ignore();
    await refresh();
  }

  Future<void> setInstant(bool v) async {
    if (!supported) return;
    instant = v;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('notif_seketika', v);
    await _apply();
  }

  Future<void> _apply() async {
    await _call<void>('berkala', on && !instant);
    await _call<bool>('jaga', on && instant);
  }

  /// Minta izin menampilkan notifikasi, tanpa menyalakan layanan latar belakang.
  Future<void> ask() async {
    if (!supported) return;
    try {
      if (!await Permission.notification.isGranted) await Permission.notification.request();
    } catch (_) {}
    await refresh();
  }

  /// Jadwal [what] ('minum' atau 'makan'), menit sejak tengah malam, untuk alarm Android. Kosong berarti mati.
  void remind(String what, List<int> times, int count, String day) {
    if (supported) _call<void>('ingatkan', {'apa': what, 'jam': times, 'jumlah': count, 'hari': day});
  }

  /// Bahasa notifikasi yang dibuat tanpa mesin Dart.
  void language(String code) {
    if (supported) _call<void>('bahasa', code);
  }

  Future<void> openSettings() async => openAppSettings();

  Future<void> askUnlimited() async {
    try {
      await Permission.ignoreBatteryOptimizations.request();
    } catch (_) {}
    await refresh();
  }

  /// Buka di browser HP. false bila tidak bisa.
  Future<bool> openLink(String url) async => supported && await _call<bool>('tautan', url) == true;

  void show(String target, String title, String body) {
    if (supported) _call<void>('tampil', {'tag': target, 'judul': title, 'isi': body});
  }

  /// Isi widget di layar depan (Beranda.kt). [eat] dan [water]: Progress.lastAt.
  void homeWidget(String name, String level, int? eat, int? water) {
    if (supported) _call<void>('beranda', {'nama': name, 'level': level, 'makan': eat ?? -1, 'minum': water ?? -1});
  }

  /// false: HP ini tidak bisa menawarkan, widget dipasang dari layar depan.
  Future<bool> pinWidget() async => supported && await _call<bool>('pasangBeranda') == true;

  void clear(String target) {
    if (supported) _call<void>('hapus', target);
  }

  Future<T?> _call<T>(String m, [Object? a]) async {
    try {
      return await channel.invokeMethod<T>(m, a);
    } catch (e) {
      debugPrint('[Notif] $m: $e');
      return null;
    }
  }
}
