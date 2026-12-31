#ifndef SHAKE_SENSOR_H
#define SHAKE_SENSOR_H
#include <Arduino.h>

/// Sensor getar SW-18010P: per di dalamnya menyentuh kaki berkali-kali saat digoyang.
class ShakeSensor {
public:
    void begin();
    bool shaken();          // true sekali per goyangan
    void ignore();          // buang hitungan (mis. saat speaker berbunyi)
private:
    uint32_t _windowStart = 0;
};
#endif
