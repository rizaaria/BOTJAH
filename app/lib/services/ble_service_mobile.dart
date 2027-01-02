import 'aman.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'lcd_text.dart';
import 'ble_types.dart';
import 'ota_sender.dart';
import 'voice_clip.dart';
import '../lang.dart';

// Re-export types yang dipakai file lain via ble_service.dart
export 'package:flutter_blue_plus/flutter_blue_plus.dart' show ScanResult, BluetoothDevice;
export 'ble_types.dart';

// BLE UUIDs — must match firmware
const _serviceUuid      = 'b07a4001-1234-4321-abcd-000000000000';
const _timeSyncUuid     = 'b07a4002-1234-4321-abcd-000000000000';
const _notificationUuid = 'b07a4003-1234-4321-abcd-000000000000';
const _coupleUuid       = 'b07a4004-1234-4321-abcd-000000000000';
const _deviceStatusUuid = 'b07a4005-1234-4321-abcd-000000000000';
const _audioStreamUuid  = 'b07a4006-1234-4321-abcd-000000000000';
const _walkieCmdUuid    = 'b07a4007-1234-4321-abcd-000000000000';
const _quickActionUuid  = 'b07a4008-1234-4321-abcd-000000000000';
const _alarmSyncUuid    = 'b07a4009-1234-4321-abcd-000000000000';
const _settingsUuid     = 'b07a400a-1234-4321-abcd-000000000000'; // [kecerahan %, volume %], 255 = tetap
const _lookUuid         = 'b07a400b-1234-4321-abcd-000000000000'; // [1, warna, telinga, ekor]
const _infoUuid         = 'b07a400c-1234-4321-abcd-000000000000'; // [1, MAC 6 byte, firmware mayor, minor]
const _otaUuid          = 'b07a400d-1234-4321-abcd-000000000000'; // perintah dan jawaban update, lihat ota_sender.dart
const _wifiUuid         = 'b07a400f-1234-4321-abcd-000000000000'; // lihat WifiLink.h
const _otaDataUuid      = 'b07a400e-1234-4321-abcd-000000000000'; // [posisi 4 byte][isi]

/// HP belum terdaftar di BOTJAH: kode salah, dibatalkan, atau tidak dimasukkan.
class PairingError implements Exception {
  const PairingError();
}

class BleService extends ChangeNotifier with Aman {
  /// [bond] meminta kode lewat kotak bawaan Android; mengembalikan true bila HP ini memang sudah terdaftar.
  BleService({Future<bool> Function(BluetoothDevice)? bond, Future<void> Function(BluetoothDevice)? unbond})
      : _bond = bond ?? _androidBond,
        _unbond = unbond ?? _androidUnbond;

  final Future<bool> Function(BluetoothDevice) _bond;
  final Future<void> Function(BluetoothDevice) _unbond;

  static Future<bool> _androidBond(BluetoothDevice d) async {
    if (!Platform.isAndroid) return false; // iOS memintanya sendiri
    if (await d.bondState.first == BluetoothBondState.bonded) return true;
    await d.createBond();
    return false;
  }

  static Future<void> _androidUnbond(BluetoothDevice d) async {
    if (Platform.isAndroid) await d.removeBond();
  }

  /// Kotak kode sedang tampil.
  bool pairing = false;

  /// Alat yang disimpan meminta kode lagi. Tidak diulang sendiri supaya kotaknya tidak muncul terus.
  bool needsCode = false;
  int _refused = 0;

  static const supported = true;
  String? lastError;
  BluetoothDevice? _device;
  BluetoothCharacteristic? _timeSyncChar;
  BluetoothCharacteristic? _notifChar;
  BluetoothCharacteristic? _coupleChar;
  BluetoothCharacteristic? _audioChar;
  BluetoothCharacteristic? _walkieChar;
  BluetoothCharacteristic? _quickActionChar;
  BluetoothCharacteristic? _alarmChar;
  BluetoothCharacteristic? _settingsChar;
  BluetoothCharacteristic? _lookChar;
  BluetoothCharacteristic? _infoChar, _statusChar;
  BluetoothCharacteristic? _otaChar, _otaDataChar, _wifiChar;

