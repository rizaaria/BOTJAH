#include "Screens.h"
#include "../system/DeviceId.h"
#include "../system/Lang.h"
#include "FaceEngine.h"

static void text(LGFX_Sprite& c, const char* s, int y, const lgfx::IFont* f, uint16_t color) {
    c.setFont(f);
    c.setTextColor(color);
    c.setTextDatum(textdatum_t::middle_center);
    c.drawString(s, 120, y);
}

/// Potong teks sampai muat, akhiri dengan "..."
static String fit(LGFX_Sprite& c, String s, int width, const lgfx::IFont* f) {
    c.setFont(f);
    if (c.textWidth(s.c_str()) <= width) return s;
    while (s.length() && c.textWidth((s + "...").c_str()) > width) s.remove(s.length() - 1);
    s.trim();
    return s + "...";
}

void Screens::clock(LGFX_Sprite& c, const tm& t, bool valid) {
    static const char* hari[] = {"Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"};
    static const char* english[] = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"};
    const char** days = g_english ? english : hari;
    char b[24] = "--:--";
    if (valid) snprintf(b, sizeof(b), "%02d:%02d", t.tm_hour, t.tm_min);
    text(c, valid ? days[t.tm_wday] : TR("Jam", "Clock"), 62, &fonts::FreeSansBold12pt7b, COLOR_PINK);
    text(c, b, 118, &fonts::DejaVu56, COLOR_TEXT);
    if (valid) snprintf(b, sizeof(b), "%d/%d/%d", t.tm_mday, t.tm_mon + 1, t.tm_year + 1900);
    else strcpy(b, TR("Hubungkan ke aplikasi", "Connect to the app"));
    text(c, b, 174, &fonts::FreeSans9pt7b, COLOR_MUTED);
    if (valid) {    // detik berjalan di tepi layar
        const float a = t.tm_sec * 6.0f;
        if (a > 0) c.fillArc(120, 120, 114, 118, 270, 270 + a, COLOR_PINK);
    }
}

void Screens::alarms(LGFX_Sprite& c, const AlarmManager& m) {
    int n = 0;
    for (int i = 0; i < MAX_ALARMS; i++) if (m.get(i).enabled) n++;
    text(c, "Alarm", 40, &fonts::FreeSansBold12pt7b, COLOR_YELLOW);
    if (!n) { text(c, TR("Belum ada", "None yet"), 120, &fonts::FreeSans12pt7b, COLOR_MUTED); return; }
    const int step = n > 4 ? 30 : 34;
    int y = 128 - (n - 1) * step / 2;
    for (int i = 0; i < MAX_ALARMS; i++) {
        const AlarmEntry& a = m.get(i);
        if (!a.enabled) continue;
        char b[8];
        snprintf(b, sizeof(b), "%02d:%02d", a.hour, a.minute);
        c.setFont(&fonts::FreeSansBold18pt7b);
        c.setTextColor(COLOR_TEXT);
        c.setTextDatum(textdatum_t::middle_center);
        c.drawString(b, 88, y);
        for (int d = 0; d < 7; d++) {                       // titik hari, mulai Senin
            const bool on = !a.dayMask || a.dayMask & (1 << ((d + 1) % 7));
            c.fillSmoothCircle(145 + d * 9, y, on ? 3 : 2, on ? COLOR_PINK : COLOR_OFF);
        }
        y += step;
    }
}

void Screens::status(LGFX_Sprite& c, uint8_t p, bool present, float volt, bool ble, bool connected, bool muted, uint8_t volume, const char* link) {
    char b[32];
    const uint16_t col = p < 15 ? COLOR_RED : COLOR_GREEN;
    if (present) c.fillArc(120, 120, 110, 117, 270, 270 + p * 3.6f, col);
    snprintf(b, sizeof(b), "%d%%", p);
    text(c, present ? b : "USB", 82, &fonts::FreeSansBold24pt7b, col);
    if (present) snprintf(b, sizeof(b), TR("Baterai %.2f V", "Battery %.2f V"), volt); else strcpy(b, TR("Baterai tidak terbaca", "No battery reading"));
    text(c, b, 116, &fonts::FreeSans9pt7b, COLOR_MUTED);
    text(c, link ? link : connected ? TR("HP terhubung", "Phone connected") : ble ? TR("Menunggu HP", "Waiting for phone") : TR("Bluetooth mati", "Bluetooth off"), 144, &fonts::FreeSans9pt7b, COLOR_TEXT);
    snprintf(b, sizeof(b), "Volume %d%%", volume);
    text(c, muted ? TR("Senyap", "Muted") : b, 166, &fonts::FreeSans9pt7b, COLOR_TEXT);
    text(c, "BOTJAH " FIRMWARE_VERSION, 188, &fonts::FreeSans9pt7b, COLOR_OFF);
    text(c, DeviceId::code().c_str(), 209, &fonts::DejaVu12, COLOR_MUTED);
}

