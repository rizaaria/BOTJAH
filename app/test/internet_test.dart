import 'dart:convert';
import 'dart:typed_data';
import 'package:botjah_app/models/botjah_device.dart';
import 'package:botjah_app/services/ble_service.dart';
import 'package:botjah_app/services/botjah_link.dart';
import 'package:botjah_app/services/net_link.dart';
import 'package:botjah_app/services/relay.dart';
import 'package:botjah_app/services/voice_clip.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'social_test.dart' show MemSeed;

final key = List.generate(32, (i) => i);
final aes = AesGcm.with256bits();
Uint8List hex(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
Future<void> jeda([int ms = 120]) => Future<void>.delayed(Duration(milliseconds: ms));

/// Perantara tiruan dengan satu BOTJAH di ujungnya. Aturannya sama dengan WifiLink di firmware.
class AlatTiruan extends Relay {
  Uint8List session = Uint8List.fromList(List.filled(8, 7));
  int n = 0;
  bool hidup = true, _on = false;
  int dibuka = 0;
  final diterima = <(int, List<int>)>[], dikirim = <Uint8List>[];
  final terakhir = <int, int>{};
  late String masuk;
  @override
  bool get online => _on;
  @override
  void connect() {
    dibuka++;
    _on = true;
    onState?.call(true);
  }

  void putus() {
    _on = false;
    onState?.call(false);
  }

  @override
  void subscribe(String topic) => masuk = topic;
  @override
  void unsubscribe(String topic) {}
  @override
  void close() => _on = false;

  Future<void> balas(int kind, List<int> data) async {
    final p = BytesBuilder()
      ..add(session)
      ..add((ByteData(4)..setUint32(0, ++n)).buffer.asUint8List())
      ..addByte(kind)
      ..add(data);
    final box = await aes.encrypt(p.takeBytes(), secretKey: SecretKey(key), aad: const [0x68]);
    final d = Uint8List.fromList([1, ...box.concatenation()]);
    dikirim.add(d);
    onMessage?.call(masuk, d);
  }

  @override
  bool publish(String topic, List<int> data) {
    if (_on && hidup) _terima(data);
    return _on;
  }

  Future<void> _terima(List<int> d) async {
    final p = Uint8List.fromList(await aes.decrypt(SecretBox.fromConcatenation(d.sublist(1), nonceLength: 12, macLength: 16), secretKey: SecretKey(key), aad: const [0x61]));
    final b = ByteData.sublistView(p), hp = b.getUint32(8), c = b.getUint32(12) * 0x100000000 + b.getUint32(16), kind = p[20], body = p.sublist(21);
    if (kind == NetLink.ping) return balas(NetLink.ping, [...body, 77, 2, 1, 4, 9]);
    if ('${p.sublist(0, 8)}' != '$session' || c <= (terakhir[hp] ?? 0)) return;
    terakhir[hp] = c;
    diterima.add((kind, body));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sandi dan alamat sama persis dengan firmware', () async {
    expect(await NetLink.topicOf(key, 'h'), 'botjah1/d/8a485487b6d5aeaea7dcb67ca30401a5/h');
    Future<List<int>> buka(String s, int aad) => aes.decrypt(SecretBox.fromConcatenation(hex(s).sublist(1), nonceLength: 12, macLength: 16), secretKey: SecretKey(key), aad: [aad]);
    expect(await buka('016465666768696a6b6c6d6e6f481bde6679e9569e3f605cecda656afd42c2060f8a65fb75a1d4a84bf912d547763e5a485f468e5444b9250ee0', 0x61), [0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 5, 1, 9, 8, 7, 6, 5, 4, 3, 2]);
    expect(await buka('016465666768696a6b6c6d6e6f4f1cd9617eee51993e625febdf356b041e803fddbde717e56b5f64feec657e', 0x68), [7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0, 3, 5, 80, 1]);
  });

  test('kenalan, kirim, terima, rekaman ulang ditolak, alat menyala ulang', () async {
    final alat = AlatTiruan(), masuk = <(int, List<int>)>[];
    final l = NetLink(makeRelay: (_) => alat, phone: 9)..onData = (k, d) => masuk.add((k, d.toList()));
    expect(l.send(1, [1]), isFalse);
    await l.use(key);
    await jeda();
    expect(l.live, isTrue);
    expect('$masuk', '[(5, [77, 2]), (240, [4, 9])]');
    l
      ..send(4, [4, 5])
      ..send(4, [6]);
    await jeda();
    expect('${alat.diterima}', '[(15, [12]), (4, [4, 5]), (4, [6])]');

    await alat.balas(8, [0]);
    await jeda();
    alat.onMessage!(alat.masuk, alat.dikirim.last); // direkam lalu diputar ulang orang lain
    alat.onMessage!(alat.masuk, Uint8List.fromList([...alat.dikirim.last]..[20] ^= 1));
    alat.onMessage!(alat.masuk, Uint8List(60));
    await jeda();
    expect(masuk.where((m) => m.$1 == 8), hasLength(1));

    alat
      ..session = Uint8List.fromList(List.filled(8, 3))
      ..n = 0
      ..terakhir.clear();
    await alat.balas(8, [1]); // sesi baru: HP berkenalan dulu
    await jeda();
    await alat.balas(8, [2]);
    await jeda();
    expect(masuk.last.$2, [2]);
    alat.diterima.clear();
    l.send(4, [8]);
    await jeda();
    expect('${alat.diterima.last}', '(4, [8])');
    l.dispose();
    expect(l.live, isFalse);
  });

  test('alat diam atau perantara putus: kembali ke Bluetooth', () async {
    var now = DateTime(2027);
    final alat = AlatTiruan(), l = NetLink(makeRelay: (_) => alat, phone: 9, clock: () => now);
    await l.use(key);
    await jeda();
    expect(l.live, isTrue);
    now = now.add(const Duration(seconds: 101));
    expect((l.live, l.send(1, [1])), (false, false));
    l.retry();
    await jeda();
    expect(l.live, isTrue);
    alat.putus();
    expect(l.live, isFalse);
    l.dispose();
  });

  test('suara teman: nama dikirim ke alat, suaranya baru sesudah telinga diketuk', () async {
    SharedPreferences.setMockInitialValues({'device_mac': '0A:B1:C2:D3:E4:F7'});
    final d = BotjahDevice();
    await d.load();
    final alat = AlatTiruan(), store = MemSeed();
    await store.write(jsonEncode({'a': d.deviceMac, 'k': base64.encode(key), 'h': 5}));
    final link = BotjahLink(ble: BleService(), device: d, keys: store, relay: (_) => alat);
    await link.loadNet();
    await jeda(300);
    await d.setInfo(DeviceInfo.parse([1, 1, 2, 3, 4, 5, 6, 5, 0]));
    List<List<int>> isi(int k) => [for (final (x, b) in alat.diterima) if (x == k) b];
    final pelan = VoiceClip(Uint8List.fromList([for (var i = 0; i < 800; i++) i.isEven ? 138 : 118]));
    alat.diterima.clear();
    link
      ..voiceArrived('Ana', pelan)
      ..voiceArrived('Ana', pelan);
    await jeda();
    expect((isi(7).length, utf8.decode(isi(7).first.sublist(1)), isi(NetLink.voice).length), (2, 'Ana', 0));
    await alat.balas(8, [evListen]);
    await jeda(600);
    final s = [for (final p in isi(NetLink.voice)) ...p];
    expect(s.length, 800 * 2 + 4800); // dua rekaman dengan jeda 0,6 detik
    expect((s[0], s[1], s[1000], s.last), (188, 68, 128, 68)); // dikeraskan 6x
    await alat.balas(8, [evListen]); // tidak diputar dua kali
    await jeda(200);
    expect(isi(NetLink.voice).expand((p) => p).length, s.length);

    alat.diterima.clear();
    await link.playOnDevice(pelan);
    await jeda();
    expect((link.canPlayOnDevice, isi(NetLink.voice).expand((p) => p).length), (true, 800));
    await d.setInfo(DeviceInfo.parse([1, 1, 2, 3, 4, 5, 6, 4, 9]));
    link.voiceArrived('Ana', pelan);
    await jeda();
    expect('${isi(7)}', '[[0]]'); // firmware lama: pemberitahuan saja
    link.dispose();
  });

  test('kunci tersimpan: setelah dibuka ulang langsung online, dilepas ikut terhapus', () async {
    SharedPreferences.setMockInitialValues({'device_mac': '0A:B1:C2:D3:E4:F7'});
    final d = BotjahDevice();
    await d.load();
    final alat = AlatTiruan(), store = MemSeed();
    await store.write(jsonEncode({'a': d.deviceMac, 'k': base64.encode(key), 'h': 5}));
    final link = BotjahLink(ble: BleService(), device: d, keys: store, relay: (_) => alat);
    await link.loadNet();
    await jeda(300);
    await d.setInfo(DeviceInfo.parse([1, 1, 2, 3, 4, 5, 6, 4, 8]));
    link.net!.beat();
    await jeda();
    expect(d.info!.firmware, '4.9'); // versi ikut dalam balasan internet
    expect((link.canUseBluetooth, link.canUseWifi), (true, false));
    alat.diterima.clear();
    link.notifyMessage('Ibu', 'kata ' * 80);
    await link.useRadio(wifi: false);
    await jeda();
    expect('${alat.diterima}', contains('(16, [5])'));
    final potong = [for (final (k, d) in alat.diterima) if (k == 3) d];
    expect((potong.length, potong.first.first, potong.skip(1).every((d) => d.first == 255)), (3, 3, true));
    expect((link.viaInternet, link.isConnected, link.canVow, d.batteryPercent), (true, true, true, 77));
    await link.forgetDevice();
    expect((link.net, await store.read()), (null, null));
    link.dispose();

    // Alat lain: kuncinya tidak dipakai
    await store.write(jsonEncode({'a': 'lain', 'k': base64.encode(key), 'h': 5}));
    final lain = AlatTiruan(), b = BotjahLink(ble: BleService(), device: d, keys: store, relay: (_) => lain);
    await b.loadNet();
    expect(lain.dibuka, 0);
    b.dispose();
  });
}
