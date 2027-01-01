#include "FaceEngine.h"
#include "faces_data.h"

static const int GLASS_BOTTOM = 224;     // dasar gelas di Ekspresi/lcd_kucing/gen_ekspresi.py (19_minum) + 7

void FaceEngine::setExpression(FaceExpressionType e) {
    if (e == _expr || e >= EXPR_COUNT) return;
    _expr = e;
    _start = _now;
    _blinkEnd = _lookEnd = 0;
    _nextBlink = _now + 1500;
}

uint32_t FaceEngine::update(uint32_t now) {
    _now = now;
    const uint32_t t = now - _start;
    _base = _expr;
    _overlay = 0;
    _dy = 0;
    _ring = -1;
    _water = _hearts = _dots = _food = _drop = 0;
    if (_expr == EXPR_THINKING || _expr == EXPR_EATING || _expr == EXPR_THIRSTY) _base = EXPR_IDLE;

    // Kedip, kadang dua kali berturut-turut
    if ((int32_t)(now - _nextBlink) >= 0) {
        _blinkEnd = now + 130;
        _nextBlink = now + (random(5) == 0 ? 320 : random(2500, 6000));
    }
    if (_blinkEnd && (int32_t)(_blinkEnd - now) > 0) _overlay = FACE_BLINK_FIRST + _base;

    switch (_expr) {
        case EXPR_IDLE:     // sesekali melirik
            if ((int32_t)(now - _nextLook) >= 0) {
                _look = random(2);
                _lookEnd = now + random(700, 1600);
                _nextLook = now + random(5000, 11000);
            }
            if (!_overlay && _lookEnd && (int32_t)(_lookEnd - now) > 0) _overlay = _look ? FACE_LOOK_RIGHT : FACE_LOOK_LEFT;
            break;
        case EXPR_TALKING:  // mulut buka-tutup
            if ((t / 140) % 2) _base = EXPR_IDLE;
            break;
        case EXPR_SLEEPING: { // napas pelan
            static const int8_t breath[8] = {0, 1, 2, 3, 3, 2, 1, 0};
            _dy = breath[(t / 350) % 8];
            break;
        }
        case EXPR_HAPPY: case EXPR_VERY_HAPPY: case EXPR_LOVE: {   // melompat kecil saat muncul
            static const int8_t hop[8] = {0, -3, -6, -7, -6, -3, 0, 0};
            if (t < 1300) _dy = hop[(t / 55) % 8];
            if (_expr == EXPR_LOVE) _hearts = 1 + (t / 50) % 64;
            break;
        }
        case EXPR_DIZZY: { static const int8_t sway[4] = {0, 3, 0, -3}; _dy = sway[(t / 90) % 4]; break; }
        case EXPR_SURPRISED: if (t < 200) _dy = -8; break;
        case EXPR_LISTENING: _ring = (t / 120) % 6; break;
        case EXPR_DRINKING: {   // tiap teguk badannya naik sedikit, airnya berkurang
            static const int8_t gulp[8] = {0, 0, 0, -1, -2, -2, -1, 0};
            if (t < 2800) _dy = gulp[(t / 64) % 8];
            _water = 34 - min<uint32_t>(t, 2800) * 30 / 2800;
            break;
        }
        case EXPR_THINKING:     // melirik ke kiri dan kanan
            if (!_overlay) _overlay = (t / 1400) % 2 ? FACE_LOOK_RIGHT : FACE_LOOK_LEFT;
            _dots = 1 + (t / 110) % 12;
            break;
        case EXPR_EATING: {     // mengunyah: mulut buka-tutup, nasi kepalnya habis dalam 4 gigitan
            const uint32_t bite = min<uint32_t>(t / 700, 4);
            if (bite < 4 && (t / 175) % 2 == 0) { _base = EXPR_TALKING; _overlay = 0; }
            _food = 1 + bite;
            break;
        }
        case EXPR_THIRSTY: _drop = 1 + (t / 125) % 16; break;
        default: break;
    }
    if (_overlay && !FACE_IMAGES[_overlay].w) _overlay = 0;
    return _base | _overlay << 6 | (uint32_t)(uint8_t)(_dy + 16) << 12 | (uint32_t)(_ring + 1) << 20 | (uint32_t)(_water | _hearts | _dots | _food | _drop) << 24;   // kelimanya tidak pernah bersamaan
}

static void heart(LGFX_Sprite& c, int x, int y, int r, uint16_t color) {
    c.fillSmoothCircle(x - r, y, r, color);
    c.fillSmoothCircle(x + r, y, r, color);
    c.fillTriangle(x - r * 17 / 10, y + r * 7 / 10, x + r * 17 / 10, y + r * 7 / 10, x, y + r * 24 / 10, color);
    for (int s = -1; s <= 1; s += 2) c.drawWideLine(x + s * r * 16 / 10, y + r * 7 / 10, x, y + r * 23 / 10, 1, color);    // tepi halus
}

