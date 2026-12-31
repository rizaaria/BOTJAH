#ifndef WATER_REMINDER_H
#define WATER_REMINDER_H
#include <Arduino.h>
#include <time.h>
#include "config.h"

/// Pengingat minum untuk pemilik BOTJAH. Jadwalnya disimpan di alat, jadi tetap mengingatkan walau HP jauh.
class WaterReminder {
public:
    static const uint8_t MAX = 8;
    void begin();
    /// Dari aplikasi: [0x10, aktif, gelas hari ini, jumlah, jam, menit, jam, menit, ...]
    bool sync(const uint8_t* d, size_t len, const tm& t);
    /// true sekali saat waktunya minum. Diam bila target hari ini sudah tercapai.
    bool check(const tm& t);
    /// Detik sampai pengingat berikutnya, -1 bila tidak ada.
    int32_t secondsToNext(const tm& t) const;
    void setGlasses(uint8_t n, const tm& t);
    uint8_t glasses(const tm& t) const;
private:
    struct Data { uint8_t on, count, time[MAX][2]; } _d = {};
    int32_t _lastMinute = -1;
};
#endif
