#include "ClockManager.h"
#include <sys/time.h>

// Waktu lokal disimpan apa adanya (zona waktu tidak dipakai).
void ClockManager::update() {
    const time_t t = ::time(nullptr);
    gmtime_r(&t, &_t);
}

bool ClockManager::setFromApp(const uint8_t* d, size_t len) {
    if (len < 7 || d[2] < 1 || d[2] > 12 || d[3] < 1 || d[3] > 31 || d[4] > 23 || d[5] > 59 || d[6] > 59) return false;
    tm t = {};
    t.tm_year = (d[0] << 8 | d[1]) - 1900;
    if (t.tm_year < 124 || t.tm_year > 199) return false;
    t.tm_mon = d[2] - 1; t.tm_mday = d[3]; t.tm_hour = d[4]; t.tm_min = d[5]; t.tm_sec = d[6];
    const timeval tv = {mktime(&t), 0};     // TZ kosong = UTC
    settimeofday(&tv, nullptr);
    update();
    return true;
}
