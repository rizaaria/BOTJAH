#ifndef POWER_MANAGER_H
#define POWER_MANAGER_H
#include <Arduino.h>

/// Deep sleep ESP32-C3: bangun lewat sentuhan telinga (GPIO0-5) atau waktu alarm.
/// ESP32-C3 tidak punya ext0/ext1, jadi memakai wake GPIO.
namespace Power {
    /// secondsToAlarm < 0 = tidak ada alarm. Tidak pernah kembali.
    void deepSleep(int32_t secondsToAlarm);
    bool wokeByTimer();
    bool wokeFromSleep();
    /// Lama tidur sebelum alarm: bangun lebih awal karena jam internal bisa meleset.
    uint32_t sleepSeconds(int32_t secondsToAlarm);
}
#endif
