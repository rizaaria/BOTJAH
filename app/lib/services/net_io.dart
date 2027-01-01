import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// DNS sebagian operator seluler tidak menjawab untuk alamat AI BOTJAH. Bila jalur biasa gagal atau
/// terlalu lama, alamatnya ditanyakan lewat DNS terenkripsi (Cloudflare atau Google), seperti "DNS pribadi"
/// di pengaturan HP. Sertifikat tetap diperiksa atas nama aslinya, jadi keamanannya sama.
http.Client netClient({Lookup lookup = dohLookup, Duration patience = const Duration(milliseconds: 2500)}) {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final route = _Route(lookup, patience);
  c.connectionFactory = (uri, _, __) async => ConnectionTask.fromSocket(route.open(uri), () {});
  return IOClient(c);
}

typedef Lookup = Future<List<String>> Function(String host);

class _Route {
  _Route(this._lookup, this._patience);
  final Lookup _lookup;
  final Duration _patience;
  final Map<String, List<String>> _known = {}; // yang terbukti butuh jalur cadangan

  Future<Socket> open(Uri u) async {
    final host = u.host, port = u.port, tls = u.isScheme('https');
    final known = _known[host];
    if (known != null) {
      try {
        return await connectByAddress(known, host, port, tls);
      } catch (_) {
        _known.remove(host);
      }
    }
    final plain = tls ? SecureSocket.connect(host, port) : Socket.connect(host, port);
    final public = host.contains('.') && !host.endsWith('.local') && InternetAddress.tryParse(host) == null;
    if (!public) return plain;

    // Jalur biasa didahulukan; cadangan menyusul bila gagal atau lama. Yang pertama tersambung dipakai.
    final done = Completer<Socket>();
    Object? error;
    var failed = 0;
    void win(Socket s, {List<String>? via}) {
      if (done.isCompleted) return s.destroy();
      if (via != null) _known[host] = via;
      done.complete(s);
    }

    void lose(Object e) {
      error ??= e;
      if (++failed == 2 && !done.isCompleted) done.completeError(error!);
    }

    var started = false;
    Future<void> backup() async {
      if (started || done.isCompleted) return;
      started = true;
      try {
        final ips = await _lookup(host);
        win(await connectByAddress(ips, host, port, tls), via: ips);
      } catch (e) {
        lose(e);
      }
    }

    final timer = Timer(_patience, backup);
    unawaited(plain.then(win, onError: (Object e) {
      lose(e);
      backup();
    }));
    try {
      return await done.future.timeout(const Duration(seconds: 15));
    } finally {
      timer.cancel();
    }
  }

}

/// Sambung ke [ips], tetapi sertifikat diperiksa atas nama [host].
@visibleForTesting
Future<Socket> connectByAddress(List<String> ips, String host, int port, bool tls) async {
  Object error = const SocketException('Alamat tidak ditemukan');
  for (final ip in ips.take(3)) {
    try {
      final s = await Socket.connect(ip, port, timeout: const Duration(seconds: 4));
      return tls ? await SecureSocket.secure(s, host: host).timeout(const Duration(seconds: 5)) : s;
    } catch (e) {
      error = e;
    }
  }
  throw error;
}

/// Tanya dua penyedia sekaligus, pakai yang lebih dulu menjawab.
Future<List<String>> dohLookup(String host) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  Future<List<String>> ask(String url) async {
    final q = await c.getUrl(Uri.parse('$url?name=${Uri.encodeQueryComponent(host)}&type=A'));
    q.headers.set('accept', 'application/dns-json');
    final r = await q.close();
    final j = jsonDecode(await utf8.decodeStream(r)) as Map;
    final ips = [for (final a in j['Answer'] as List? ?? const []) if ((a as Map)['type'] == 1) '${a['data']}'];
    if (ips.isEmpty) throw const SocketException('Alamat tidak ditemukan');
    return ips;
  }

  final done = Completer<List<String>>();
  var failed = 0;
  const servers = ['https://1.1.1.1/dns-query', 'https://8.8.8.8/resolve'];
  for (final s in servers) {
    unawaited(ask(s).then((v) {
      if (!done.isCompleted) done.complete(v);
    }, onError: (Object e) {
      debugPrint('[DNS] $s: $e');
      if (++failed == servers.length && !done.isCompleted) done.completeError(e);
    }));
  }
  try {
    return await done.future.timeout(const Duration(seconds: 6));
  } finally {
    c.close(force: true);
  }
}
