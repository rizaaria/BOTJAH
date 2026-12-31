import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:botjah_app/services/ota_sender.dart';
import 'package:botjah_app/services/updates.dart';
import 'package:botjah_app/theme.dart';
import 'package:botjah_app/widgets/backdrop_box.dart';
import 'package:flutter/material.dart' hide Badge;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget_test.dart' show open, settle, close, reveal;

Uint8List paket(int n) => Uint8List.fromList([...'BJFW'.codeUnits, 1, 9, 0, 0, ...(ByteData(4)..setUint32(0, n, Endian.little)).buffer.asUint8List(), ...List.filled(96, 7), for (var i = 0; i < n; i++) i * 31 & 255]);

/// Aturan yang sama dengan OtaManager.cpp.
class Alat {
  Alat({this.hilang = 0, this.jawabanHilang = 0, this.tolak = 0, this.matiDi = -1});
  final int hilang, jawabanHilang, tolak, matiDi;
  final out = StreamController<List<int>>.broadcast();
  final isi = BytesBuilder(), perintah = <int>[];
  var size = 0, offset = 0, fill = 0, _n = 0, _r = 0, selesai = false;

  void jawab(int k) {
    if (jawabanHilang > 0 && ++_r % jawabanHilang == 0) return;
    out.add([k, ...(ByteData(4)..setUint32(0, offset, Endian.little)).buffer.asUint8List()]);
  }

  Future<void> control(List<int> d) async {
    perintah.add(d[0]);
    if (d[0] != 1) return;
    expect(d.length, 109);
    size = ByteData.sublistView(Uint8List.fromList(d)).getUint32(9, Endian.little);
    jawab(tolak > 0 ? tolak : 1);
  }

  Future<void> data(List<int> d) async {
    expect(d.length, lessThanOrEqualTo(244));
    if (matiDi >= 0 && offset >= matiDi) throw StateError('putus');
    if (selesai || hilang > 0 && ++_n % hilang == 0) return;
    final at = ByteData.sublistView(Uint8List.fromList(d)).getUint32(0, Endian.little), want = offset + fill;
    if (at < want && fill == 0) return scheduleMicrotask(() => jawab(1));
    if (at != want) return;
    isi.add(d.sublist(4));
    fill += d.length - 4;
    if (fill < (size - offset).clamp(0, 4096)) return;
    offset += fill;
    fill = 0;
    selesai = offset == size;
    scheduleMicrotask(() => jawab(selesai ? 2 : 1));
  }

  Future<List<double>> kirim(Uint8List p, {int chunk = 240}) async {
    final v = <double>[];
    await OtaSender(control: control, data: data, replies: out.stream, chunk: chunk, wait: const Duration(milliseconds: 15)).send(p, v.add);
    return v;
  }
}

