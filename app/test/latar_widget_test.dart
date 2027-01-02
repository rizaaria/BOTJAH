import 'dart:io';
import 'dart:ui' as ui;
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/foto_latar.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/progress.dart' hide Badge;
import 'package:botjah_app/theme.dart';
import 'package:botjah_app/widgets/botjah_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'widget_test.dart' show open, settle, close, reveal, read;

/// Gambar satu warna sebagai PNG.
Future<Uint8List> gambar(Color c) async {
  final r = ui.PictureRecorder();
  Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 40, 60), Paint()..color = c);
  return (await (await r.endRecording().toImage(40, 60)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Mesh.load('klasik', 'kucing');
  });
  tearDown(() => Backdrop.photo = null);

  test('foto: warna tulisan mengikuti terang gelapnya, berkas rusak ditolak', () async {
    final gelap = (await FotoLatar.read(await gambar(const Color(0xFF102030))))!, terang = (await FotoLatar.read(await gambar(const Color(0xFFF0E0D0))))!;
    expect((gelap.dark, terang.dark, gelap.id), (true, false, 'foto'));
    expect(terang.top.toARGB32(), 0xFFF0E0D0);
    expect(await FotoLatar.read(Uint8List.fromList([1, 2, 3])), isNull);
    expect(Backdrop.of('foto').id, 'langit'); // di HP lain fotonya tidak ada
  });

  testWidgets('pilih foto, batal, gagal, ganti, hapus', (t) async {
    final foto = (await t.runAsync(() => gambar(const Color(0xFF102030))))!, panggil = <String>[];
    Object? jawab = 'batal';
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      panggil.add(c.method);
      return c.method == 'fotoPilih' ? jawab : null;
    });
    await open(t, prefs: {'device_mac': 'DEMO'});
    final d = read<BotjahDevice>(t);
    Future<void> ketuk(Finder f) async {
      await reveal(t, f);
      await t.tap(f);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await settle(t);
    }

    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    final petak = find.byKey(const ValueKey('latar-foto'));
    await ketuk(petak);
    expect((d.scene, Backdrop.photo), ('langit', null));
    jawab = null;
    await ketuk(petak);
    expect(d.scene, 'langit');
    expect(find.text('Foto ini tidak bisa dibuka. Coba foto lain.'), findsOneWidget);
    jawab = foto;
    await ketuk(petak);
    expect((d.scene, Backdrop.of(d.scene).dark), ('foto', true));
    await ketuk(find.byKey(const ValueKey('latar-0')));
    expect(d.scene, 'langit');
    final n = panggil.where((x) => x == 'fotoPilih').length;
    await ketuk(petak); // sudah ada: dipakai lagi tanpa membuka galeri
    expect((d.scene, panggil.where((x) => x == 'fotoPilih').length), ('foto', n));
    await ketuk(find.text('Hapus foto'));
    expect((d.scene, Backdrop.photo, panggil.contains('fotoHapus')), ('langit', null, true));
    await close(t);
    m.setMockMethodCallHandler(Notif.channel, null);
  });

  testWidgets('widget layar depan: nama, level, dan waktu makan terkirim; dipasang dari Pengaturan', (t) async {
    final isi = <Map>[];
    var bisa = true;
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      if (c.method == 'beranda') isi.add(c.arguments as Map);
      return c.method == 'pasangBeranda' ? bisa : null;
    });
    await open(t, prefs: {'device_mac': 'DEMO', 'botjah_name': 'Miko'}, notif: Notif(supported: true));
    expect((isi.last['nama'], isi.last['level'], isi.last['makan']), ('Miko', 'Level 1', -1));
    final p = read<Progress>(t), n = isi.length;
    p.record(Act.eat);
    await settle(t);
    expect(isi.last['makan'], p.lastAt(Act.eat));
    await read<BotjahDevice>(t).setName('Popo');
    await settle(t);
    expect((isi.last['nama'], isi.length > n), ('Popo', true));
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    await reveal(t, find.text('Widget layar depan'));
    await t.tap(find.text('Widget layar depan'));
    await settle(t);
    expect(find.textContaining('Tekan lama layar depan'), findsNothing);
    bisa = false;
    await t.tap(find.text('Widget layar depan'));
    await settle(t);
    expect(find.textContaining('Tekan lama layar depan'), findsOneWidget);
    await close(t);
    m.setMockMethodCallHandler(Notif.channel, null);
  });

  test('hitungan lapar di Beranda.kt sama dengan Progress', () {
    final k = File('android/app/src/main/kotlin/com/botjah/botjah_app/Beranda.kt').readAsStringSync(), d = File('lib/services/progress.dart').readAsStringSync();
    expect(k, allOf(contains('MAKAN = 6 * 60'), contains('MINUM = 3 * 60'), contains('RENDAH = .25'), contains('* 960'), contains('- 360)')));
    expect(d, allOf(contains('Act.eat: 6 * 60, Act.water: 3 * 60'), contains('low = .25')));
  });
}
