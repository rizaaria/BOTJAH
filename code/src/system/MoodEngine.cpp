#include "MoodEngine.h"

void MoodEngine::force(FaceExpressionType e, uint32_t ms, FaceExpressionType then, uint32_t thenMs) {
    _then = then;
    _thenMs = thenMs;
    _mood = e;
    _until = millis() + ms;
    _forced = true;
}

void MoodEngine::update(uint32_t now, uint32_t idle, uint8_t battery, int hour, FaceExpressionType want) {
    if (_forced) {
        if ((int32_t)(_until - now) > 0) return;
        if (_then != EXPR_COUNT) { force(_then, _thenMs); return; }
        _forced = false;
    }
    const bool night = hour >= 22 || (hour >= 0 && hour < 5);
    if (idle >= SLEEPING_AFTER_MS) _mood = EXPR_SLEEPING;
    else if (idle >= SLEEPY_AFTER_MS || (night && idle >= SLEEPY_AFTER_MS / 3)) _mood = EXPR_SLEEPY;
    else if (battery < 5) _mood = EXPR_SAD;
    else if (battery < 15) _mood = EXPR_HUNGRY;
    else {
        _mood = want == EXPR_COUNT ? EXPR_IDLE : want;
        if ((int32_t)(now - _nextPlay) >= 0) {      // sesekali berekspresi sendiri biar hidup
            static const FaceExpressionType play[] = {EXPR_HAPPY, EXPR_WINK, EXPR_SHY, EXPR_CONFUSED, EXPR_HAPPY};
            force(play[random(5)], 1800);
            _nextPlay = now + random(25000, 60000);
        }
    }
}
