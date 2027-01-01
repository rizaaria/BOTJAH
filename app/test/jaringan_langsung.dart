// Uji sungguhan lewat internet: flutter test test/jaringan_langsung.dart
import 'dart:convert';
import 'dart:io';
import 'package:botjah_app/services/net_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('alamat AI lewat DNS terenkripsi, sertifikat tetap diperiksa', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final ips = await dohLookup('botjah-ai.botjah.workers.dev');
      // ignore: avoid_print
      print(ips);
      expect(ips, isNotEmpty);
      // Hanya lewat alamat dari DNS terenkripsi, tanpa DNS biasa.
      const host = 'botjah-ai.botjah.workers.dev';
      final s = await connectByAddress(ips, host, 443, true);
      s.write('GET / HTTP/1.1\r\nHost: $host\r\nConnection: close\r\n\r\n');
      expect(await utf8.decodeStream(s), contains('"siap":true'));
      // Nama lain di alamat yang sama ditolak: sertifikatnya tidak cocok.
      await expectLater(connectByAddress(['8.8.8.8'], 'example.com', 443, true), throwsA(isA<HandshakeException>()));
      final r = await netClient().get(Uri.parse('https://$host/'));
      expect(r.body, contains('"siap":true'));
    }, _Real());
  });
}

class _Real extends HttpOverrides {}
