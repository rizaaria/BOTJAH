#ifndef EAR_INPUT_H
#define EAR_INPUT_H
#include <Arduino.h>
#include "config.h"

typedef void (*EarCallback)(EarAction action);

/// Dua sensor sentuh TTP223 di telinga: ketuk, tahan, dan keduanya bersamaan.
class EarInput {
public:
    void begin();
    void update();
    void process(uint32_t now, bool left, bool right);   // dipisah agar bisa diuji tanpa alat
    void setCallback(EarCallback cb) { _cb = cb; }
private:
    enum : uint8_t { LEFT = 1, RIGHT = 2, BOTH = 3 };
    void emit(EarAction left, uint8_t mask);
    EarCallback _cb = nullptr;
    uint8_t _raw = 0, _pressed = 0, _seen = 0, _held = 0;
    uint32_t _rawSince = 0, _pressedSince = 0, _releasedAt = 0;
};
#endif
