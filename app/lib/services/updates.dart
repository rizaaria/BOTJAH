import 'aman.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/botjah_device.dart';
import '../theme.dart';
import 'ble_service.dart';
import 'net.dart';
import 'ota_sender.dart';
import 'progress.dart';
import '../lang.dart';

/// Sama dengan `version` di pubspec.yaml (dijaga test/updates_test.dart).
const appVersion = '1.10.0';

class Release {
  const Release(this.version, this._note, [this.file = '', this._noteEn = '']);
  final String version, file, _note, _noteEn;
  String get note => tr(_note, _noteEn.isEmpty ? _note : _noteEn);
}

/// Latar baru, aplikasi baru, dan firmware baru dari pembaruan/katalog.json di GitHub Pages. Tanpa server sendiri.
class Updates extends ChangeNotifier with Aman {
  Updates({this.enabled = true, http.Client? client}) : _http = client ?? netClient();
  static const base = 'https://rizaaria.github.io/BOTJAH/pembaruan/';
  static const apk = 'https://github.com/rizaaria/BOTJAH/releases/latest/download/BOTJAH.apk';
  static const _every = Duration(hours: 12);
  final bool enabled;
  final http.Client _http;

  Release? _app, _firmware;

  /// Alamat perantara AI bersama (server/ai), "ai" di katalog. null: belum dipasang.
  String? ai;
  DateTime? _checked;
  String _told = '';
  bool checking = false;

  /// Dipanggil sekali untuk tiap versi aplikasi baru.
  void Function(String version)? onNew;

  Release? get app => _app != null && newer(_app!.version, appVersion) ? _app : null;
  Release? firmwareFor(BotjahDevice d) => !d.isDemo && d.info != null && _firmware != null && newer(_firmware!.version, d.info!.firmware) ? _firmware : null;

  /// "1.10.0" lebih baru dari "1.9.3".
  static bool newer(String a, String b) {
    final x = a.split('.').map(int.tryParse).toList(), y = b.split('.').map(int.tryParse).toList();
    if (x.contains(null) || y.contains(null)) return false;
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i]! : 0) - (i < y.length ? y[i]! : 0);
      if (d != 0) return d > 0;
    }
    return false;
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _told = p.getString('katalog_kabar') ?? '';
    final t = p.getInt('katalog_waktu');
    if (t != null) _checked = DateTime.fromMillisecondsSinceEpoch(t);
    final s = p.getString('katalog');
    if (s != null) _read(s);
  }

  /// false bila tidak bisa dihubungi. Katalog terakhir tetap dipakai.
  Future<bool> check({bool force = false}) async {
    if (!enabled || checking) return true;
    await _tell();
    final now = DateTime.now();
    if (!force && _checked != null && now.difference(_checked!).abs() < _every) return true;
    checking = true;
    notifyListeners();
    try {
      final r = await _http.get(Uri.parse('${base}katalog.json')).timeout(const Duration(seconds: 15));
      final s = r.statusCode == 200 && r.bodyBytes.length < 100000 ? utf8.decode(r.bodyBytes) : '';
      if (!_read(s)) return false;
      _checked = now;
      final p = await SharedPreferences.getInstance();
      await p.setString('katalog', s);
      await p.setInt('katalog_waktu', now.millisecondsSinceEpoch);
      await _tell();
      return true;
    } catch (e) {
      debugPrint('[Pembaruan] $e');
      return false;
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> _tell() async {
    final v = app?.version;
    if (v == null || v == _told || onNew == null) return;
    _told = v;
    onNew!(v);
    await (await SharedPreferences.getInstance()).setString('katalog_kabar', v);
  }

  bool _read(String s) {
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      _app = _release(j['aplikasi']);
      _firmware = _release(j['firmware'], file: true);
      final u = Uri.tryParse('${j['ai'] ?? ''}');
      ai = u != null && u.isScheme('https') && u.host.isNotEmpty && !u.hasQuery && u.userInfo.isEmpty ? '$u'.replaceAll(RegExp(r'/+$'), '') : null;
      Backdrop.extra = [for (final x in j['latar'] as List? ?? const []) _backdrop(x)].nonNulls.toList();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Release? _release(Object? o, {bool file = false}) {
    if (o is! Map) return null;
    final v = '${o['versi']}', f = '${o['berkas'] ?? ''}';
    if (!RegExp(r'^\d+(\.\d+)*$').hasMatch(v) || file && !RegExp(r'^[\w-][\w.-]*$').hasMatch(f)) return null;
    return Release(v, '${o['catatan'] ?? ''}', f, '${o['catatan_en'] ?? ''}');
  }

  /// Satu latar yang salah tulis dilewati, yang lain tetap tampil.
  static Backdrop? _backdrop(Object? o) {
    if (o is! Map) return null;
    Color? c(String k) {
      final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch('${o[k]}');
      return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
    }

    final id = o['id'], name = o['nama'], level = o['level'], top = c('atas'), bottom = c('bawah'), floor = c('lantai');
    if (id is! String || id.isEmpty || name is! String || name.isEmpty || top == null || bottom == null || floor == null) return null;
    return Backdrop(name, level is int ? level.clamp(1, Progress.levels.length) : 1, top, bottom, floor,
        dark: o['gelap'] == true, id: id, english: o['nama_en'] is String ? o['nama_en'] as String : null, motif: Motif.values.asNameMap()['${o['motif']}'] ?? Motif.polos);
  }

  // ── Firmware ─────────────────────────────────────────────────
  double? progress; // null: tidak sedang memasang
  String? result;
  bool failed = false;

  Future<void> install(BleService ble, Release f) async {
    if (progress != null) return;
    progress = 0;
    result = null;
    failed = false;
    notifyListeners();
    try {
      final r = await _http.get(Uri.parse('$base${f.file}')).timeout(const Duration(seconds: 90));
      if (r.statusCode != 200) throw http.ClientException('${r.statusCode}');
      var shown = 0;
      await ble.updateFirmware(r.bodyBytes, (v) {
        progress = v;
        if ((v * 100).floor() == shown) return;
        shown = (v * 100).floor();
        notifyListeners();
      });
      result = tr('Firmware terkirim. BOTJAH menyala ulang dan tersambung lagi sendiri.', 'Firmware sent. BOTJAH restarts and reconnects by itself.');
    } on OtaError catch (e) {
      failed = true;
      result = e.message;
    } catch (e) {
      debugPrint('[Pembaruan] $e');
      failed = true;
      result = tr('Firmware gagal diunduh. Periksa internet, lalu coba lagi.', 'Could not download the firmware. Check your internet, then try again.');
    }
    progress = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _http.close();
    super.dispose();
  }
}
