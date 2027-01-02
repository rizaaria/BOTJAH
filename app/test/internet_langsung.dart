// Jalur internet lewat perantara sungguhan, kunci acak: flutter test test/internet_langsung.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:botjah_app/services/net_link.dart';
import 'package:botjah_app/services/relay.dart';
import 'package:botjah_app/services/social.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('HP dan alat bertemu lewat perantara', () async {
    final r = Random.secure(), key = List.generate(32, (_) => r.nextInt(256)), aes = AesGcm.with256bits(), sk = SecretKey(key);
    final url = Uri.parse(Social.brokerUrl), masuk = await NetLink.topicOf(key, 'a'), keluar = await NetLink.topicOf(key, 'h');
    final alat = MqttRelay(url: url, clientId: 'bja${r.nextInt(1 << 30)}'), dapat = <List<int>>[];
    var n = 0;
    alat.onMessage = (_, d) async {
      final p = await aes.decrypt(SecretBox.fromConcatenation(d.sublist(1), nonceLength: 12, macLength: 16), secretKey: sk, aad: const [0x61]);
      if (p[20] != NetLink.ping) return dapat.add(p.sublist(20));
      final b = BytesBuilder()..add([1, 2, 3, 4, 5, 6, 7, 8, 0, 0, 0, ++n, 1, ...p.sublist(21), 66, 1, 1]);
      alat.publish(keluar, [1, ...(await aes.encrypt(b.takeBytes(), secretKey: sk, aad: const [0x68])).concatenation()]);
    };
    alat.subscribe(masuk);
    alat.connect();
    await Future<void>.delayed(const Duration(seconds: 4));
    final l = NetLink(makeRelay: (id) => MqttRelay(url: url, clientId: id)), w = Stopwatch()..start();
    await l.use(key);
    while (!l.live && w.elapsed.inSeconds < 15) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(l.live, isTrue);
    stdout.writeln('Terhubung dalam ${w.elapsedMilliseconds} ms');
    l.send(4, [1, 2, 3]);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect('$dapat', contains('[4, 1, 2, 3]'));
    l.dispose();
    alat.close();
  });
}
