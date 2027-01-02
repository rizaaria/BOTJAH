// Dipakai saat tidak ada Bluetooth (web). Aplikasi tetap jalan lewat BOTJAH virtual.
import 'aman.dart';
import 'package:flutter/foundation.dart';
import 'ble_types.dart';

export 'ble_types.dart';

class StubRemoteId {
  final String str;
  const StubRemoteId(this.str);
}

class StubDevice {
  final String platformName;
  final StubRemoteId remoteId;
  const StubDevice(this.platformName, this.remoteId);
}

class ScanResult {
  final StubDevice device;
  const ScanResult(this.device);
}

class BleService extends ChangeNotifier with Aman {
  static const supported = false;
  final BleConnectionState state = BleConnectionState.disconnected;
  bool get isConnected => false;
  String? get lastError => null;
  bool get pairing => false;
  bool get needsCode => false;
  void enterCode() {}
  final List<ScanResult> scanResults = const [];
  StubDevice? get connectedDevice => null;
  void Function(DeviceStatus)? onStatusUpdate;
  void Function(List<int>)? onDeviceEvent;
  void Function(List<int>)? onVoiceData;
  void Function(List<int>)? onLook;
  void Function(List<int>)? onInfo;
  void keep(String mac) {}
  void retry() {}
  Future<bool> sendLook(List<int> look) async => false;

  bool get canUpdate => false;
  Future<void> updateFirmware(Uint8List package, void Function(double) onProgress) async {}

  Future<void> startScan() async {}
  void stopScan() {}
  Future<List<NearbyBot>> scanNearby() async => const [];
  Future<void> connectToDevice(ScanResult result) async {}
  void disconnect() {}
  void sendCoupleAction(int type, [String from = '']) {}
  void sendAi(int step, int seconds, [int mood = 1]) {}
  bool Function(int kind, List<int> data)? viaNet;
  void Function(List<int>)? onWifi;
  bool get hasWifi => false;
  Future<void> readWifi() async {}
  Future<bool> sendWifi(List<int> d) async => false;
  void sendTime() {}
  void sendVow(int step, [String name = '']) {}
  void sendVowDone(String name) {}
  int get audioChunk => 20;
  Future<bool> sendAudio(List<int> data) async => false;
  Future<void> setFast(bool on) async {}
  void sendDrink(int glasses) {}
  void sendEat(int meals) {}
  void sendNeeds(int? hungry, int? thirsty) {}
  void sendLanguage(bool english) {}
  Future<void> sendWater(List<int> payload) async {}
  void sendWalkieCommand(int cmd, [String from = '']) {}
  void sendNotification(String title, String message, {bool long = false}) {}
  void sendSettings({int? brightness, int? volume}) {}
  Future<void> syncAlarms(List<List<int>> payloads) async {}
}
