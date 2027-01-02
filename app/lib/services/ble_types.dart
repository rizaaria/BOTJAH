import 'dart:convert';

enum BleConnectionState { disconnected, scanning, connecting, connected }

/// BOTJAH lain di sekitar, dari sinyal Bluetooth-nya.
class NearbyBot {
  final String name, id;
  final int rssi;
  const NearbyBot(this.name, this.id, this.rssi);
}

class DeviceStatus {
  final int batteryPercent;
  final int mood;
  const DeviceStatus({required this.batteryPercent, required this.mood});
}

/// Chat AI, lewat karakteristik pasangan: [5], [6, detik bicara], [7]. Firmware 4.5 ke bawah mengabaikannya.
/// Wi-Fi alat, sama dengan WifiState di firmware.
enum WifiState { none, searching, joined, online, badPassword, noMemory, standby }

class WifiNet {
  final String name;
  final int rssi;
  final bool locked;
  const WifiNet(this.name, this.rssi, this.locked);
}

/// Jawaban `...400f`: [1, keadaan, jumlah tersimpan, sinyal, kunci 32, nama].
class WifiInfo {
  final WifiState state;
  final int saved, rssi;
  final List<int> key;
  final String name;
  const WifiInfo(this.state, this.saved, this.rssi, this.key, this.name);
  static WifiInfo? parse(List<int> d) => d.length < 36 || d[0] != 1 || d[1] >= WifiState.values.length ? null : WifiInfo(WifiState.values[d[1]], d[2], -d[3], d.sublist(4, 36), utf8.decode(d.sublist(36), allowMalformed: true));
}

const aiThinking = 5, aiAnswer = 6, aiFailed = 7;
