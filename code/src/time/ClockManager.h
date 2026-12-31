#ifndef CLOCK_MANAGER_H
#define CLOCK_MANAGER_H
#include <Arduino.h>
#include <time.h>

/// Jam internal ESP32 (pengganti DS1307). Disetel aplikasi tiap terhubung, tetap jalan saat
/// deep sleep, hilang bila saklar dimatikan.
class ClockManager {
public:
    void update();
    bool valid() const { return _t.tm_year >= 124; }   // sudah pernah disetel (>= 2024)
    const tm& now() const { return _t; }
    /// Payload aplikasi: [tahun hi, lo, bulan, tanggal, jam, menit, detik, hari]
    bool setFromApp(const uint8_t* d, size_t len);
private:
    tm _t = {};
};
#endif
