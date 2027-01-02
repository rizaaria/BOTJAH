import 'package:botjah_app/services/lcd_text.dart';
import 'package:botjah_app/services/virtual_botjah.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pesan panjang dipotong di antara kata dan utuh', () {
    final t = List.generate(60, (i) => 'kata$i').join(' '), p = lcdParts(t, long: true, more: 'lanjut di HP');
    expect(t.length, greaterThan(300));
    expect(p.length, 3);
    expect(p.every((x) => x.length <= 150), isTrue);
    expect(p.join(' '), t);
    final lama = lcdParts(t, long: false, more: '');
    expect((lama.length, lama.single.length <= 150, lama.single.endsWith('...')), (1, true, true));
    final besar = lcdParts('kata ' * 400, long: true, more: 'lanjut di HP');
    expect((besar.length, besar.join(' ').length <= 600, besar.last.endsWith('... lanjut di HP')), (besar.length.clamp(4, 5), true, true));
    expect(lcdParts('a' * 400, long: true, more: '').map((x) => x.length), [150, 150, 100]);
    expect(lcdParts('', long: true, more: ''), ['']);
  });

  test('huruf di luar font diganti', () {
    expect(lcdText('“Café” – iya… 😸\nsiap'), '"Cafe" - iya... siap');
    expect(lcdText('😸❤️'), '');
  });

  test('BOTJAH virtual: halaman berganti, telinga kanan mempercepat, telinga kiri menutup', () {
    var now = DateTime(2027, 1, 2, 9);
    final v = VirtualBotjah(clock: () => now);
    v.notifyMessage('Ibu', 'kata ' * 30);
    final n = v.popupPages.length;
    expect(n, greaterThan(3));
    now = now.add(const Duration(seconds: 3));
    v.tick();
    expect(v.popupPage, 1);
    v.tapEar(Ear.right);
    expect(v.popupPage, 2);
    v.tick();
    expect(v.popupPage, 2);
    for (var i = 0; i < n; i++) {
      if (v.popup != null) v.tapEar(Ear.right);
    }
    expect((v.popup, v.screen), (null, LcdScreen.face));
    v.notifyMessage('Ibu', 'kata ' * 30);
    v.tapEar(Ear.left);
    expect(v.popup, isNull);
  });
}
