import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lang.dart';
import '../models/botjah_device.dart';
import 'account.dart';
import 'ai_service.dart';
import 'botjah_link.dart' show LinkKeyStore;
import 'foto_latar.dart';
import 'progress.dart';
import 'social.dart';
import 'updates.dart' show appVersion;

/// Satu dokumen di akun. [sign] adalah isinya tanpa bagian yang berubah terus (misalnya kapan teman terakhir terlihat).
class Part {
  final String data, sign;
  Part(this.data, [String? s]) : sign = sha1.convert(utf8.encode(s ?? data)).toString();
}

enum Found { empty, same, restored, ask }

/// Mencadangkan isi aplikasi ke akun (Firestore) dan mengembalikannya di HP baru.
///
///     users/{uid}            email, nama, hp yang aktif, terakhir dipakai, dan alatnya (kode, firmware, terakhir tersambung)
///     users/{uid}/data/{id}  d = isi (JSON), t = waktu
///
/// Hanya dokumen yang berubah yang ditulis, paling sering tiap 5 menit, supaya jatah gratis cukup.
class Sync extends ChangeNotifier {
  Sync(this.account, {SeedStore? seed, KeyStore? aiKey, SeedStore? linkKey})
      : _seed = seed ?? DeviceSeedStore(),
        _aiKey = aiKey ?? SecureKeyStore(),
        _linkKey = linkKey ?? LinkKeyStore();
  final Account account;
  final SeedStore _seed, _linkKey;
  final KeyStore _aiKey;

  static const _profile = {'botjah_name', 'body_color', 'ears', 'tail', 'latar', 'face_only', 'hiasan', 'baju', 'alarms', 'minum_on', 'minum_jam', 'makan_on', 'makan_jam', 'suara_ai', 'jawab_suara', 'gaya_suara', 'social_name'};
  static const _signs = 'awan_sidik', _owner = 'akun_uid', _mail = 'akun_email', _phone = 'hp_id', _seen = 'alat_waktu';
  static const every = Duration(minutes: 5), _maxDoc = 900000;

  DateTime? last; // pencadangan terakhir yang berhasil
  bool busy = false, failed = false, _disposed = false;
  Timer? _timer;

  /// Alat asli sedang tersambung (main.dart).
  bool Function()? deviceLive;

  /// Menutup semua layanan, menjalankan perubahan, lalu membangun aplikasi lagi (main.dart).
  Future<void> Function(Future<void> Function() change)? relaunch;
  bool _closing = false;

  /// Keluar: isi HP ini dikosongkan. Yang di akun tetap ada.
  Future<void> leave([String why = '']) async {
    _closing = true;
    try {
      await relaunch!(() async {
        await wipe();
        await account.forget(why);
      });
    } finally {
      _closing = false;
    }
  }

  /// Hapus akun selamanya. false: dibatalkan. [bye] memberi tahu teman-teman lebih dulu.
  Future<bool> deleteAccount(Future<void> Function() bye) async {
    if (!await account.confirmOwner()) return false;
    _closing = true;
    try {
      await bye();
      await erase();
      await account.deleteLogin();
    } catch (_) {
      _closing = false;
      rethrow;
    }
    await leave(tr('Akunmu sudah dihapus.', 'Your account has been deleted.'));
    return true;
  }

  Future<void> start() async {
    if (!account.supported) return;
    final t = (await SharedPreferences.getInstance()).getInt('awan_waktu');
    if (t != null) last = DateTime.fromMillisecondsSinceEpoch(t);
    _timer ??= Timer.periodic(every, (_) => push());
    _notify();
  }

  String get _user => '${account.setup!.root}/users/${account.uid}';
  String _url(String path) => '${account.setup!.dbUrl}/$path';

  static Never _fail(int code) => throw AccountException(code == 429
      ? tr('Pencadangan sedang penuh. Dicoba lagi nanti.', 'Backup is busy. It will retry later.')
      : tr('Data akun belum bisa dibuka. Coba lagi sebentar.', 'Could not open your account data. Try again in a moment.'));

