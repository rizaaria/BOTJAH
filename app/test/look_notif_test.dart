import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/notif.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bentuk alat: bawaan, sinkron, percobaan, kembali, dilepas', () async {
    SharedPreferences.setMockInitialValues({'body_color': 'krem', 'ears': 'kelinci'});
    final d = BotjahDevice();
    await d.load();
    expect((d.real, d.experimenting), (null, false));
    // Bawaan firmware: hitam, telinga dan ekor kucing
    await d.adopt(Look.parse([1, 3, 0, 0])!);
    expect((d.bodyColor, d.ears, d.tail, d.experimenting), ('hitam', 'klasik', 'kucing', false));
    await d.setLook(ears: 'beruang');
    await d.adopt(Look.parse([1, 3, 0, 0])!); // tersambung lagi: percobaan tidak hilang
    expect((d.ears, d.experimenting), ('beruang', true));
    final again = BotjahDevice();
    await again.load();
    expect((again.ears, again.real), ('beruang', const Look('hitam', 'klasik', 'kucing')));
    await d.backToReal();
    expect(d.experimenting, isFalse);
    await d.adopt(const Look('abu', 'beruang', 'beruang')); // alatnya sendiri berubah
    expect(d.bodyColor, 'abu');
    await d.setDeviceMac('');
    expect(d.real, isNull);
    for (final bad in [<int>[], [1, 3, 0], [2, 0, 0, 0], [1, 9, 0, 0], [1, 0, 5, 0], [1, 0, 0, 4]]) {
      expect(Look.parse(bad), isNull);
    }
    expect(Look.parse(const Look('putih', 'kelinci', '').bytes), const Look('putih', 'kelinci', ''));
  });

  test('kode alat dari MAC: dibaca, disimpan, dihapus saat dilepas', () async {
    SharedPreferences.setMockInitialValues({});
    final d = BotjahDevice();
    await d.setInfo(DeviceInfo.parse([1, 0x0A, 0xB1, 0xC2, 0xD3, 0xE4, 0xF5, 4, 2]));
    await d.setDeviceMac('0A:B1:C2:D3:E4:F7'); // urutan saat pairing: info dulu, lalu alamat
    expect((d.info!.code, d.info!.firmware), ('0AB1-C2D3-E4F5', '4.2'));
    final again = BotjahDevice();
    await again.load();
    expect(again.info!.code, '0AB1-C2D3-E4F5');
    await d.setInfo(DeviceInfo.parse(const [])); // firmware lama
    expect(d.info, isNull);
    await again.setDeviceMac('');
    expect(again.info, isNull);
    expect(DeviceInfo.parse([2, 0, 0, 0, 0, 0, 0, 4, 2]), isNull);
  });

  test('notifikasi: dinyalakan tanpa layar, diketuk, denyut', () async {
    SharedPreferences.setMockInitialValues({'notif_on': true});
    final calls = <String>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      calls.add('${c.method} ${c.arguments}');
      return c.method == 'siap' ? {'tanpaLayar': true, 'buka': 'teman1'} : null;
    });
    final n = Notif(supported: true);
    await n.load();
    expect((n.on, n.headless, calls.join()), (true, true, 'siap nullalamat null'));
    final open = <String>[];
    n.onOpen = open.add;
    var beats = 0;
    n.onBeat = () => beats++;
    for (final c in const [MethodCall('buka', 'botjah'), MethodCall('denyut')]) {
      await m.handlePlatformMessage('botjah/notif', const StandardMethodCodec().encodeMethodCall(c), (_) {});
    }
    expect((open.join(), beats), ('teman1botjah', 1));
    n.show('teman1', 'Ana', 'halo');
    await n.enable(false);
    expect(calls, contains('jaga false'));
    m.setMockMethodCallHandler(Notif.channel, null);
  });

  test('notifikasi dorong: yang datang sebelum siap tetap diolah, alamat dicabut saat dimatikan', () async {
    SharedPreferences.setMockInitialValues({'notif_on': true});
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger, calls = <String>[];
    var antre = ['satu', 'dua'];
    m.setMockMethodCallHandler(Notif.channel, (c) async {
      calls.add(c.method);
      if (c.method == 'alamat') return 'token-1';
      if (c.method != 'ambil') return null;
      final l = antre;
      antre = [];
      return l;
    });
    Future<void> dariAndroid(String apa) async {
      await m.handlePlatformMessage('botjah/notif', const StandardMethodCodec().encodeMethodCall(MethodCall(apa)), (_) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    final n = Notif(supported: true), dapat = <String>[], alamat = <String?>[];
    n.onAddress = alamat.add;
    await n.load();
    await dariAndroid('dorong'); // belum ada yang menangani: dibiarkan di antrean
    expect((calls.contains('ambil'), alamat.join()), (false, 'token-1'));
    n.onPush = (d) async {
      if (d == 'satu') throw StateError('rusak'); // satu yang rusak tidak menahan yang lain
      dapat.add(d);
    };
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect((dapat.join(), calls.last), ('dua', 'selesai'));
    antre = ['tiga'];
    await dariAndroid('dorong');
    expect(dapat, ['dua', 'tiga']);
    await n.enable(false);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(alamat, ['token-1', '']);
    m.setMockMethodCallHandler(Notif.channel, null);
  });
}
