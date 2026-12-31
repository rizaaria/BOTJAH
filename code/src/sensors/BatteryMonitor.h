#ifndef BATTERY_MONITOR_H
#define BATTERY_MONITOR_H
#include <Arduino.h>

class BatteryMonitor {
public:
    void begin();
    void update();
    static uint8_t percentFor(float volt);
    float voltage() const { return _volt; }
    uint8_t percent() const { return _percent; }
    bool present() const { return _present; }
    bool critical() const { return _present && _low >= 3; }   // 3 bacaan berturut-turut
private:
    float _volt = 0;
    uint8_t _percent = 100, _low = 0;
    bool _present = false;
};
#endif
