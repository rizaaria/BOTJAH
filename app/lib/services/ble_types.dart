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
