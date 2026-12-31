#include "EarInput.h"

void EarInput::begin() {
    pinMode(PIN_TOUCH_LEFT, INPUT_PULLDOWN);
    pinMode(PIN_TOUCH_RIGHT, INPUT_PULLDOWN);
}

void EarInput::update() {
    process(millis(), digitalRead(PIN_TOUCH_LEFT), digitalRead(PIN_TOUCH_RIGHT));
}

void EarInput::process(uint32_t now, bool left, bool right) {
    const uint8_t raw = (left ? LEFT : 0) | (right ? RIGHT : 0);
    if (raw != _raw) { _raw = raw; _rawSince = now; }
    if (_raw != _pressed && now - _rawSince >= EAR_DEBOUNCE_MS) {
        if (!_held && (_raw & ~_pressed)) _pressedSince = now;   // telinga baru disentuh: hitung tahan dari awal
        _pressed = _raw;
        _seen |= _pressed;
        if (!_pressed) _releasedAt = now;
    }

    if (_pressed) {
        if (!_held && now - _pressedSince >= EAR_HOLD_MS) {
            _held = _pressed;
            emit(EAR_HOLD_LEFT, _held);
        }
    } else if (_held) {
        const uint8_t h = _held;
        _held = _seen = 0;
        emit(EAR_RELEASE_LEFT, h);
    } else if (_seen && now - _releasedAt >= EAR_BOTH_WINDOW_MS) {
        const uint8_t s = _seen;
        _seen = 0;
        emit(EAR_CLICK_LEFT, s);
    }
}

// Urutan di EarAction: RIGHT, LEFT, BOTH
void EarInput::emit(EarAction left, uint8_t mask) {
    if (_cb) _cb((EarAction)(mask == BOTH ? left + 1 : mask == LEFT ? left : left - 1));
}
