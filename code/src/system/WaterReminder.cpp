#include "WaterReminder.h"
#include <Preferences.h>

// Bertahan selama deep sleep, supaya tidak mengingatkan lagi sesudah target tercapai
RTC_DATA_ATTR static int32_t s_day = -1;
RTC_DATA_ATTR static uint8_t s_glasses = 0;

static int32_t dayOf(const tm& t) { return t.tm_year * 366 + t.tm_yday; }

void WaterReminder::begin() {
    Preferences p;
    p.begin("minum", false);
    if (p.getBytesLength("data") == sizeof(_d)) p.getBytes("data", &_d, sizeof(_d));
    p.end();
}

void WaterReminder::setGlasses(uint8_t n, const tm& t) { s_day = dayOf(t); s_glasses = n; }
uint8_t WaterReminder::glasses(const tm& t) const { return s_day == dayOf(t) ? s_glasses : 0; }

bool WaterReminder::sync(const uint8_t* d, size_t len, const tm& t) {
    if (len < 4 || d[0] != WATER_SYNC || d[3] > MAX || len < 4u + d[3] * 2) return false;
    Data n = {};
    n.on = d[1] != 0;
    n.count = d[3];
    for (int i = 0; i < n.count; i++) {
        n.time[i][0] = d[4 + i * 2];
        n.time[i][1] = d[5 + i * 2];
        if (n.time[i][0] > 23 || n.time[i][1] > 59) return false;
    }
    setGlasses(d[2], t);
    if (!memcmp(&n, &_d, sizeof(n))) return true;       // tidak berubah: hemat umur flash
    _d = n;
    Preferences p;
    p.begin("minum", false);
    p.putBytes("data", &_d, sizeof(_d));
    p.end();
    return true;
}

bool WaterReminder::check(const tm& t) {
    const int32_t minute = dayOf(t) * 1440 + t.tm_hour * 60 + t.tm_min;
    if (minute == _lastMinute) return false;
    _lastMinute = minute;
    if (!_d.on || glasses(t) >= WATER_GOAL) return false;
    for (int i = 0; i < _d.count; i++) if (_d.time[i][0] == t.tm_hour && _d.time[i][1] == t.tm_min) return true;
    return false;
}

int32_t WaterReminder::secondsToNext(const tm& t) const {
    int32_t best = -1;
    const bool full = glasses(t) >= WATER_GOAL;
    for (int i = 0; _d.on && i < _d.count; i++) {
        int32_t s = (_d.time[i][0] - t.tm_hour) * 3600 + (_d.time[i][1] - t.tm_min) * 60 - t.tm_sec;
        if (s <= 0 || full) s += 86400;
        if (best < 0 || s < best) best = s;
    }
    return best;
}