  // ── Isi HP ────────────────────────────────────────────────
  Future<Map<String, Part>> collect() async {
    final p = await SharedPreferences.getInstance(), out = <String, Part>{};
    Part? keys(List<String> names) {
      final m = {for (final k in names) if (p.get(k) != null) k: p.get(k)!};
      return m.isEmpty ? null : Part(jsonEncode(m));
    }

    final profile = {for (final k in _profile) if (p.get(k) != null) k: p.get(k)!};
    // Alat asli dipasangkan ulang di HP baru, tapi BOTJAH virtual langsung bisa dipakai
    if (p.getString('device_mac') == BotjahDevice.demoMac) profile['device_mac'] = BotjahDevice.demoMac;
    if (profile.isNotEmpty) out['profil'] = Part(jsonEncode(profile));
    final progress = keys(['xp', 'progress']), days = keys(['catatan_harian']);
    if (progress != null) out['kemajuan'] = progress;
    if (days != null) out['catatan'] = days;
    for (final c in _list(p.getString('ai_chats'))) {
      out['c_${(c as Map)['i']}'] = Part(jsonEncode(c));
    }
    final seed = await _seed.read();
    if (seed != null) {
      final j = _map(p.getString('social'));
      final msgs = j.remove('m') as Map? ?? {};
      j.remove('o'); // kiriman yang masih menunggu tetap di HP ini, supaya tidak terkirim dua kali
      for (final e in msgs.entries) {
        if ((e.value as List).isNotEmpty) out['p_${e.key}'] = Part(jsonEncode(e.value));
      }
      final calm = {
        ...j,
        'f': [for (final f in j['f'] as List? ?? []) Map.of(f as Map)..removeWhere((k, _) => const {'s', 'm', 'u', 'g', 'gd'}.contains(k))],
      }..remove('s');
      out['teman'] = Part(jsonEncode({'kunci': seed, 'isi': j}), jsonEncode([seed, calm]));
    }
    out.removeWhere((_, v) => v.data.length > _maxDoc);
    return out;
  }

