#ifndef SCREENS_H
#define SCREENS_H
#include "DisplayManager.h"
#include "../audio/AlarmManager.h"
#include "../system/MenuSystem.h"
#include "../system/NotificationManager.h"

/// Layar selain wajah, disusun di tengah supaya tidak terpotong tepi LCD bulat.
namespace Screens {
    void clock(LGFX_Sprite& c, const tm& t, bool valid);
    void alarms(LGFX_Sprite& c, const AlarmManager& a);
    void status(LGFX_Sprite& c, uint8_t battery, bool present, float volt, bool ble, bool connected, bool muted, uint8_t volume, const char* link = nullptr);
    void menu(LGFX_Sprite& c, MenuItem i, const char* value);
    void ringing(LGFX_Sprite& c, const AlarmEntry& a, bool blink);
    void popup(LGFX_Sprite& c, const NotificationManager& n, uint32_t now);
    void pairing(LGFX_Sprite& c, uint32_t code);
    void vow(LGFX_Sprite& c, const char* name, bool asked, float progress);
    void voice(LGFX_Sprite& c, const char* name);
    void ask(LGFX_Sprite& c, const char* title);         // Wi-Fi bermasalah: pindah ke Bluetooth?
    void switching(LGFX_Sprite& c, bool wifi);
    void updating(LGFX_Sprite& c, uint8_t percent);
}
#endif
