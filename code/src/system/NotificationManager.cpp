#include "NotificationManager.h"
#include "config.h"

void NotificationManager::push(const String& t, const String& m) {
    _title = t;
    _message = m;
    _start = millis();
    _active = true;
    _pages = 0;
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

bool NotificationManager::append(const uint8_t* d, size_t len) {
    if (!_active || len < 2 || _message.length() + len > NOTIF_MAX) return false;
    _message += " " + clean(d + 1, len - 1);
    _pages = 0;
    _serial++;
    return true;
}

bool NotificationManager::next(uint32_t now) {
    const uint32_t t = max<int32_t>(0, now - _start);
    if (_pages < 2 || t / NOTIF_PAGE_MS % _pages >= _pages - 1u) return false;
    _start -= NOTIF_PAGE_MS - t % NOTIF_PAGE_MS;
    return true;
}

// now bisa sedikit lebih tua dari _start (pesan dibuat di tengah putaran): selisihnya harus bertanda
void NotificationManager::update(uint32_t now) { if (_active && (int32_t)(now - _start) >= (int32_t)duration()) _active = false; }
uint32_t NotificationManager::duration() const {
    if (_pages > 3) return _pages * NOTIF_PAGE_MS;      // panjang: sekali putar
    return max<uint32_t>(NOTIF_DISPLAY_MS, max<uint32_t>(_pages, _message.length() / 20 + 1) * NOTIF_PAGE_MS);
}
uint8_t NotificationManager::page(uint32_t now) const { return max<int32_t>(0, now - _start) / NOTIF_PAGE_MS; }
