#ifndef ALARM_MANAGER_H
#define ALARM_MANAGER_H
#include <Arduino.h>
#include <time.h>
#include "config.h"

struct AlarmEntry {
    uint8_t hour, minute;
    uint8_t dayMask;    // bit 0 = Minggu ... 6 = Sabtu; 0 = setiap hari
    uint8_t tone;       // 0-2
    bool enabled;
};

class AlarmManager {
public:
    void begin();
    /// Slot yang harus berbunyi sekarang, atau -1. Tiap menit hanya sekali per slot.
    int8_t check(const tm& t);
    /// Detik sampai alarm berikutnya, -1 bila tidak ada.
    int32_t secondsToNext(const tm& t) const;
    /// [slot, jam, menit, dayMask, nada, aktif] dari aplikasi
    bool syncFromData(const uint8_t* d, size_t len);
    const AlarmEntry& get(uint8_t slot) const { return _alarms[slot]; }
private:
    bool rings(const AlarmEntry& a, int weekday) const { return a.enabled && (!a.dayMask || a.dayMask & (1 << weekday)); }
    AlarmEntry _alarms[MAX_ALARMS] = {};
    int32_t _lastMinute = -1;
    uint8_t _done = 0;
};
#endif