  static Map<String, Object?> _map(String? s) {
    try {
      return Map<String, Object?>.from(jsonDecode(s ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  static List<Object?> _list(String? s) {
    try {
      return List<Object?>.from(jsonDecode(s ?? '[]') as List);
    } catch (_) {
      return [];
    }
  }

  /// Ada yang layak dipertahankan di HP ini.
  Future<bool> hasLocal() async {
    final p = await SharedPreferences.getInstance();
    return (p.getString('device_mac') ?? '').isNotEmpty || (p.getInt('xp') ?? 0) > 0 || _list(p.getString('ai_chats')).isNotEmpty || await _seed.read() != null;
  }

  // ── Awan ──────────────────────────────────────────────────
  Future<String?> _activePhone() async {
    final r = await account.send('GET', _url(_user), auth: true);
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _fail(r.statusCode);
    return ((Account.body(r)['fields'] as Map?)?['hp'] as Map?)?['stringValue'] as String?;
  }

  Future<Map<String, String>> download() async {
    final out = <String, String>{};
    String? page;
    do {
      final r = await account.send('GET', _url('$_user/data?pageSize=100${page == null ? '' : '&pageToken=${Uri.encodeQueryComponent(page)}'}'), auth: true);
      if (r.statusCode != 200) _fail(r.statusCode);
      final j = Account.body(r);
      for (final d in j['documents'] as List? ?? const []) {
        final v = ((d as Map)['fields'] as Map?)?['d'];
        if (v is Map && v['stringValue'] is String) out['${d['name']}'.split('/').last] = v['stringValue'] as String;
      }
      page = j['nextPageToken'] as String?;
    } while (page != null && page.isNotEmpty);
    return out;
  }

  static String _newId() => List.generate(20, (_) => 'abcdefghijkmnpqrstuvwxyz23456789'[Random.secure().nextInt(32)]).join();

  /// Kode dan firmware alat asli yang dipasangkan, dan kapan terakhir tersambung. null = tidak ada, dan catatan lamanya dihapus.
  Future<Map<String, Object>?> _device(SharedPreferences p, int now) async {
    final i = DeviceInfo.parse([for (final x in p.getStringList('device_info') ?? const <String>[]) int.tryParse(x) ?? -1]);
    if (i == null) return null;
    if (deviceLive?.call() ?? false) await p.setInt(_seen, now);
    return {'alat': {'stringValue': i.code}, 'fw': {'stringValue': i.firmware}, 'alat_terakhir': {'integerValue': '${p.getInt(_seen) ?? 0}'}};
  }

  Map<String, Object> _userWrite(String phone, {int? level, Map<String, Object>? device}) {
    Object s(String v) => {'stringValue': v};
    Object n(int v) => {'integerValue': '$v'};
    final f = {'email': s(account.email), 'nama': s(account.name), 'hp': s(phone), 'versi': s(appVersion), 'terakhir': n(DateTime.now().millisecondsSinceEpoch), if (level != null) 'level': n(level), ...?device};
    return {'update': {'name': _user, 'fields': f}, 'updateMask': {'fieldPaths': {...f.keys, 'alat', 'fw', 'alat_terakhir'}.toList()}};
  }

  Future<void> _commit(List<Object> writes) async {
    // Batas Firestore 10 MiB per kiriman
    var batch = <Object>[], size = 0;
    Future<void> flush() async {
      if (batch.isEmpty) return;
      final r = await account.send('POST', _url('${account.setup!.root}:commit'), auth: true, json: {'writes': batch});
      if (r.statusCode != 200) {
        debugPrint('[Awan] ${r.statusCode} ${Account.errorOf(r)}');
        _fail(r.statusCode);
      }
      batch = [];
      size = 0;
    }

    for (final w in writes) {
      final n = jsonEncode(w).length;
      if (batch.length >= 200 || size + n > 4000000) await flush();
      batch.add(w);
      size += n;
    }
    await flush();
  }

  /// Kirim yang berubah. false: gagal, dicoba lagi nanti.
  Future<bool> push({bool force = false}) async {
    final now = _running;
    if (now != null) {
      if (!force) return now;
      await now;
    }
    return _running ??= _push(force).whenComplete(() => _running = null);
  }

  Future<bool>? _running;
  Future<bool> _push(bool force) async {
    if (!account.ready || _disposed || _closing) return false;
    busy = true;
    _notify();
    try {
      final p = await SharedPreferences.getInstance(), parts = await collect();
      final old = Map<String, String>.from(_map(p.getString(_signs)));
      final changed = parts.entries.where((e) => old[e.key] != e.value.sign).toList(), gone = old.keys.where((k) => !parts.containsKey(k)).toList();
      if (!force && changed.isEmpty && gone.isEmpty && last != null && DateTime.now().difference(last!).inMinutes < 60) return true;
      final mine = p.getString(_phone);
      final active = await _activePhone();
      if (active != null && active != mine) {
        await leave(tr('Akunmu sedang dipakai di HP lain. Masuk lagi untuk memindahkannya ke HP ini.', 'Your account is in use on another phone. Sign in again to move it to this phone.'));
        return false;
      }
      final now = DateTime.now();
      await _commit([
        _userWrite(mine ?? '', level: Progress.levelOf(p.getInt('xp') ?? 0), device: await _device(p, now.millisecondsSinceEpoch)),
        for (final e in changed)
          {
            'update': {
              'name': '$_user/data/${e.key}',
              'fields': {'d': {'stringValue': e.value.data}, 't': {'integerValue': '${now.millisecondsSinceEpoch}'}},
            }
          },
        for (final k in gone) {'delete': '$_user/data/$k'},
      ]);
      await p.setString(_signs, jsonEncode({for (final e in parts.entries) e.key: e.value.sign}));
      await p.setInt('awan_waktu', now.millisecondsSinceEpoch);
      last = now;
      failed = false;
      return true;
    } catch (e) {
      debugPrint('[Awan] $e');
      failed = true;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  // ── Masuk ─────────────────────────────────────────────────
  Map<String, String> _cloud = {};

  /// Ringkasan isi akun untuk pilihan di layar: level, teman, obrolan.
  (int, int, int) get cloudSummary {
    final xp = _map(_cloud['kemajuan'])['xp'];
    final friends = ((_map(_cloud['teman'])['isi'] as Map?)?['f'] as List? ?? []).length;
    return (Progress.levelOf(xp is int ? xp : 0), friends, _cloud.keys.where((k) => k.startsWith('c_')).length);
  }

  /// Sesudah login: cocokkan isi akun dengan isi HP. [Found.ask] = keduanya ada isinya, pengguna memilih.
  Future<Found> meet() async {
    final p = await SharedPreferences.getInstance();
    final owner = p.getString(_owner), active = await _activePhone();
    _cloud = await download();
    // Akun yang dibuat ulang dengan email yang sama tetap memakai isi HP ini
    if (_cloud.isEmpty) return owner == null || owner == account.uid || p.getString(_mail) == account.email ? Found.empty : Found.restored;
    if (owner == account.uid && active == p.getString(_phone)) return Found.same;
    // Isi HP milik akun lain sudah ada di akun itu, jadi tidak ditawarkan ke akun ini
    if (owner == null && await hasLocal()) return Found.ask;
    return Found.restored;
  }

  /// HP ini jadi pemegang akun. [keep] = isi HP dipertahankan dan menggantikan isi akun.
  Future<void> settle({required bool keep}) async {
    final p = await SharedPreferences.getInstance();
    if (!keep) {
      await wipe();
      await _restore(_cloud);
    }
    final phone = _newId();
    await p.setString(_phone, phone);
    await p.setString(_owner, account.uid);
    await p.setString(_mail, account.email);
    // Sidik kosong: semua isi dikirim lagi, dan dokumen yang tidak ada di HP ini dihapus
    await p.setString(_signs, jsonEncode(keep ? {for (final k in _cloud.keys) k: ''} : {for (final e in (await collect()).entries) e.key: e.value.sign}));
    await _commit([_userWrite(phone)]);
    _cloud = {};
  }

  Future<void> _restore(Map<String, String> docs) async {
    final p = await SharedPreferences.getInstance();
    Future<void> put(String k, Object? v) async => switch (v) {
          int() => await p.setInt(k, v),
          bool() => await p.setBool(k, v),
          double() => await p.setDouble(k, v),
          String() => await p.setString(k, v),
          List() => await p.setStringList(k, List<String>.from(v)),
          _ => null,
        };
    const allowed = {..._profile, 'device_mac', 'xp', 'progress', 'catatan_harian'};
    for (final id in ['profil', 'kemajuan', 'catatan']) {
      for (final e in _map(docs[id]).entries) {
        if (allowed.contains(e.key)) await put(e.key, e.value);
      }
    }
    final chats = [for (final e in docs.entries) if (e.key.startsWith('c_')) _map(e.value)].where((c) => c['a'] is int).toList()
      ..sort((a, b) => (b['a'] as int).compareTo(a['a'] as int));
    if (chats.isNotEmpty) await p.setString('ai_chats', jsonEncode(chats));
    final t = _map(docs['teman']);
    if (t['kunci'] is String && t['isi'] is Map) {
      await p.setString('social', jsonEncode({
        ...t['isi'] as Map,
        'm': {for (final e in docs.entries) if (e.key.startsWith('p_')) e.key.substring(2): _list(e.value)},
      }));
      await _seed.write(t['kunci'] as String);
    }
  }

  /// Kosongkan HP ini, kecuali pengaturan milik HP-nya: bahasa, notifikasi, animasi, dan katalog.
  Future<void> wipe() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().toList()) {
      if (k != 'bahasa' && !k.startsWith('katalog') && !k.startsWith('notif_') && k != 'animasi_hemat') await p.remove(k);
    }
    await _seed.write(null);
    await _linkKey.write(null);
    await _aiKey.write(null);
    FotoLatar.remove().ignore(); // tidak menahan proses keluar; perintahnya sampai sebelum foto dibaca lagi
    last = null;
  }

  /// Hapus semua isi akun di awan.
  Future<void> erase() async {
    final ids = (await download()).keys;
    await _commit([for (final k in ids) {'delete': '$_user/data/$k'}, {'delete': _user}]);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