void Screens::menu(LGFX_Sprite& c, MenuItem i, const char* value) {
    text(c, MenuSystem::label(i - 1), 52, &fonts::FreeSans9pt7b, COLOR_MUTED);
    c.fillSmoothRoundRect(32, 80, 176, 80, 22, COLOR_YELLOW);
    text(c, MenuSystem::label(i), 108, &fonts::FreeSansBold12pt7b, 0x18A0);
    text(c, value, 138, &fonts::FreeSans9pt7b, 0x49E0);
    text(c, MenuSystem::label(i + 1), 188, &fonts::FreeSans9pt7b, COLOR_MUTED);
}

void Screens::ringing(LGFX_Sprite& c, const AlarmEntry& a, bool blink) {
    char b[8];
    snprintf(b, sizeof(b), "%02d:%02d", a.hour, a.minute);
    c.fillArc(120, 120, 110, 119, 0, 360, blink ? COLOR_RED : COLOR_PINK_DARK);
    // lonceng
    const int x = 120 + (blink ? 3 : -3);
    c.fillSmoothCircle(x, 50, 14, COLOR_YELLOW);
    c.fillRect(x - 14, 50, 29, 16, COLOR_YELLOW);
    c.fillSmoothRoundRect(x - 19, 64, 39, 6, 3, COLOR_YELLOW);
    c.fillSmoothCircle(x, 75, 4, COLOR_YELLOW);
    text(c, b, 122, &fonts::DejaVu56, COLOR_TEXT);
    text(c, TR("Sentuh telinga", "Touch an ear"), 172, &fonts::FreeSans9pt7b, COLOR_MUTED);
}

void Screens::popup(LGFX_Sprite& c, const NotificationManager& n, uint32_t now) {
    const lgfx::IFont *ft = &fonts::FreeSans9pt7b, *fm = &fonts::FreeSansBold9pt7b;
    const int width = 156;
    // Pecah pesan menjadi baris-baris selebar kotak
    c.setFont(fm);
    static String line[56];
    String rest = n.message();
    int lines = 0;
    while (rest.length() && lines < 56) {
        int cut = rest.length();
        if (c.textWidth(rest.c_str()) > width) {
            cut = 1;
            while (cut < (int)rest.length() && c.textWidth(rest.substring(0, cut + 1).c_str()) <= width) cut++;
            const int space = rest.lastIndexOf(' ', cut);
            if (space > 0) cut = space;             // kata yang sangat panjang dipotong paksa
        }
        line[lines++] = rest.substring(0, cut);
        rest = rest.substring(cut);
        rest.trim();
    }
    const int pages = max(1, (lines + 1) / 2), p = n.page(now) % pages;
    n.setPages(pages);
    const String a = line[p * 2], b = p * 2 + 1 < lines ? line[p * 2 + 1] : String();
    const int h = lines > 1 ? 74 : 54, y = 212 - h;
    c.fillSmoothRoundRect(29, y - 3, 182, h + 6, 25, COLOR_BG);
    c.fillSmoothRoundRect(32, y, 176, h, 22, COLOR_PINK);
    text(c, fit(c, n.title(), 144, ft).c_str(), y + 15, ft, COLOR_PINK_DARK);
    text(c, a.c_str(), y + 36, fm, COLOR_BG);
    text(c, b.c_str(), y + 55, fm, COLOR_BG);
    if (pages > 8) { char k[8]; snprintf(k, sizeof(k), "%d/%d", p + 1, pages); text(c, k, 223, &fonts::DejaVu12, COLOR_MUTED); return; }
    for (int i = 0; pages > 1 && i < pages; i++) c.fillSmoothCircle(120 + (i * 2 - pages + 1) * 5, 220, 2, i == p ? COLOR_PINK : COLOR_OFF);
}

void Screens::pairing(LGFX_Sprite& c, uint32_t code) {
    char b[12];
    snprintf(b, sizeof(b), "%03u %03u", (unsigned)(code / 1000), (unsigned)(code % 1000));
    c.fillArc(120, 120, 110, 117, 0, 360, COLOR_PINK_DARK);
    text(c, TR("Kode HP", "Phone code"), 66, &fonts::FreeSansBold12pt7b, COLOR_PINK);
    text(c, b, 118, &fonts::FreeSansBold24pt7b, COLOR_TEXT);
    text(c, TR("Ketik di HP-mu", "Type it on your phone"), 160, &fonts::FreeSans9pt7b, COLOR_MUTED);
    text(c, TR("Sentuh = batal", "Touch = cancel"), 184, &fonts::FreeSans9pt7b, COLOR_OFF);
}

