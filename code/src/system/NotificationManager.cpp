#include "NotificationManager.h"
#include "config.h"

void NotificationManager::push(const String& t, const String& m) {
    _title = t;
    _message = m;
    _start = millis();
    _active = true;
    _serial++;
}

String NotificationManager::clean(const uint8_t* d, size_t n) {
    String s;
    for (size_t i = 0; i < n; i++) {
        const char c = d[i] == '\n' || d[i] == '\t' ? ' ' : (char)d[i];
        if (c >= 32 && c < 127 && !(c == ' ' && (!s.length() || s.endsWith(" ")))) s += c;
    }
    s.trim();
    return s;
}

bool NotificationManager::pushFromApp(const uint8_t* d, size_t len) {
    if (!len || (size_t)d[0] + 1 > len) return false;
    String m = clean(d + 1 + d[0], len - 1 - d[0]);
    push(clean(d + 1, d[0]), m.length() ? m : String("(emoji)"));
    return true;
}

void NotificationManager::update(uint32_t now) { if (_active && now - _start >= duration()) _active = false; }
uint32_t NotificationManager::duration() const { return max<uint32_t>(NOTIF_DISPLAY_MS, (_message.length() / 20 + 1) * NOTIF_PAGE_MS); }
uint8_t NotificationManager::page(uint32_t now) const { return (now - _start) / NOTIF_PAGE_MS; }
