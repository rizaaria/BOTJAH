#include "BatteryMonitor.h"
#include "config.h"

void BatteryMonitor::begin() {
    analogSetPinAttenuation(PIN_BATT_ADC, ADC_11db);
    update();
}

void BatteryMonitor::update() {
    uint32_t mv = 0;
    for (int i = 0; i < 16; i++) mv += analogReadMilliVolts(PIN_BATT_ADC);
    const float v = mv / 16000.0f * BATT_DIVIDER;
    if (v < BATT_V_PRESENT) {          // pembagi tegangan belum dipasang: jangan dianggap baterai habis
        _present = false;
        _percent = 100;
        _volt = _low = 0;
        return;
    }
    _volt = _present ? _volt * .7f + v * .3f : v;
    _present = true;
    _percent = percentFor(_volt);
    _low = _volt < BATT_V_EMPTY ? min(_low + 1, 10) : 0;
}

// Kurva buang muatan LiPo, bukan garis lurus
uint8_t BatteryMonitor::percentFor(float v) {
    static const struct { float v; uint8_t p; } T[] = {
        {BATT_V_EMPTY, 0}, {3.50f, 7}, {3.61f, 15}, {3.69f, 25}, {3.75f, 38}, {3.80f, 50},
        {3.87f, 62}, {3.95f, 75}, {4.05f, 88}, {BATT_V_FULL, 100}};
    if (v <= T[0].v) return 0;
    for (size_t i = 1; i < sizeof(T) / sizeof(T[0]); i++)
        if (v < T[i].v) return T[i - 1].p + (v - T[i - 1].v) / (T[i].v - T[i - 1].v) * (T[i].p - T[i - 1].p);
    return 100;
}