void FaceEngine::draw() {
    blit(_base, _dy);
    if (_overlay) blit(_overlay, _dy);
    for (int i = 0; i < _water; i++) {      // isi gelas; sedotan di tengah (x 117-122) dibiarkan
        const int y = GLASS_BOTTOM - i, half = 15 + i / 8;
        const uint16_t c = i == _water - 1 ? 0xCF7F : 0x6E5F;
        _display.canvas().drawFastHLine(120 - half, y + _dy, half - 3, c);
        _display.canvas().drawFastHLine(123, y + _dy, half - 3, c);
    }
    if (_hearts) {      // melayang naik di kiri dan kanan wajah; 64 langkah x 4 piksel = satu putaran penuh
        static const struct { uint8_t x, phase, r; } H[] = {{26, 0, 5}, {46, 92, 4}, {36, 176, 6}, {214, 48, 6}, {196, 136, 4}, {206, 220, 5}};
        static const int8_t sway[8] = {0, 2, 3, 2, 0, -2, -3, -2};
        for (const auto& h : H) {
            const int step = (_hearts - 1) * 4 + h.phase;
            heart(_display.canvas(), h.x + sway[(step / 16) % 8], 246 - step % 256, h.r, h.r > 4 ? COLOR_PINK : COLOR_RED);
        }
    }
    if (_food) {
        LGFX_Sprite& c = _display.canvas();
        c.fillRect(154, 170, 34, 32, COLOR_BG);     // garis suara di gambar bicara tidak cocok untuk mengunyah
        if (_food < 5) {
            c.fillSmoothCircle(120, 192, 8, COLOR_TEXT);
            c.fillSmoothCircle(104, 214, 8, COLOR_TEXT);
            c.fillSmoothCircle(136, 214, 8, COLOR_TEXT);
            c.fillTriangle(113, 188, 127, 188, 143, 210, COLOR_TEXT);
            c.fillTriangle(113, 188, 97, 210, 143, 210, COLOR_TEXT);
            c.fillRect(104, 206, 33, 17, COLOR_TEXT);
            c.fillRect(111, 208, 19, 15, COLOR_BG);
            static const uint8_t bite[3][2] = {{140, 194}, {101, 192}, {121, 186}};
            for (int i = 0; i < _food - 1; i++) c.fillSmoothCircle(bite[i][0], bite[i][1], 15, COLOR_BG);
        }
    }
    if (_drop) {        // tetes air naik turun di atas kepala
        static const int8_t sway[8] = {0, 1, 2, 3, 3, 2, 1, 0};
        LGFX_Sprite& c = _display.canvas();
        const int y = 46 + sway[(_drop - 1) / 2];
        c.fillSmoothCircle(120, y, 13, 0x6E5F);
        c.fillTriangle(109, y - 7, 131, y - 7, 120, y - 25, 0x6E5F);
        c.fillSmoothCircle(115, y + 3, 3, COLOR_TEXT);
    }
    for (int i = 0; _dots && i < 3; i++) {      // tiga titik membesar bergantian
        static const uint8_t size[12] = {5, 6, 8, 9, 8, 6, 5, 5, 5, 5, 5, 5};
        const int r = size[(_dots - 1 + 12 - i * 3) % 12];
        _display.canvas().fillSmoothCircle(94 + i * 26, 42, r, r > 5 ? COLOR_YELLOW : COLOR_MUTED);
    }
    if (_ring >= 0) {
        LGFX_Sprite& c = _display.canvas();
        const int w = 2 + (_ring < 3 ? _ring : 5 - _ring) * 2;
        c.fillArc(120, 120, 119 - w, 119, 0, 360, COLOR_RED);
    }
}

void FaceEngine::blit(uint8_t image, int dy) {
    const FaceImage& f = FACE_IMAGES[image];
    if (!f.w) return;
    uint16_t* fb = (uint16_t*)_display.canvas().getBuffer();
    const uint8_t* p = FACE_DATA + f.offset;
    const uint8_t* end = p + f.length;
    int x = 0, y = 0;
    while (p < end && y < f.h) {
        uint8_t b = *p++;
        int n = 1;
        if (b & 0x80) { n = (b & 0x7F) + 2; b = *p++; }
        const uint16_t c = __builtin_bswap16(FACE_PALETTE[b]);   // kanvas menyimpan big-endian
        while (n > 0 && y < f.h) {
            const int m = min(n, (int)f.w - x), yy = f.y + y + dy;
            if (yy >= 0 && yy < LCD_SIZE) {
                uint16_t* d = fb + yy * LCD_SIZE + f.x + x;
                for (int i = 0; i < m; i++) d[i] = c;
            }
            n -= m;
            x += m;
            if (x >= f.w) { x = 0; y++; }
        }
    }
}
