#ifndef MOOD_ENGINE_H
#define MOOD_ENGINE_H
#include <Arduino.h>
#include "config.h"

class MoodEngine {
public:
    void update(uint32_t now, uint32_t idleMs, uint8_t battery, int hour);   // hour < 0 = jam belum disetel
    void force(FaceExpressionType e, uint32_t ms);
    bool forced() const { return _forced; }
    FaceExpressionType mood() const { return _mood; }
private:
    FaceExpressionType _mood = EXPR_IDLE;
    uint32_t _until = 0, _nextPlay = 25000;
    bool _forced = false;
};
#endif
