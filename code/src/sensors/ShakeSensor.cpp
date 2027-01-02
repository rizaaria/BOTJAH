#include "ShakeSensor.h"
#include "config.h"
#include "system/Board.h"

static volatile uint32_t s_pulses = 0, s_last = 0;
static void IRAM_ATTR onPulse() {
    const uint32_t t = micros();
    if (t - s_last > 2000) { s_pulses = s_pulses + 1; s_last = t; }
}

void ShakeSensor::begin() {
    pinMode(PIN_SHAKE, INPUT_PULLUP);
    attachInterrupt(digitalPinToInterrupt(PIN_SHAKE), onPulse, FALLING);
}

void ShakeSensor::ignore() { s_pulses = 0; _windowStart = millis(); }

bool ShakeSensor::shaken() {
    if (s_pulses >= board.shake) { ignore(); return true; }
    if (millis() - _windowStart > SHAKE_WINDOW_MS) ignore();
    return false;
}
