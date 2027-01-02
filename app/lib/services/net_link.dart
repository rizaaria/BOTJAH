import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'relay.dart';

/// Jalur internet ke BOTJAH, pasangannya WifiLink dan Seal di firmware.
/// Kuncinya dibuat alat dan dibaca lewat Bluetooth, jadi perantara hanya melihat byte acak.
class NetLink {
  NetLink({required this.makeRelay, int? phone, this.clock = DateTime.now}) : phone = phone ?? Random.secure().nextInt(0x7fffffff) + 1;
  final Relay Function(String clientId) makeRelay;
  final DateTime Function() clock;

  /// Nomor tetap HP ini.
  final int phone;
  static const ping = 0x01, keep = 0x0F, status = 0x05, voice = 0x06, event = 0x08, radio = 0x10, version = 0xF0;

  final _aes = AesGcm.with256bits();
  final _rng = Random.secure();
  Uint8List? _raw;
  SecretKey? _key;
  Relay? _relay;
  String _in = '', _out = '';
  Uint8List? _session, _nonce;
  DateTime? _asked;
  int _last = 0, _sent = 0;
  DateTime? _heard;
  Timer? _beat;
  bool _background = false, _was = false;

  void Function(int kind, Uint8List data)? onData;
  VoidCallback? onChange;

  /// BOTJAH menjawab lewat internet baru-baru ini.
  bool get live => _session != null && _heard != null && (_relay?.online ?? false) && clock().difference(_heard!) < Duration(seconds: _background ? 720 : 100);

  static Future<String> topicOf(List<int> key, String dir) async {
    final h = (await Sha256().hash([...'botjah-alat-1'.codeUnits, ...key])).bytes.take(16);
    return 'botjah1/d/${h.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}/$dir';
  }

  /// null: alat ini tidak memakai Wi-Fi.
  Future<void> use(List<int>? key) async {
    if (listEquals(key, _raw)) return;
    _raw = key == null ? null : Uint8List.fromList(key);
    _stop();
    if (key == null) return;
    final raw = _raw, input = await topicOf(key, 'h'), output = await topicOf(key, 'a');
    if (raw != _raw) return; // sudah diganti lagi
    _key = SecretKey(key);
    _in = input;
    _out = output;
    final r = _relay = makeRelay('bjh${output.substring(10, 26)}${phone.toRadixString(16)}');
    r.onMessage = (t, d) => _queue = _queue.then((_) => r == _relay && t == _in ? _open(d) : null).catchError((Object _) {});
    r.onState = (on) {
      if (on) _ping();
      _changed();
    };
    r.background = _background;
    r.subscribe(_in);
    r.connect();
    _beat = Timer.periodic(const Duration(seconds: 40), (_) {
      if (!_background) _ping();
      _changed();
    });
  }

  void _stop() {
    _beat?.cancel();
    _relay?.close();
    _relay = null;
    _key = null;
    lost();
  }

  /// Alat kehilangan Wi-Fi: dikabarkan lewat Bluetooth.
  void lost() {
    _session = _heard = null;
    _changed();
  }

  void _changed() {
    if (live == _was) return;
    _was = live;
    onChange?.call();
  }

  void setBackground(bool v) {
    if (v == _background) return;
    _background = v;
    _relay?.background = v;
    if (!v) _relay?.check();
    if (_session != null) send(keep, [v ? 72 : 12]);
    if (!v) _ping();
  }

  /// Denyut dari Android.
  void beat() {
    _relay?.check();
    _ping();
  }

  void retry() {
    if (!live) _ping();
  }

  Future<void> _queue = Future.value();
  Future<void> _sending = Future.value();

  void _ping() {
    if (!(_relay?.online ?? false)) return;
    _asked = clock();
    _nonce = Uint8List.fromList(List.generate(8, (_) => _rng.nextInt(256)));
    _post(ping, _nonce!, Uint8List(8));
  }

  /// false: tidak bisa lewat internet sekarang.
  bool send(int kind, List<int> data) {
    final s = _session;
    if (s == null || !live) return false;
    _post(kind, data, s);
    return true;
  }

  void _post(int kind, List<int> data, Uint8List session) {
    _sent = max(_sent + 1, clock().microsecondsSinceEpoch);
    final b = BytesBuilder()..add(session), h = ByteData(12)..setUint32(0, phone);
    // Dua bagian 32-bit, supaya sama di browser
    h
      ..setUint32(4, _sent ~/ 0x100000000)
      ..setUint32(8, _sent % 0x100000000);
    b
      ..add(h.buffer.asUint8List())
      ..addByte(kind)
      ..add(data);
    final key = _key, relay = _relay, plain = b.takeBytes();
    if (key == null) return;
    _sending = _sending.then((_) async {
      final box = await _aes.encrypt(plain, secretKey: key, aad: const [0x61]);
      relay?.publish(_out, [1, ...box.concatenation()]);
    }).catchError((Object _) {});
  }

  Future<void> _open(Uint8List d) async {
    final key = _key;
    if (key == null || d.length < 42 || d[0] != 1) return;
    final p = Uint8List.fromList(await _aes.decrypt(SecretBox.fromConcatenation(d.sublist(1), nonceLength: 12, macLength: 16), secretKey: key, aad: const [0x68]));
    final session = Uint8List.sublistView(p, 0, 8), n = ByteData.sublistView(p).getUint32(8), kind = p[12], body = Uint8List.sublistView(p, 13);
    if (kind == ping) {
      final mine = _nonce;
      if (mine == null || body.length < 10 || !listEquals(body.sublist(0, 8), mine)) return; // balasan untuk HP lain, atau rekaman lama
      _nonce = null;
      final fresh = !listEquals(session, _session);
      if (fresh) _last = 0;
      _session = Uint8List.fromList(session);
      _last = max(_last, n);
      _heard = clock();
      send(keep, [_background ? 72 : 12]);
      onData?.call(status, body.sublist(8, 10));
      if (body.length >= 13) onData?.call(version, body.sublist(11, 13)); // firmware 4.9 ke atas
      if (fresh && _was) onChange?.call(); // alat baru menyala lagi: kirim ulang pengaturannya
      return _changed();
    }
    if (!listEquals(session, _session)) {
      // Alat menyambung ulang: kenalan lagi. Ping yang lama mungkin terkirim sebelum alatnya siap
      if (_nonce == null || clock().difference(_asked!).inSeconds >= 2) _ping();
      return;
    }
    if (n <= _last) return;
    _last = n;
    _heard = clock();
    _changed();
    onData?.call(kind, body);
  }

  void dispose() {
    onChange = null;
    _stop();
  }
}
