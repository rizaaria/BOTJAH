#ifndef DEVICE_ID_H
#define DEVICE_ID_H
#include <Arduino.h>
#include "config.h"

/// Kode alat = MAC bawaan pabrik ESP32 (sama dengan "MAC:" yang ditampilkan esptool saat upload).
/// Unik dan tetap walau memori dihapus, tetapi BUKAN rahasia: jangan dipakai sebagai kata sandi.
namespace DeviceId {
    inline void mac(uint8_t out[6]) { const uint64_t m = ESP.getEfuseMac(); memcpy(out, &m, 6); }

    /// "A1B2-C3D4-E5F6"
    inline String code() {
        uint8_t m[6]; char b[16];
        mac(m);
        snprintf(b, sizeof(b), "%02X%02X-%02X%02X-%02X%02X", m[0], m[1], m[2], m[3], m[4], m[5]);
        return b;
    }

    /// Nama Bluetooth "BOTJAH-E5F6", supaya beberapa alat bisa dibedakan saat dicari
    inline String bleName() { return String(BLE_DEVICE_NAME "-") + code().substring(10); }

    /// Untuk aplikasi: [1, MAC 6 byte, versi mayor, versi minor]
    inline void info(uint8_t out[9]) {
        out[0] = 1;
        mac(out + 1);
        out[7] = atoi(FIRMWARE_VERSION);
        out[8] = atoi(strchr(FIRMWARE_VERSION, '.') + 1);
    }
}
#endif
