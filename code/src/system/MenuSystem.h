#ifndef MENU_SYSTEM_H
#define MENU_SYSTEM_H
#include <stdint.h>
#include "Lang.h"

enum MenuItem : uint8_t { MENU_BRIGHTNESS = 0, MENU_VOLUME, MENU_LINK, MENU_PHONES, MENU_MUTE, MENU_ABOUT, MENU_COUNT };   // sama dengan aplikasi

class MenuSystem {
public:
    void reset() { _i = 0; _sure = false; }
    void next() { _i = (_i + 1) % MENU_COUNT; _sure = false; }
    void prev() { _i = (_i + MENU_COUNT - 1) % MENU_COUNT; _sure = false; }
    MenuItem selected() const { return (MenuItem)_i; }
    /// Pilihan yang tidak bisa dibatalkan butuh dua kali pilih: false = baru ditanya
    bool confirm() { const bool y = _sure; _sure = !y; return y; }
    bool asking() const { return _sure; }
    static const char* label(int i) {
        static const char* L[MENU_COUNT] = {"Kecerahan", "Volume", "Koneksi", "Lupakan HP", "Senyap", "Tentang"};
        static const char* E[MENU_COUNT] = {"Brightness", "Volume", "Connection", "Forget phone", "Mute", "About"};
        return (g_english ? E : L)[(i + MENU_COUNT) % MENU_COUNT];
    }
private:
    uint8_t _i = 0;
    bool _sure = false;
};
#endif
