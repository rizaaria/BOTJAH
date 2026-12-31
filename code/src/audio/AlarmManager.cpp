#include "AlarmManager.h"
#include <Preferences.h>

void AlarmManager::begin() {
    Preferences p;
    p.begin("alarms", false);
    if (p.getBytesLength("data") == sizeof(_alarms)) p.getBytes("data", _alarms, sizeof(_alarms));
    else _alarms[0] = {6, 30, 0b0111110, 0, true};   // Senin-Jumat 06:30, sama dengan aplikasi
    p.end();
}

int8_t AlarmManager::check(const tm& t) {
    const int32_t minute = t.tm_yday * 1440 + t.tm_hour * 60 + t.tm_min;
    if (minute != _lastMinute) { _lastMinute = minute; _done = 0; }
    for (uint8_t i = 0; i < MAX_ALARMS; i++) {
        const AlarmEntry& a = _alarms[i];
        if (a.hour != t.tm_hour || a.minute != t.tm_min || _done & (1 << i) || !rings(a, t.tm_wday)) continue;
        _done |= 1 << i;
        return i;
    }
    return -1;
}

int32_t AlarmManager::secondsToNext(const tm& t) const {
    int32_t best = -1;
    for (const AlarmEntry& a : _alarms)
        for (int d = 0; d <= 7; d++) {
            const int32_t s = d * 86400 + (a.hour - t.tm_hour) * 3600 + (a.minute - t.tm_min) * 60 - t.tm_sec;
            if (s <= 0 || !rings(a, (t.tm_wday + d) % 7)) continue;
            if (best < 0 || s < best) best = s;
            break;
        }
    return best;
}

bool AlarmManager::syncFromData(const uint8_t* d, size_t len) {
    if (len < 6 || d[0] >= MAX_ALARMS || d[1] > 23 || d[2] > 59) return false;
    const AlarmEntry a = {d[1], d[2], (uint8_t)(d[3] & 0x7F), (uint8_t)min<int>(d[4], 2), d[5] != 0};
    AlarmEntry& o = _alarms[d[0]];
    if (!memcmp(&a, &o, sizeof(a))) return true;     // tidak berubah: hemat umur flash
    o = a;
    Preferences p;
    p.begin("alarms", false);
    p.putBytes("data", _alarms, sizeof(_alarms));
    p.end();
    return true;
}