String katalog({String app = '9.0.0', String fw = '9.0'}) => jsonEncode({
      'aplikasi': {'versi': app, 'catatan': 'Baru'},
      'firmware': {'versi': fw, 'berkas': 'firmware-$fw.bin', 'catatan': 'Lebih stabil'},
      'latar': [
        {'id': 'permen', 'nama': 'Permen', 'level': 1, 'atas': '#FFC2E2', 'bawah': '#FFF0D9', 'lantai': '#F29AC6', 'motif': 'hati'},
        {'id': 'rusak', 'nama': 'Rusak', 'level': 1, 'atas': 'merah', 'bawah': '#FFF0D9', 'lantai': '#F29AC6'},
        {'id': 'langit', 'nama': 'Tiruan', 'level': 1, 'atas': '#000000', 'bawah': '#000000', 'lantai': '#000000'},
        {'id': 'jauh', 'nama': 'Jauh', 'level': 99, 'atas': '#000000', 'bawah': '#000000', 'lantai': '#000000', 'motif': 'belum-ada'},
      ],
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => Backdrop.extra = const []);

  group('kirim firmware', () {
    test('utuh, juga saat paket dan jawaban hilang', () async {
      for (final a in [Alat(), Alat(hilang: 23), Alat(jawabanHilang: 3), Alat(hilang: 41, jawabanHilang: 4)]) {
        final p = paket(50001), v = await a.kirim(p);
        expect(a.isi.toBytes(), p.sublist(108));
        expect(v.last, 1);
        expect(v, [...v]..sort());
      }
      final kecil = Alat(), p = paket(8192); // MTU kecil dan ukuran pas kelipatan blok
      await kecil.kirim(p, chunk: 16);
      expect(kecil.isi.toBytes(), p.sublist(108));
    });

    test('ditolak, putus, macet, berkas salah', () async {
      Future<int> gagal(Alat a, [Uint8List? p]) async {
        try {
          await a.kirim(p ?? paket(20000));
        } on OtaError catch (e) {
          expect(e.message, isNotEmpty);
          return e.code;
        }
        return -1;
      }

      expect(await gagal(Alat(tolak: 0x83)), 0x83);
      expect(await gagal(Alat(matiDi: 8192)), 0);
      final macet = Alat(hilang: 1);
      expect(await gagal(macet), 0);
      expect(macet.perintah, [1, 2]); // alat diberi tahu batal
      final utuh = paket(20000);
      for (final p in [utuh.sublist(0, 9000), Uint8List(300), Uint8List(0), Uint8List.fromList(utf8.encode('<html>404</html>' * 20))]) {
        final a = Alat();
        expect(await gagal(a, p), 0x81);
        expect(a.perintah, isEmpty);
      }
    });
  });

  test('urutan versi', () {
    expect([Updates.newer('1.10.0', '1.9.3'), Updates.newer('4.3', '4.2'), Updates.newer('2', '1.9.9')], everyElement(true));
    expect([Updates.newer('1.1.0', '1.1.0'), Updates.newer('1.1', '1.1.0'), Updates.newer('1.0.0', '1.1.0'), Updates.newer('x', '1.0')], everyElement(false));
  });

  test('katalog di repo benar dan cocok dengan versi aplikasi', () {
    final kat = jsonDecode(File('../pembaruan/katalog.json').readAsStringSync()) as Map;
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
    expect(kat['aplikasi']['versi'], appVersion);
    final f = kat['firmware'] as Map?;
    if (f != null) {
      final b = File('../pembaruan/${f['berkas']}').readAsBytesSync();
      expect(OtaSender.valid(b), isTrue);
      expect('${b[5]}.${b[6]}', f['versi']);
    }
  });

  test('katalog: dibaca, disimpan, rusak dan offline tidak menghapus', () async {
    SharedPreferences.setMockInitialValues({});
    var isi = katalog(), kode = 200, n = 0;
    final c = MockClient((r) async {
      n++;
      expect(r.url.toString(), 'https://rizaaria.github.io/BOTJAH/pembaruan/katalog.json');
      return http.Response(isi, kode);
    });
    final u = Updates(client: c), kabar = <String>[];
    u.onNew = kabar.add;
    expect(await u.check(), isTrue);
    expect((u.app!.version, kabar.join(), n), ('9.0.0', '9.0.0', 1));
    expect([for (final b in Backdrop.all) b.id], ['langit', 'permen', 'lemon', 'daun', 'sakura', 'laut', 'senja', 'malam', 'aurora', 'jauh']);
    expect((Backdrop.of('permen').motif, Backdrop.of('jauh').level, Backdrop.of('jauh').motif, Backdrop.of('hilang').id), (Motif.hati, 10, Motif.polos, 'langit'));
    await u.check();
    expect(n, 1, reason: 'paling sering tiap 12 jam');
    isi = '<html>';
    expect(await u.check(force: true), isFalse);
    kode = 500;
    expect(await u.check(force: true), isFalse);
    expect(Backdrop.of('permen').id, 'permen');
    Backdrop.extra = const [];
    final lagi = Updates(client: c); // dibuka tanpa internet
    lagi.onNew = kabar.add;
    await lagi.load();
    await lagi.check();
    expect((Backdrop.of('permen').id, lagi.app!.version, kabar.length), ('permen', '9.0.0', 1));
    isi = katalog(app: '1.0.0');
    kode = 200;
    await lagi.check(force: true);
    expect(lagi.app, isNull);
    // Firmware
    final d = BotjahDevice();
    expect(lagi.firmwareFor(d), isNull);
    d.info = DeviceInfo.parse([1, 0, 0, 0, 0, 0, 0, 4, 3]);
    expect(lagi.firmwareFor(d)!.file, 'firmware-9.0.bin');
    isi = katalog(app: '1.0.0', fw: '4.3');
    await lagi.check(force: true);
    expect(lagi.firmwareFor(d), isNull);
    isi = jsonEncode({'firmware': {'versi': '9.0', 'berkas': '../../jahat.bin'}});
    await lagi.check(force: true);
    expect(lagi.firmwareFor(d), isNull);
  });

  test('latar lama (nomor urut) tetap terpilih sesudah aplikasi diperbarui', () async {
    for (final (n, id) in [(0, 'langit'), (6, 'malam'), (50, 'langit')]) {
      SharedPreferences.setMockInitialValues({'scene': n});
      final d = BotjahDevice();
      await d.load();
      expect(d.scene, id);
    }
    for (final (i, b) in Backdrop.builtIn.indexed) {
      SharedPreferences.setMockInitialValues({'scene': i});
      final d = BotjahDevice();
      await d.load();
      expect(d.scene, b.id);
    }
  });

  testWidgets('kabar versi baru, unduh, dan latar tambahan', (t) async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      calls.add('${c.method} ${c.arguments}');
      return c.method == 'tautan' ? true : null;
    });
    final link = await open(t, prefs: {'device_mac': 'DEMO', 'latar': 'jauh'}, notif: Notif(supported: true), updates: Updates(client: MockClient((_) async => http.Response(katalog(), 200))));
    await settle(t);
    expect(find.textContaining('Aplikasi versi 9.0.0 tersedia'), findsOneWidget);
    expect(t.widget<BackdropBox>(find.byType(BackdropBox).first).b.id, 'jauh', reason: 'Beranda ikut begitu katalog datang');
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await t.tap(find.byTooltip('Dandani'));
    await settle(t);
    await reveal(t, find.text('Permen'));
    await t.tap(find.text('Permen'));
    await settle(t);
    expect(link.device.scene, 'permen');
    Navigator.of(t.element(find.text('Permen'))).pop();
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    expect(find.text('Aplikasi 9.0.0'), findsOneWidget);
    expect(find.textContaining('Firmware 9.0'), findsNothing); // BOTJAH virtual
    await t.tap(find.text('Unduh'));
    await settle(t);
    expect(calls, contains('tautan ${Updates.apk}'));
    m.setMockMethodCallHandler(Notif.channel, null);
    await close(t);
  });

  testWidgets('firmware baru: perlu tersambung dulu', (t) async {
    await open(t, prefs: {'device_mac': 'AA:BB', 'device_info': ['1', '0', '0', '0', '0', '0', '0', '4', '3']}, updates: Updates(client: MockClient((_) async => http.Response(katalog(app: '1.0.0'), 200))));
    await settle(t);
    await t.tap(find.text('Pengaturan'));
    await settle(t);
    expect(find.text('Firmware 9.0'), findsOneWidget);
    final b = t.widget<FilledButton>(find.ancestor(of: find.text('Hubungkan BOTJAH dulu'), matching: find.byType(FilledButton)));
    expect(b.onPressed, isNull);
    await close(t);
  });
}
