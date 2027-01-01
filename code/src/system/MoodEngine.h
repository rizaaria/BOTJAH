#ifndef MOOD_ENGINE_H
#define MOOD_ENGINE_H
#include <Arduino.h>
#include "config.h"

class MoodEngine {
public:
    void update(uint32_t now, uint32_t idleMs, uint8_t battery, int hour, FaceExpressionType want = EXPR_COUNT);   // hour < 0 = jam belum disetel, want = lapar atau haus
    /// then: ekspresi lanjutan sesudahnya
    void force(FaceExpressionType e, uint32_t ms, FaceExpressionType then = EXPR_COUNT, uint32_t thenMs = 0);
    bool forced() const { return _forced; }
    FaceExpressionType mood() const { return _mood; }
private:
    FaceExpressionType _mood = EXPR_IDLE;
    FaceExpressionType _then = EXPR_COUNT;
    uint32_t _thenMs = 0;
    uint32_t _until = 0, _nextPlay = 25000;
    bool _forced = false;
};
#endif
