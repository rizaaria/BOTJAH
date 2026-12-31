// Uji broker sungguhan dengan data acak. Bukan bagian dari `flutter test`.
import 'dart:math';
import 'dart:typed_data';
import 'package:botjah_app/services/relay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final u in ['wss://broker.emqx.io:8084/mqtt', 'wss://broker.hivemq.com:8884/mqtt']) {
    test(u, () async {
      final r = Random.secure(), tag = List.generate(12, (_) => r.nextInt(16).toRadixString(16)).join();
      MqttRelay mk(String n) => MqttRelay(url: Uri.parse(u), clientId: 'uji$tag$n');
      Future<bool> until(bool Function() f, [int s = 12]) async {
        for (var i = 0; i < s * 20 && !f(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        return f();
      }

      final got = <int>[];
      final a = mk('a')..connect();
      var b = mk('b')..onMessage = (_, d) => got.add(d.length);
      b.subscribe('uji/$tag');
      b.connect();
      final sw = Stopwatch()..start();
      print('$u konek ${await until(() => a.online && b.online)} ${sw.elapsedMilliseconds} ms');
      await Future<void>.delayed(const Duration(seconds: 1));
      sw.reset();
      a.publish('uji/$tag', Uint8List(100));
      print('  terima ${await until(() => got.length == 1)} ${sw.elapsedMilliseconds} ms');
      sw.reset();
      a.publish('uji/$tag', Uint8List(45000));
      print('  45 KB ${await until(() => got.length == 2)} ${sw.elapsedMilliseconds} ms');
      b.close();
      await Future<void>.delayed(const Duration(seconds: 2));
      a.publish('uji/$tag', Uint8List(77));
      await Future<void>.delayed(const Duration(seconds: 3));
      b = mk('b')..onMessage = (_, d) => got.add(d.length);
      b.subscribe('uji/$tag');
      b.connect();
      print('  susulan saat offline ${await until(() => got.contains(77))} $got');
      a.close();
      b.close();
    }, timeout: const Timeout(Duration(seconds: 90)));
  }
}
