// Conditional export:
// dart.library.io tersedia di native/mobile → pakai mobile BLE asli
// Default (web) → pakai stub no-op
export 'ble_service_stub.dart'
    if (dart.library.io) 'ble_service_mobile.dart';
