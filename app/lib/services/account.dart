import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../lang.dart';
import 'net.dart';
import 'social.dart' show SeedStore;

/// Alamat proyek Firebase, dari android/app/google-services.json. Bukan rahasia: yang menjaga data adalah aturan Firestore.
class FirebaseSetup {
  final String apiKey, project, webClient;
  final String authUrl, tokenUrl, dbUrl;
  const FirebaseSetup(
      {required this.apiKey,
      required this.project,
      required this.webClient,
      this.authUrl = 'https://identitytoolkit.googleapis.com/v1',
      this.tokenUrl = 'https://securetoken.googleapis.com/v1',
      this.dbUrl = 'https://firestore.googleapis.com/v1'});
  static FirebaseSetup? parse(Map<Object?, Object?>? m) {
    final a = '${m?['kunci'] ?? ''}', p = '${m?['proyek'] ?? ''}', w = '${m?['web'] ?? ''}';
    return a.isEmpty || p.isEmpty || w.isEmpty ? null : FirebaseSetup(apiKey: a, project: p, webClient: w);
  }

  String get root => 'projects/$project/databases/(default)/documents';
}

class AccountException implements Exception {
  final String message;

  /// Bukan soal jaringan: sesi ini tidak berlaku lagi.
  final bool expired;
  const AccountException(this.message, {this.expired = false});
  @override
  String toString() => message;
}

class SessionStore implements SeedStore {
  static const _name = 'akun_sesi';
  final _s = const FlutterSecureStorage();
  @override
  Future<String?> read() => _s.read(key: _name);
  @override
  Future<void> write(String? v) => v == null ? _s.delete(key: _name) : _s.write(key: _name, value: v);
}

/// Token Google dari pemilih akun HP. null: dibatalkan.
Future<String?> googleToken(String webClient) async {
  final g = GoogleSignIn.instance;
  _ready ??= g.initialize(serverClientId: webClient);
  try {
    await _ready;
    await g.signOut(); // supaya akunnya selalu bisa dipilih
    return (await g.authenticate()).authentication.idToken;
  } on GoogleSignInException catch (e) {
    debugPrint('[Akun] ${e.code} ${e.description}');
    // Android melaporkan sidik jari aplikasi yang tidak terdaftar di Firebase sebagai "dibatalkan" dengan kode [16]
    if (e.code == GoogleSignInExceptionCode.canceled && !'${e.description}'.contains('[16]')) return null;
    throw AccountException(tr('Google belum bisa dibuka. Pastikan Layanan Google Play aktif dan ada akun Google di HP ini.', 'Could not open Google. Make sure Google Play services is enabled and this phone has a Google account.'));
  }
}

Future<void>? _ready;

/// Login Google lewat REST Firebase. Tanpa pustaka Firebase besar, supaya aplikasi tetap ringan.
class Account extends ChangeNotifier {
  Account({this.setup, http.Client? client, SeedStore? store, Future<String?> Function(String webClient)? google})
      : _http = client ?? netClient(),
        _store = store ?? SessionStore(),
        _google = google ?? googleToken;

  /// null: aplikasi berjalan tanpa login (browser, atau dibangun tanpa google-services.json).
  final FirebaseSetup? setup;
  final http.Client _http;
  final SeedStore _store;
  final Future<String?> Function(String) _google;

  bool get supported => setup != null;
  String uid = '', email = '', name = '';
  String _refresh = '', _token = '';
  DateTime _until = DateTime(2000);

  /// Login dan data akunnya sudah siap di HP ini.
  bool ready = false;
  bool _disposed = false;
  bool get blocked => supported && !ready;

  /// Ditampilkan di halaman masuk, misalnya sesudah akunnya dibuka di HP lain.
  String notice = '';

  Future<void> load() async {
    if (!supported) return;
    try {
      final j = jsonDecode(await _store.read() ?? '{}') as Map;
      uid = j['u'] as String? ?? '';
      email = j['e'] as String? ?? '';
      name = j['n'] as String? ?? '';
      _refresh = j['r'] as String? ?? '';
      ready = uid.isNotEmpty && _refresh.isNotEmpty && j['ok'] == true;
    } catch (_) {
      ready = false;
    }
    _notify();
  }

  Future<void> _save() => _store.write(jsonEncode({'u': uid, 'e': email, 'n': name, 'r': _refresh, 'ok': ready}));

  static AccountException get _offline => AccountException(tr('Tidak bisa terhubung. Periksa internet, lalu coba lagi.', 'Could not connect. Check your internet, then try again.'));

