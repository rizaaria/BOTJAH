#ifndef FACE_ENGINE_H
#define FACE_ENGINE_H
#include "DisplayManager.h"

/// Wajah kucing dari faces_data.cpp + animasi (kedip, lirik, bicara, napas).
class FaceEngine {
public:
    explicit FaceEngine(DisplayManager& d) : _display(d) {}
    void setExpression(FaceExpressionType e);
    /// Hitung animasi. Nilai balik berubah bila gambar perlu digambar ulang.
    uint32_t update(uint32_t now);
    void draw();
private:
    void blit(uint8_t image, int dy);
    DisplayManager& _display;
    FaceExpressionType _expr = EXPR_IDLE;
    uint32_t _start = 0, _nextBlink = 2000, _blinkEnd = 0, _nextLook = 6000, _lookEnd = 0, _now = 0;
    uint8_t _overlay = 0;     // gambar potongan di atas wajah, 0 = tidak ada
    uint8_t _base = 0;
    int8_t _dy = 0;
    uint8_t _water = 0;       // tinggi air di gelas saat minum
    uint8_t _hearts = 0;      // langkah hati yang melayang, 0 = tidak ada
    uint8_t _dots = 0;        // langkah titik-titik saat berpikir, 0 = tidak ada
    uint8_t _food = 0;        // 1 + gigitan nasi kepal, 0 = tidak ada
    uint8_t _drop = 0;        // langkah tetes air saat haus, 0 = tidak ada
    int8_t _ring = -1;        // cincin merah saat merekam
    bool _look = false;
};
/// Hati kecil, r = jari-jari tiap lengkungnya
void heart(LGFX_Sprite& c, int x, int y, int r, uint16_t color);
#endif