  /// Jalur internet dicoba dulu; true bila terkirim. Jenisnya = angka akhir UUID karakteristik.
  bool Function(int kind, List<int> data)? viaNet;
  void Function(List<int>)? onWifi;

  BleConnectionState _state = BleConnectionState.disconnected;
  BleConnectionState get state => _state;
  bool get isConnected => _state == BleConnectionState.connected;
  BluetoothDevice? get connectedDevice => _device;

  final List<ScanResult> _scanResults = [];
  List<ScanResult> get scanResults => List.unmodifiable(_scanResults);

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<bool>? _scanningSub;

  void Function(DeviceStatus)? onStatusUpdate;
  void Function(List<int>)? onDeviceEvent; // pelukan, mulai/selesai rekaman
  void Function(List<int>)? onVoiceData;

  // ── Scan ────────────────────────────────────────────────────
  Future<void> startScan() async {
    if (_state == BleConnectionState.scanning) return;
    _scanResults.clear();
    lastError = null;
    _setState(BleConnectionState.scanning);

    _scanSub?.cancel();
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      _scanResults
        ..clear()
        ..addAll(results);
      notifyListeners();
    });

    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(_serviceUuid)],
        timeout: const Duration(seconds: 10),
      );
      await _scanningSub?.cancel();
      _scanningSub = FlutterBluePlus.isScanning.listen((scanning) {
        if (!scanning && _state == BleConnectionState.scanning) {
          _setState(BleConnectionState.disconnected);
        }
      });
    } catch (e) {
      // Bluetooth mati / izin ditolak / perangkat tanpa Bluetooth
      debugPrint('[BLE] Scan error: $e');
      lastError = tr('Bluetooth tidak bisa dipakai. Nyalakan Bluetooth dan beri izin, lalu coba lagi.', 'Bluetooth is not available. Turn on Bluetooth, allow access, then try again.');
      _setState(BleConnectionState.disconnected);
    }
  }

  void stopScan() {
    FlutterBluePlus.stopScan();
    _scanSub?.cancel();
    _setState(BleConnectionState.disconnected);
  }

  /// Mencari BOTJAH lain tanpa memutus alat yang sedang terhubung.
  Future<List<NearbyBot>> scanNearby() async {
    final found = <String, NearbyBot>{};
    final sub = FlutterBluePlus.scanResults.listen((l) {
      for (final r in l) {
        found[r.device.remoteId.str] = NearbyBot(r.device.platformName.isEmpty ? 'BOTJAH' : r.device.platformName, r.device.remoteId.str, r.rssi);
      }
    });
    try {
      await FlutterBluePlus.startScan(withServices: [Guid(_serviceUuid)], timeout: const Duration(seconds: 6));
      await FlutterBluePlus.isScanning.where((s) => !s).first;
    } finally {
      await sub.cancel();
    }
    found.remove(_device?.remoteId.str);
    return found.values.toList()..sort((a, b) => b.rssi - a.rssi);
  }

  // ── Connect ─────────────────────────────────────────────────
  String? _keep; // alamat alat yang disambung ulang sendiri
  bool _auto = false, _preparing = false;
  Timer? _again;

  Future<void> connectToDevice(ScanResult result) async {
    stopScan();
    _setState(BleConnectionState.connecting);
    try {
      _auto = false;
      await _watch(result.device);
      await _device!.connect(timeout: const Duration(seconds: 10), mtu: 247);
      await _ready();
      if (!isConnected) throw StateError('alat belum siap');
    } catch (e) {
      debugPrint('[BLE] Connect error: $e');
      lastError = e is PairingError
          ? tr('Kode belum cocok. Ketuk Hubungkan lagi, lalu masukkan 6 angka baru di layar BOTJAH.', 'The code did not match. Tap Connect again, then enter the new 6 digits on BOTJAH\'s screen.')
          : tr('Gagal terhubung. Dekatkan BOTJAH dan coba lagi.', 'Could not connect. Bring BOTJAH closer and try again.');
      _device?.disconnect().ignore();
      _setState(BleConnectionState.disconnected);
    }
  }

  /// Sambungkan sendiri ke alat ini kapan pun ia terlihat, juga di latar belakang.
  void keep(String mac) {
    if (_keep == mac) return;
    _keep = mac;
    if (!isConnected && _state != BleConnectionState.connecting) _reconnect();
  }

  /// Dipanggil saat aplikasi dibuka, misalnya sesudah izin diberikan.
  void retry() {
    if (_keep != null && !isConnected && !_auto && !needsCode && !pairing) _reconnect();
  }

  /// Pengguna siap memasukkan kode.
  void enterCode() {
    needsCode = false;
    notifyListeners();
    _reconnect();
  }

  Future<void> _reconnect() async {
    final mac = _keep;
    _again?.cancel();
    if (mac == null || isConnected || _state == BleConnectionState.connecting) return;
    try {
      _auto = true;
      await _watch(BluetoothDevice.fromId(mac));
      await _device!.connect(autoConnect: true, mtu: null); // langsung kembali; tersambung saat alat terlihat
    } catch (e) {
      debugPrint('[BLE] Auto connect: $e');
      _auto = false;
      _again = Timer(const Duration(seconds: 30), _reconnect);
    }
  }

  Future<void> _watch(BluetoothDevice d) async {
    _device = d;
    await _connSub?.cancel();
    _connSub = d.connectionState.listen((s) {
      if (s == BluetoothConnectionState.connected) {
        if (_auto && !isConnected) _ready();
      } else if (isConnected) {
        _clearChars();
        _setState(BleConnectionState.disconnected);
        if (!_auto) _reconnect(); // mode otomatis sudah diurus Android
      }
    });
  }

  Future<void> _ready() async {
    if (_preparing) return;
    _preparing = true;
    try {
      if (_auto && Platform.isAndroid) await _device!.requestMtu(247);
      await _discoverServices();
      final info = await _infoBytes();
      if (_asksCode(info)) {
        await _pair();
      } else {
        await _syncTime();
      }
      await _subscribe(); // sesudah kode: alat tidak mengirim apa pun sebelum itu
      lastError = null;
      needsCode = false;
      _setState(BleConnectionState.connected);
      onInfo?.call(info);
      await _readLook();
      await readWifi();
    } catch (e) {
      debugPrint('[BLE] Prepare error: $e');
      if (!_auto) rethrow;
      // Sambungan setengah jadi: putus lalu coba lagi
      _auto = false;
      _device?.disconnect().ignore();
      if (e is PairingError) {
        needsCode = true;
        notifyListeners();
      } else {
        _again = Timer(const Duration(seconds: 5), _reconnect);
      }
    } finally {
      _preparing = false;
    }
  }

  // ── Kode pairing ─────────────────────────────────────────────
  /// Firmware 4.5 ke atas hanya menerima HP yang memasukkan kode di layarnya.
  static bool _asksCode(List<int> info) => info.length >= 9 && info[7] * 100 + info[8] >= 405;

  Future<void> _pair() async {
    final d = _device!;
    var known = false;
    pairing = true;
    notifyListeners();
    try {
      known = await _bond(d);
    } catch (e) {
      debugPrint('[BLE] Pairing: $e');
      throw const PairingError();
    } finally {
      pairing = false;
      notifyListeners();
    }
    try {
      await _syncTime(); // perintah terkunci pertama: membuktikan kuncinya masih berlaku
      _refused = 0;
    } catch (e) {
      // HP merasa terdaftar, tetapi alat menolak: mungkin "Lupakan HP" dipilih di alat.
      // Sekali gagal bisa karena sinyal, jadi baru dihapus pada kegagalan kedua.
      if (!known || (_auto && ++_refused < 2)) rethrow;
      _refused = 0;
      try {
        await _unbond(d);
      } catch (e) {
        debugPrint('[BLE] Unbond: $e');
      }
      throw const PairingError();
    }
  }

  // ── Disconnect ───────────────────────────────────────────────
  /// Melepas alat: HP ini juga menghapus kuncinya.
  void disconnect() {
    final d = _device ?? (_keep == null ? null : BluetoothDevice.fromId(_keep!));
    needsCode = pairing = false;
    _refused = 0;
    _keep = null;
    _auto = false;
    _again?.cancel();
    _connSub?.cancel();
    if (d != null) _release(d);
    _device = null;
    _clearChars();
    _setState(BleConnectionState.disconnected);
  }

  Future<void> _release(BluetoothDevice d) async {
    try {
      await d.disconnect();
    } catch (e) {
      debugPrint('[BLE] Disconnect: $e');
    }
    try {
      await _unbond(d);
    } catch (e) {
      debugPrint('[BLE] Unbond: $e');
    }
  }

  // ── Bentuk alat ──────────────────────────────────────────────
  void Function(List<int>)? onLook;

  /// Kode alat dan versi firmware. Kosong: firmware lama yang belum punya.
  void Function(List<int>)? onInfo;

  /// Gagal dibaca = sambungan diulang, supaya alat yang meminta kode tidak dikira firmware lama.
  Future<List<int>> _infoBytes() async => await _infoChar?.read() ?? const [];

  Future<void> _readLook() async {
    try {
      final c = _lookChar;
      if (c != null) onLook?.call(await c.read()); // firmware lama belum punya
    } catch (e) {
      debugPrint('[BLE] Look error: $e');
    }
  }

  // ── Wi-Fi alat ───────────────────────────────────────────────
  bool get hasWifi => isConnected && _wifiChar != null;

  Future<void> readWifi() async {
    try {
      final c = _wifiChar;
      if (c != null) onWifi?.call(await c.read());
    } catch (e) {
      debugPrint('[BLE] Wi-Fi: $e');
    }
  }

  /// Selalu lewat Bluetooth, yang sudah terenkripsi dan lolos kode.
  Future<bool> sendWifi(List<int> d) async {
    try {
      if (!hasWifi) return false;
      await _wifiChar!.write(d, withoutResponse: false);
      return true;
    } catch (e) {
      debugPrint('[BLE] Wi-Fi: $e');
      return false;
    }
  }

  /// true bila alat menerima dan menyimpannya.
  Future<bool> sendLook(List<int> look) async {
    try {
      final c = _lookChar;
      if (c == null || !isConnected) return false;
      await c.write(look, withoutResponse: false);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return listEquals(await c.read(), look);
    } catch (e) {
      debugPrint('[BLE] Look error: $e');
      return false;
    }
  }

  void _clearChars() {
    _timeSyncChar = _notifChar = _coupleChar = _settingsChar = _lookChar = _infoChar = _otaChar = _otaDataChar = _wifiChar = null;
    _audioChar = _walkieChar = _quickActionChar = _alarmChar = _statusChar = null;
  }

  // ── Discover services ────────────────────────────────────────
  Future<void> _discoverServices() async {
    if (_device == null) return;
    final services = await _device!.discoverServices();
    for (final svc in services) {
      if (svc.uuid.toString().toLowerCase() != _serviceUuid) continue;
      for (final c in svc.characteristics) {
        final uuid = c.uuid.toString().toLowerCase();
        if (uuid == _timeSyncUuid)     _timeSyncChar = c;
        if (uuid == _notificationUuid) _notifChar    = c;
        if (uuid == _coupleUuid)       _coupleChar   = c;
        if (uuid == _deviceStatusUuid) _statusChar   = c;
        if (uuid == _audioStreamUuid)  _audioChar    = c;
        if (uuid == _walkieCmdUuid)    _walkieChar   = c;
        if (uuid == _quickActionUuid)  _quickActionChar = c;
        if (uuid == _alarmSyncUuid)    _alarmChar    = c;
        if (uuid == _settingsUuid)     _settingsChar = c;
        if (uuid == _lookUuid)         _lookChar     = c;
        if (uuid == _infoUuid)         _infoChar     = c;
        if (uuid == _otaDataUuid)      _otaDataChar  = c;
        if (uuid == _wifiUuid)         _wifiChar     = c;
        if (uuid == _otaUuid)          _otaChar      = c;
      }
    }
  }

  Future<void> _subscribe() async {
    await _listen(_statusChar, _onStatus);
    await _listen(_audioChar, (d) => onVoiceData?.call(d));
    await _listen(_quickActionChar, _onEvent);
    await _listen(_otaChar, _otaReplies.add);
    await _listen(_wifiChar, (d) => onWifi?.call(d));
  }

  // ── Update firmware ──────────────────────────────────────────
  final _otaReplies = StreamController<List<int>>.broadcast();

  /// false: firmware di alat terlalu lama, harus lewat kabel USB dulu.
  bool get canUpdate => isConnected && _otaChar != null && _otaDataChar != null;

  Future<void> updateFirmware(Uint8List package, void Function(double) onProgress) async {
    final c = _otaChar, d = _otaDataChar, dev = _device;
    if (!canUpdate || c == null || d == null || dev == null) throw const OtaError(0);
    await _setFast(true);
    try {
      await OtaSender(
        control: (x) => c.write(x, withoutResponse: false),
        data: (x) => d.write(x, withoutResponse: true),
        replies: _otaReplies.stream,
        chunk: (dev.mtuNow - 7).clamp(16, 240), // 3 byte kepala BLE + 4 byte posisi
      ).send(package, onProgress);
      // Firmware baru bisa punya layanan baru, jadi daftar lama yang disimpan Android dibuang
      if (defaultTargetPlatform == TargetPlatform.android) await dev.clearGattCache();
    } on OtaError {
      rethrow;
    } catch (e) {
      debugPrint('[BLE] Sesudah update: $e'); // firmware sudah terkirim
    } finally {
      if (isConnected) await _setFast(false);
    }
  }

  // ── Kiriman dari alat ────────────────────────────────────────
  Future<void> _listen(BluetoothCharacteristic? c, void Function(List<int>) onData) async {
    if (c == null) return;
    try {
      // Didaftarkan sebelum menyalakan notifikasi supaya kiriman pertama tidak terlewat
      _device!.cancelWhenDisconnected(c.onValueReceived.listen(onData));
      await c.setNotifyValue(true);
    } catch (e) {
      debugPrint('[BLE] Subscribe error: $e');
    }
  }

  void _onStatus(List<int> d) {
    if (d.length >= 2) onStatusUpdate?.call(DeviceStatus(batteryPercent: d[0], mood: d[1]));
  }

  void _onEvent(List<int> d) {
    if (d.isEmpty) return;
    if (d[0] == evVoiceStart) _setFast(true);
    if (d[0] == evVoiceEnd) _setFast(false);
    onDeviceEvent?.call(d);
  }

  /// Jalur cepat selama suara mengalir (hanya ada di Android), lalu kembali hemat baterai.
  Future<void> _setFast(bool on) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _device?.requestConnectionPriority(connectionPriorityRequest: on ? ConnectionPriority.high : ConnectionPriority.balanced);
    } catch (e) {
      debugPrint('[BLE] Priority error: $e');
    }
  }

  // ── Time sync ────────────────────────────────────────────────
  Future<void> _syncTime() async {
    if (_timeSyncChar == null) return;
    await _timeSyncChar!.write(_nowBytes(), withoutResponse: false);
  }

  static List<int> _nowBytes() {
    final now = DateTime.now();
    return [now.year >> 8, now.year & 0xFF, now.month, now.day, now.hour, now.minute, now.second, now.weekday % 7];
  }

  // ── Write helpers ────────────────────────────────────────────
  BluetoothCharacteristic? _charOf(int kind) => switch (kind) { 0x02 => _timeSyncChar, 0x03 => _notifChar, 0x04 => _coupleChar, 0x07 => _walkieChar, 0x08 => _quickActionChar, 0x09 => _alarmChar, 0x0A => _settingsChar, _ => null };

  Future<void> _write(int kind, List<int> data) async {
    if (viaNet?.call(kind, data) ?? false) return;
    final c = _charOf(kind);
    if (c == null || !isConnected) return;
    try {
      await c.write(data, withoutResponse: true);
    } catch (e) {
      debugPrint('[BLE] Write error: $e');
    }
  }

  // ── Public API ───────────────────────────────────────────────
  void sendCoupleAction(int type, [String from = '']) => _write(0x04, [type, ...utf8.encode(from).take(60)]);
  void sendAi(int step, int seconds, [int mood = 1]) => _write(0x04, step == aiAnswer ? [step, seconds, mood] : [step]);
  void sendDrink(int glasses) => _write(0x04, [3, glasses.clamp(0, 255)]);
  // Firmware 4.6 ke bawah mengabaikan tiga perintah ini
  void sendEat(int meals) => _write(0x04, [8, meals.clamp(0, 255)]);
  void sendNeeds(int? hungry, int? thirsty) {
    int m(int? v) => v == null ? 0xFFFF : v.clamp(0, 0xFFFE);
    _write(0x09, [0x12, m(hungry) >> 8, m(hungry) & 255, m(thirsty) >> 8, m(thirsty) & 255]);
  }
  void sendLanguage(bool english) => _write(0x0A, [255, 255, english ? 1 : 0]);
  Future<void> sendWater(List<int> payload) => _write(0x09, payload);
  void sendWalkieCommand(int cmd, [String from = '']) => _write(0x07, [cmd, ...utf8.encode(from).take(60)]);

  /// [panjang judul][judul][pesan], lalu sambungannya [255][pesan] (firmware 4.9).
  Future<void> sendNotification(String title, String message, {bool long = false}) async {
    final t = lcdText(title).codeUnits.take(40).toList(), parts = lcdParts(message, long: long, more: tr('lanjut di HP', 'more on your phone'));
    await _write(0x03, [t.length, ...t, ...parts.first.codeUnits]);
    for (final p in parts.skip(1)) {
      await _write(0x03, [255, ...p.codeUnits]);
    }
  }

  /// Diabaikan bila firmware belum punya karakteristik pengaturan.
  void sendSettings({int? brightness, int? volume}) =>
      _write(0x0A, [brightness ?? 255, volume ?? 255]);
  void sendQuickAction(int type)   => _write(0x08, [type]);
  void sendAlarmSync(List<int> data) => _write(0x09, data);

  /// Jam lewat internet; lewat Bluetooth jam dikirim saat tersambung.
  void sendTime() => viaNet?.call(0x02, _nowBytes());

  /// Ajakan jadi pasangan: 0 mengajak, 1 diajak, 2 batal. Firmware 4.8 ke atas.
  void sendVow(int step, [String name = '']) => _write(0x04, [9, step, ...utf8.encode(name).take(60)]);
  void sendVowDone(String name) => _write(0x04, [10, ...utf8.encode(name).take(60)]);

  /// Suara ke speaker alat, 8 kHz 8-bit.
  int get audioChunk => ((_device?.mtuNow ?? 23) - 3).clamp(20, 240);
  Future<bool> sendAudio(List<int> data) async {
    final c = _audioChar;
    if (c == null || !isConnected) return false;
    try {
      await c.write(data, withoutResponse: true);
      return true;
    } catch (e) {
      debugPrint('[BLE] Suara: $e');
      return false;
    }
  }

  Future<void> setFast(bool on) => _setFast(on);

  // Sync all alarms: list of 6-byte payloads [slot, h, m, mask, tone, enabled]
  Future<void> syncAlarms(List<List<int>> payloads) async {
    for (final p in payloads) {
      await _write(0x09, p);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  void _setState(BleConnectionState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _connSub?.cancel();
    _scanningSub?.cancel();
    _again?.cancel();
    _otaReplies.close();
    super.dispose();
  }
}