/// Janji dua telinga: dua busur naik dari bawah dan bertemu di atas, dua hati mendekat lalu menyatu.
void Screens::vow(LGFX_Sprite& c, const char* name, bool asked, float p) {
    const lgfx::IFont* f = &fonts::FreeSansBold12pt7b;
    c.fillArc(120, 120, 109, 117, 0, 360, COLOR_PINK_DARK);
    if (p > 0) { c.fillArc(120, 120, 109, 117, 450 - 180 * p, 450, COLOR_PINK); c.fillArc(120, 120, 109, 117, 90, 90 + 180 * p, COLOR_PINK); }
    if (p < 1) { const int d = 12 + 34 * (1 - p); heart(c, 120 - d, 62, 8, COLOR_PINK); heart(c, 120 + d, 62, 8, COLOR_RED); }
    else heart(c, 120, 56, 15, COLOR_RED);
    text(c, fit(c, name, 176, f).c_str(), 114, f, COLOR_TEXT);
    text(c, asked ? TR("ingin jadi pasanganmu", "wants to be yours") : TR("jadi pasanganku?", "will you be mine?"), 139, &fonts::FreeSans9pt7b, COLOR_PINK);
    text(c, p > 0 ? TR("Tahan terus...", "Keep holding...") : TR("Tahan dua telinga", "Hold both ears"), 176, &fonts::FreeSansBold9pt7b, COLOR_YELLOW);
    if (p <= 0) text(c, TR("Ketuk = nanti", "Tap = later"), 198, &fonts::FreeSans9pt7b, COLOR_OFF);
}

void Screens::voice(LGFX_Sprite& c, const char* name) {
    const lgfx::IFont* f = &fonts::FreeSansBold12pt7b;
    c.fillArc(120, 120, 109, 117, 0, 360, COLOR_PINK_DARK);
    const int h[] = {14, 30, 44, 22, 38, 18, 10};
    for (int i = 0; i < 7; i++) c.fillSmoothRoundRect(82 + i * 12, 64 - h[i] / 2, 6, h[i], 3, COLOR_GREEN);
    text(c, fit(c, name, 176, f).c_str(), 110, f, COLOR_TEXT);
    text(c, TR("mengirim suara", "sent a voice message"), 134, &fonts::FreeSans9pt7b, COLOR_PINK);
    text(c, TR("Ketuk kanan = putar", "Tap right = play"), 170, &fonts::FreeSansBold9pt7b, COLOR_YELLOW);
    text(c, TR("Ketuk kiri = nanti", "Tap left = later"), 193, &fonts::FreeSans9pt7b, COLOR_OFF);
}

static void wifiIcon(LGFX_Sprite& c, int y, uint16_t col) {
    c.fillSmoothCircle(120, y, 4, col);
    for (int r = 13; r <= 31; r += 9) c.fillArc(120, y, r, r + 3, 225, 315, col);
}

void Screens::ask(LGFX_Sprite& c, const char* title) {
    c.fillArc(120, 120, 109, 117, 0, 360, COLOR_PINK_DARK);
    wifiIcon(c, 76, COLOR_MUTED);
    for (int i = -2; i <= 2; i++) c.drawLine(98 + i, 44, 142 + i, 84, COLOR_RED);
    text(c, title, 112, &fonts::FreeSansBold9pt7b, COLOR_TEXT);
    text(c, TR("Ketuk dua telinga:", "Tap both ears:"), 144, &fonts::FreeSansBold9pt7b, COLOR_YELLOW);
    text(c, TR("pakai Bluetooth", "use Bluetooth"), 165, &fonts::FreeSans9pt7b, COLOR_YELLOW);
    text(c, TR("Ketuk satu = nanti", "Tap one = later"), 194, &fonts::FreeSans9pt7b, COLOR_OFF);
}

void Screens::switching(LGFX_Sprite& c, bool wifi) {
    if (wifi) wifiIcon(c, 92, COLOR_GREEN);
    else for (int i = -1; i <= 1; i++) {        // lambang Bluetooth
        const int x = 120 + i, y = 76;
        c.drawLine(x, y - 24, x, y + 24, 0x3D7F);
        c.drawLine(x, y - 24, x + 13, y - 12, 0x3D7F); c.drawLine(x + 13, y - 12, x - 13, y + 12, 0x3D7F);
        c.drawLine(x, y + 24, x + 13, y + 12, 0x3D7F); c.drawLine(x + 13, y + 12, x - 13, y - 12, 0x3D7F);
    }
    text(c, TR("Pindah ke", "Switching to"), 130, &fonts::FreeSans9pt7b, COLOR_MUTED);
    text(c, wifi ? "Wi-Fi" : "Bluetooth", 160, &fonts::FreeSansBold12pt7b, COLOR_TEXT);
}

void Screens::updating(LGFX_Sprite& c, uint8_t p) {
    char b[8];
    snprintf(b, sizeof(b), "%d%%", p);
    c.fillArc(120, 120, 108, 117, 0, 360, COLOR_PINK_DARK);
    if (p) c.fillArc(120, 120, 108, 117, 270, 270 + p * 3.6f, COLOR_PINK);
    text(c, TR("Memperbarui", "Updating"), 74, &fonts::FreeSansBold12pt7b, COLOR_YELLOW);
    text(c, b, 122, &fonts::FreeSansBold24pt7b, COLOR_TEXT);
    text(c, TR("Jangan dimatikan", "Keep it on"), 168, &fonts::FreeSans9pt7b, COLOR_MUTED);
}