  Future<http.Response> send(String method, String url, {Object? json, Map<String, String>? form, bool auth = false}) async {
    try {
      final r = http.Request(method, Uri.parse(url));
      if (auth) r.headers['Authorization'] = 'Bearer ${await idToken()}';
      if (form != null) r.bodyFields = form;
      if (json != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(json);
      }
      return await http.Response.fromStream(await _http.send(r)).timeout(const Duration(seconds: 30));
    } on AccountException {
      rethrow;
    } catch (e) {
      debugPrint('[Akun] $e');
      throw _offline;
    }
  }

  static Map<String, dynamic> body(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  static String errorOf(http.Response r) {
    final e = body(r)['error'];
    return e is Map ? '${e['message']}' : '$e';
  }

  Future<Map<String, dynamic>?> _enter() async {
    final g = await _google(setup!.webClient);
    if (g == null) return null;
    final r = await send('POST', '${setup!.authUrl}/accounts:signInWithIdp?key=${setup!.apiKey}',
        json: {'postBody': 'id_token=${Uri.encodeQueryComponent(g)}&providerId=google.com', 'requestUri': 'http://localhost', 'returnSecureToken': true});
    final j = body(r);
    if (r.statusCode != 200 || j['localId'] is! String || j['refreshToken'] is! String) {
      final e = errorOf(r);
      debugPrint('[Akun] masuk ditolak: $e');
      throw AccountException(e.startsWith('USER_DISABLED') ? tr('Akun ini dinonaktifkan.', 'This account is disabled.') : tr('Google menolak login ini. Coba lagi sebentar.', 'Google rejected this sign-in. Try again in a moment.'));
    }
    return j;
  }

  void _take(Map<String, dynamic> j) {
    uid = j['localId'] as String;
    email = '${j['email'] ?? ''}';
    name = '${j['displayName'] ?? ''}';
    _refresh = j['refreshToken'] as String;
    _token = '${j['idToken'] ?? ''}';
    _until = DateTime.now().add(Duration(seconds: int.tryParse('${j['expiresIn']}') ?? 0));
  }

  /// false: dibatalkan. Sesudah ini [finish] dipanggil bila datanya sudah beres.
  Future<bool> signIn() async {
    final j = await _enter();
    if (j == null) return false;
    _take(j);
    return true;
  }

  Future<void> finish() async {
    ready = true;
    notice = '';
    await _save();
    _notify();
  }

  Future<String> idToken() async {
    if (_token.isNotEmpty && DateTime.now().isBefore(_until.subtract(const Duration(minutes: 5)))) return _token;
    if (_refresh.isEmpty) throw AccountException(tr('Masuk dulu.', 'Sign in first.'), expired: true);
    final r = await send('POST', '${setup!.tokenUrl}/token?key=${setup!.apiKey}', form: {'grant_type': 'refresh_token', 'refresh_token': _refresh});
    final j = body(r);
    if (r.statusCode == 200 && j['id_token'] is String) {
      _token = j['id_token'] as String;
      _until = DateTime.now().add(Duration(seconds: int.tryParse('${j['expires_in']}') ?? 3600));
      final next = j['refresh_token'];
      if (next is String && next != _refresh) {
        _refresh = next;
        await _save();
      }
      return _token;
    }
    final e = errorOf(r);
    if (RegExp('TOKEN_EXPIRED|USER_DISABLED|USER_NOT_FOUND|INVALID_REFRESH_TOKEN').hasMatch(e)) {
      await forget(tr('Sesimu sudah berakhir. Masuk lagi untuk melanjutkan.', 'Your session ended. Sign in again to continue.'));
      throw AccountException(notice, expired: true);
    }
    throw _offline;
  }

  /// Lupakan sesi di HP ini. Data HP diurus [Sync].
  Future<void> forget([String why = '']) async {
    uid = email = name = _refresh = _token = '';
    ready = false;
    notice = why;
    await _store.write(null);
    _notify();
  }

  /// Google meminta login yang masih baru sebelum akun boleh dihapus. false: dibatalkan.
  Future<bool> confirmOwner() async {
    final j = await _enter();
    if (j == null) return false;
    if (j['localId'] != uid) throw AccountException(tr('Pilih akun yang sama: $email', 'Choose the same account: $email'));
    _take(j);
    await _save();
    return true;
  }

  Future<void> deleteLogin() async {
    final r = await send('POST', '${setup!.authUrl}/accounts:delete?key=${setup!.apiKey}', json: {'idToken': await idToken()});
    if (r.statusCode != 200 && !errorOf(r).startsWith('USER_NOT_FOUND')) throw AccountException(tr('Akun belum bisa dihapus. Coba lagi.', 'Could not delete the account. Try again.'));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _http.close();
    super.dispose();
  }
}
