// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:botjah_app/services/ble_service_mobile.dart';
import 'package:flutter_blue_plus_platform_interface/flutter_blue_plus_platform_interface.dart' hide Guid;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';

/// BOTJAH tiruan di balik pustaka Bluetooth: menolak semua perintah selain membaca info sebelum kode benar.
base class Alat extends FlutterBluePlusPlatform {
  int major = 4, minor = 5;
  final log = <String>[];
  bool trusted = false; // sambungan sekarang sudah lolos kode
  bool deviceKnows = false; // kunci HP ini tersimpan di alat
  static const mac = DeviceIdentifier('AA:BB:CC:DD:EE:FF');
  static Guid id(String x) => Guid('b07a40$x-1234-4321-abcd-000000000000');

  final _conn = StreamController<BmConnectionStateResponse>.broadcast(), _svc = StreamController<BmDiscoverServicesResult>.broadcast();
  final _rx = StreamController<BmCharacteristicData>.broadcast(), _tx = StreamController<BmCharacteristicData>.broadcast();
  final _desc = StreamController<BmDescriptorData>.broadcast();
  @override
  Stream<BmConnectionStateResponse> get onConnectionStateChanged => _conn.stream;
  @override
  Stream<BmDiscoverServicesResult> get onDiscoveredServices => _svc.stream;
  @override
  Stream<BmCharacteristicData> get onCharacteristicReceived => _rx.stream;
  @override
  Stream<BmCharacteristicData> get onCharacteristicWritten => _tx.stream;
  @override
  Stream<BmDescriptorData> get onDescriptorWritten => _desc.stream;
  @override
  Future<BmBluetoothAdapterState> getAdapterState(BmBluetoothAdapterStateRequest request) async => BmBluetoothAdapterState(adapterState: BmAdapterStateEnum.on);

  void _state(BmConnectionStateEnum s) =>
      Timer.run(() => _conn.add(BmConnectionStateResponse(remoteId: mac, connectionState: s, disconnectReasonCode: null, disconnectReasonString: null)));

  @override
  Future<bool> connect(BmConnectRequest request) async {
    log.add('sambung');
    _state(BmConnectionStateEnum.connected);
    return true;
  }

  @override
  Future<bool> disconnect(BmDisconnectRequest request) async {
    trusted = false;
    log.add('putus');
    _state(BmConnectionStateEnum.disconnected);
    return true;
  }

  @override
  Future<bool> discoverServices(BmDiscoverServicesRequest request) async {
    final p = BmCharacteristicProperties(
        broadcast: false, read: true, writeWithoutResponse: true, write: true, notify: true, indicate: false, authenticatedSignedWrites: false, extendedProperties: false, notifyEncryptionRequired: false, indicateEncryptionRequired: false);
    Timer.run(() => _svc.add(BmDiscoverServicesResult(remoteId: mac, success: true, errorCode: 0, errorString: '', services: [
          BmBluetoothService(remoteId: mac, primaryServiceUuid: null, serviceUuid: id('01'), characteristics: [
            for (final c in ['02', '03', '04', '05', '06', '07', '08', '09', '0a', '0b', '0c', '0d', '0e'])
              BmBluetoothCharacteristic(remoteId: mac, primaryServiceUuid: null, serviceUuid: id('01'), characteristicUuid: id(c), instanceId: 0, descriptors: [], properties: p),
          ])
        ])));
    return true;
  }

  BmCharacteristicData _data(Guid c, List<int> v, bool ok) =>
      BmCharacteristicData(remoteId: mac, primaryServiceUuid: null, serviceUuid: id('01'), characteristicUuid: c, instanceId: 0, value: v, success: ok, errorCode: ok ? 0 : 5, errorString: ok ? '' : 'INSUFFICIENT_AUTHENTICATION');

  bool _open(Guid c) => trusted || major * 100 + minor < 405 || c == id('0c');

  @override
  Future<bool> readCharacteristic(BmReadCharacteristicRequest request) async {
    final c = request.characteristicUuid, ok = _open(c);
    Timer.run(() => _rx.add(_data(c, c == id('0c') ? [1, 1, 2, 3, 4, 5, 6, major, minor] : [1, 3, 0, 0], ok)));
    return true;
  }

  @override
  Future<bool> writeCharacteristic(BmWriteCharacteristicRequest request) async {
    final ok = _open(request.characteristicUuid);
    log.add(ok ? 'jam' : 'ditolak');
    Timer.run(() => _tx.add(_data(request.characteristicUuid, request.value, ok)));
    return true;
  }

  @override
  Future<bool> setNotifyValue(BmSetNotifyValueRequest request) async {
    log.add(_open(request.characteristicUuid) ? 'dengar' : 'dengar sebelum kode');
    Timer.run(() => _desc.add(BmDescriptorData(
        remoteId: mac, primaryServiceUuid: null, serviceUuid: id('01'), characteristicUuid: request.characteristicUuid, instanceId: 0, descriptorUuid: Guid('2902'), value: [1], success: true, errorCode: 0, errorString: '')));
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final a = Alat(); // pustaka hanya mendengarkan alat tiruan yang pertama dipasang
  FlutterBluePlusPlatform.instance = a;
  late BleService ble;
  late bool phoneKnows; // HP merasa sudah terdaftar
  late bool codeOk;
  late int asked;
  List<int>? info;

  void setUpBot(int major, int minor) {
    a
      ..major = major
      ..minor = minor
      ..trusted = a.deviceKnows = false
      ..log.clear();
    phoneKnows = false;
    codeOk = true;
    asked = 0;
    info = null;
    ble = BleService(bond: (d) async {
      if (phoneKnows) {
        a.trusted = a.deviceKnows;
        return true;
      }
      asked++;
      expect(ble.pairing, isTrue);
      if (!codeOk) throw StateError('kode salah');
      phoneKnows = a.deviceKnows = a.trusted = true;
      return false;
    }, unbond: (d) async {
      a.log.add('hapus kunci');
      phoneKnows = false;
    })
      ..onInfo = (d) => info = d;
  }

  ScanResult seen() => ScanResult(
      device: BluetoothDevice(remoteId: Alat.mac),
      advertisementData: AdvertisementData(advName: 'BOTJAH-E5F6', txPowerLevel: null, appearance: null, connectable: true, manufacturerData: const {}, serviceData: const {}, serviceUuids: const []),
      rssi: -40,
      timeStamp: DateTime(2027));

  Future<void> settle([int ms = 150]) => Future<void>.delayed(Duration(milliseconds: ms));

  // Bersihkan keadaan pustaka supaya tes berikutnya mulai dari terputus
  tearDown(() async {
    ble.disconnect();
    await settle();
  });

  test('HP baru diminta kode, lalu baru mendengarkan alat', () async {
    setUpBot(4, 5);
    await ble.connectToDevice(seen());
    await settle();
    expect(ble.isConnected, isTrue);
    expect(asked, 1);
    expect(ble.pairing, isFalse);
    expect(info, [1, 1, 2, 3, 4, 5, 6, 4, 5]);
    expect(a.log, isNot(contains('ditolak')));
    expect(a.log, isNot(contains('dengar sebelum kode')));
    expect(a.log.where((x) => x == 'dengar').length, 4);
  });

  test('kode salah: tidak tersambung dan pesannya jelas', () async {
    setUpBot(4, 5);
    codeOk = false;
    await ble.connectToDevice(seen());
    await settle();
    expect(ble.isConnected, isFalse);
    expect(ble.lastError, contains('6 angka'));
    expect(a.log, isNot(contains('jam')));
    expect(a.log, contains('putus'));
  });

  test('firmware lama tetap tersambung tanpa kode', () async {
    setUpBot(4, 4);
    await ble.connectToDevice(seen());
    await settle();
    expect((ble.isConnected, asked), (true, 0));
  });

  test('sambung sendiri: HP terdaftar tidak ditanya lagi', () async {
    setUpBot(4, 5);
    phoneKnows = a.deviceKnows = true;
    ble.keep(Alat.mac.str);
    await settle();
    expect((ble.isConnected, asked), (true, 0));
  });

  test('sambung sendiri: kode dibatalkan tidak muncul terus, menunggu pengguna', () async {
    setUpBot(4, 5);
    codeOk = false;
    ble.keep(Alat.mac.str);
    await settle();
    expect((ble.isConnected, ble.needsCode, asked), (false, true, 1));
    ble.retry(); // aplikasi dibuka lagi sesudah kotaknya ditutup
    await settle();
    expect(asked, 1);
    codeOk = true;
    ble.enterCode();
    await settle();
    expect((ble.isConnected, ble.needsCode, asked), (true, false, 2));
  });

  test('alat melupakan HP: kunci lama dihapus pada kegagalan kedua, lalu minta kode', () async {
    setUpBot(4, 5);
    phoneKnows = true;
    ble.keep(Alat.mac.str);
    await settle();
    expect(a.log, isNot(contains('hapus kunci')));
    expect(ble.needsCode, isFalse);
    await settle(5300);
    expect(a.log, contains('hapus kunci'));
    expect(ble.needsCode, isTrue);
    ble.enterCode();
    await settle();
    expect((ble.isConnected, asked), (true, 1));
  });

  test('melepas alat ikut menghapus kunci di HP', () async {
    setUpBot(4, 5);
    await ble.connectToDevice(seen());
    ble.disconnect();
    await settle();
    expect(phoneKnows, isFalse);
    expect(a.log.sublist(a.log.length - 2), ['putus', 'hapus kunci']);
  });
}
