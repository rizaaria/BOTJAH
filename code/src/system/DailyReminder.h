#ifndef DAILY_REMINDER_H
#define DAILY_REMINDER_H
#include <Arduino.h>
#include <time.h>
#include "config.h"

/// Pengingat minum atau makan untuk pemilik BOTJAH. Jadwalnya disimpan di alat, jadi tetap mengingatkan walau HP jauh.
class DailyReminder {
public:
    /// key: tempat simpan di flash. sync: byte pertama kiriman aplikasi.
    constexpr DailyReminder(const char* key, uint8_t sync, uint8_t goal) : _key(key), _sync(sync), _goal(goal) {}
    static const uint8_t MAX = 8;
    void begin();
    /// Dari aplikasi: [jenis, aktif, jumlah hari ini, jumlah, jam, menit, jam, menit, ...]
    bool sync(const uint8_t* d, size_t len, const tm& t);
    /// true sekali saat waktunya. Diam bila target hari ini sudah tercapai.
    bool check(const tm& t);
    /// Detik sampai pengingat berikutnya, -1 bila tidak ada.
    int32_t secondsToNext(const tm& t) const;
    void setCount(uint8_t n, const tm& t);
    uint8_t count(const tm& t) const;
private:
    const char* _key;
    uint8_t _sync, _goal;
    struct Data { uint8_t on, count, time[MAX][2]; } _d = {};
    int32_t _lastMinute = -1;
};
#endif
