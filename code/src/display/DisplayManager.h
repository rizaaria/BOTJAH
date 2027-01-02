#ifndef DISPLAY_MANAGER_H
#define DISPLAY_MANAGER_H
#include <Arduino.h>
#define LGFX_USE_V1
#include <LovyanGFX.hpp>
#include "config.h"

class BotjahLcd : public lgfx::LGFX_Device {
public:
    BotjahLcd();
    void apply();        // jenis modul LCD, lihat Board.h
private:
    lgfx::Panel_GC9A01 _panel;
    lgfx::Bus_SPI _bus;
    lgfx::Light_PWM _light;
};

/// Semua digambar ke kanvas 240x240 di RAM, lalu dikirim sekaligus agar tidak berkedip.
class DisplayManager {
public:
    DisplayManager();
    bool begin();
    LGFX_Sprite& canvas() { return _canvas; }
    void push();
    void setBrightness(uint8_t percent);   // 0-100, 0 = layar mati
    uint8_t brightness() const { return _percent; }
    void sleep();                          // sebelum deep sleep
private:
    BotjahLcd _lcd;
    LGFX_Sprite _canvas;
    uint8_t _percent = 100;
};
#endif
