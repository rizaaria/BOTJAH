import 'dart:io';
import 'package:botjah_app/screens/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kebijakan di aplikasi sama dengan PRIVASI.md, dan kedua bahasanya lengkap', () {
    String baca(String p) => File(p).readAsStringSync().replaceAll('\r', '');
    final s = baca(PrivacyScreen.asset);
    expect(s, baca('../PRIVASI.md'), reason: 'salin PRIVASI.md ke ${PrivacyScreen.asset}');
    final id = PrivacyScreen.parse(s, false), en = PrivacyScreen.parse(s, true);
    expect([for (final x in id) x.$1], [for (final x in en) x.$1]);
    expect(id.length, greaterThan(15));
    for (final (_, t) in [...id, ...en]) {
      expect(RegExp(r'\]\(|^\||English below').hasMatch(t), isFalse, reason: t);
    }
  });
}
