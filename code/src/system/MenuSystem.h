#ifndef MENU_SYSTEM_H
#define MENU_SYSTEM_H
#include <stdint.h>

enum MenuItem : uint8_t { MENU_BRIGHTNESS = 0, MENU_VOLUME, MENU_BLE, MENU_MUTE, MENU_ABOUT, MENU_COUNT };   // sama dengan aplikasi

class MenuSystem {
public:
    void reset() { _i = 0; }
    void next() { _i = (_i + 1) % MENU_COUNT; }
    void prev() { _i = (_i + MENU_COUNT - 1) % MENU_COUNT; }
    MenuItem selected() const { return (MenuItem)_i; }
    static const char* label(int i) {
        static const char* L[MENU_COUNT] = {"Kecerahan", "Volume", "Bluetooth", "Senyap", "Tentang"};
        return L[(i + MENU_COUNT) % MENU_COUNT];
    }
private:
    uint8_t _i = 0;
};
#endif
