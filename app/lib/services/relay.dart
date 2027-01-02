import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Perantara pesan antar-HP. Hanya memindahkan byte yang sudah dienkripsi.
abstract class Relay {
  void Function(String topic, Uint8List data)? onMessage;
  void Function(bool online)? onState;
  bool get online;
  void connect();
  void subscribe(String topic);
  void unsubscribe(String topic);

  /// false bila sedang terputus.
  bool publish(String topic, List<int> data);
  void close();

  /// Cek sambungan sekarang juga; menyambung lagi bila mati.
  void check() {}

  /// Di latar belakang lebih jarang memeriksa, supaya hemat baterai.
  set background(bool v) {}
}

/// Klien MQTT 3.1.1 kecil lewat WebSocket (QoS 1), jalan di Android dan browser.
/// Sesi disimpan broker, jadi kiriman saat aplikasi tertutup biasanya masih menyusul.
class MqttRelay extends Relay {
  MqttRelay({required this.url, required this.clientId});
  final Uri url;
  final String clientId;

  static const _keepAlive = 600; // detik; HP yang tidur tidak langsung diputus broker
  final _topics = <String>{};
  WebSocketChannel? _ws;
  StreamSubscription<dynamic>? _sub;
  Timer? _ping, _retry;
  var _buf = BytesBuilder(copy: false);
  int _packetId = 0, _tries = 0;
  bool _closed = false, _online = false;
  DateTime _heard = DateTime.now();

  @override
  bool get online => _online;

  @override
  void connect() {
    if (_ws != null) return;
    _closed = false;
    _retry?.cancel();
    final WebSocketChannel ws;
    try {
      ws = _ws = WebSocketChannel.connect(url, protocols: const ['mqtt']);
    } catch (_) {
      return _lost(null);
    }
    _buf = BytesBuilder(copy: false);
    _sub = ws.stream.listen((d) {
      if (d is List<int>) _feed(d);
    }, onError: (_) => _lost(ws), onDone: () => _lost(ws));
    ws.ready.then((_) {
      if (_ws != ws) return;
      _send(0x10, [..._str('MQTT'), 4, 0, _keepAlive >> 8, _keepAlive & 255, ..._str(clientId)]);
    }, onError: (_) => _lost(ws));
    // Tidak dijawab dalam 12 detik: coba lagi
    Timer(const Duration(seconds: 12), () {
      if (_ws == ws && !_online) _lost(ws);
    });
  }

  void _lost(WebSocketChannel? ws) {
    if (ws != null && ws != _ws) return;
    _ping?.cancel();
    _sub?.cancel();
    _ws?.sink.close().ignore();
    _ws = null;
    if (_online) {
      _online = false;
      onState?.call(false);
    }
    if (_closed) return;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: [2, 5, 10, 30, 60][_tries.clamp(0, 4)]), connect);
    _tries++;
  }

  static List<int> _str(String s) {
    final b = utf8.encode(s);
    return [b.length >> 8, b.length & 255, ...b];
  }

  int _id() => _packetId = _packetId % 65535 + 1;

  void _send(int type, List<int> body) {
    final head = [type];
    var n = body.length;
    do {
      final b = n % 128;
      n ~/= 128;
      head.add(n > 0 ? b | 128 : b);
    } while (n > 0);
    _ws?.sink.add(Uint8List.fromList([...head, ...body]));
  }

  void _feed(List<int> d) {
    _heard = DateTime.now();
    _buf.add(d);
    var b = _buf.takeBytes();
    while (true) {
      var len = 0, mul = 1, i = 1, whole = false;
      while (i < b.length && i <= 4) {
        len += (b[i] & 127) * mul;
        mul *= 128;
        if (b[i++] < 128) {
          whole = true;
          break;
        }
      }
      if (!whole) {
        if (i > 4) return _lost(_ws); // paket rusak
        break;
      }
      if (len > 600000) return _lost(_ws);
      if (b.length < i + len) break;
      _packet(b[0], Uint8List.sublistView(b, i, i + len));
      b = Uint8List.sublistView(b, i + len);
    }
    if (b.isNotEmpty) _buf.add(Uint8List.fromList(b));
  }

  void _packet(int head, Uint8List p) {
    switch (head >> 4) {
      case 2 when p.length >= 2: // CONNACK
        if (p[1] != 0) return _lost(_ws);
        _online = true;
        _tries = 0;
        _topics.forEach(_subscribe);
        _schedule();
        onState?.call(true);
      case 3 when p.length >= 2: // PUBLISH
        final n = p[0] << 8 | p[1], qos = head >> 1 & 3;
        var at = 2 + n;
        if (at + (qos > 0 ? 2 : 0) > p.length) return;
        final topic = utf8.decode(p.sublist(2, at), allowMalformed: true);
        if (qos > 0) {
          _send(0x40, [p[at], p[at + 1]]);
          at += 2;
        }
        onMessage?.call(topic, p.sublist(at));
    }
  }

  bool _background = false;
  @override
  set background(bool v) {
    if (_background == v) return;
    _background = v;
    if (_online) _schedule();
  }

  void _schedule() {
    _ping?.cancel();
    _ping = Timer.periodic(Duration(seconds: _background ? 240 : 25), (_) => _probe());
  }

  /// Broker harus menjawab dalam 12 detik.
  void _probe() {
    final ws = _ws, t = DateTime.now();
    _send(0xC0, const []);
    Timer(const Duration(seconds: 12), () {
      if (_ws == ws && _online && _heard.isBefore(t)) _lost(ws);
    });
  }

  @override
  void check() {
    if (_closed) return;
    if (_online) {
      // Sesudah HP tidur lama sambungannya biasanya sudah mati tanpa kabar: langsung ganti yang baru
      if (DateTime.now().difference(_heard).inMinutes < 5) return _probe();
      _lost(_ws);
    }
    _tries = 0;
    connect();
  }

  void _subscribe(String t) {
    final id = _id();
    _send(0x82, [id >> 8, id & 255, ..._str(t), 1]);
  }

  @override
  void subscribe(String topic) {
    if (_topics.add(topic) && _online) _subscribe(topic);
  }

  @override
  void unsubscribe(String topic) {
    if (!_topics.remove(topic) || !_online) return;
    final id = _id();
    _send(0xA2, [id >> 8, id & 255, ..._str(topic)]);
  }

  @override
  bool publish(String topic, List<int> data) {
    if (!_online) return false;
    final id = _id();
    _send(0x32, [..._str(topic), id >> 8, id & 255, ...data]);
    return true;
  }

  @override
  void close() {
    _closed = true;
    _retry?.cancel();
    if (_online) _send(0xE0, const []);
    _lost(_ws);
  }
}
