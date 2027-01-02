#include "Board.h"
#include <Preferences.h>
#include "config.h"

static constexpr Board BUILT = {LCD_INVERT, LCD_HAS_BLK, SHAKE_PULSES};
Board board = BUILT;

Board Board::choose(const uint8_t s[6], bool valid, bool fromApp, Board b) {
    const bool sane = valid && s[0] < 2 && s[1] < 2 && s[2];
    const bool same = sane && s[3] == b.invert && s[4] == b.blk && s[5] == b.shake;
    return sane && (fromApp || same) ? Board{s[0], s[1], s[2]} : b;      // config.h berubah lewat USB: ikuti
}

void Board::load() {
    Preferences p;
    p.begin("botjah", false);
    uint8_t s[6] = {};
    const bool valid = p.isKey("papan") && p.getBytesLength("papan") == 6 && p.getBytes("papan", s, 6) == 6, app = p.getBool("papanApp", false);
    *this = choose(s, valid, app, BUILT);
    const uint8_t n[6] = {invert, blk, shake, BUILT.invert, BUILT.blk, BUILT.shake};
    if (!valid || memcmp(s, n, 6)) p.putBytes("papan", n, 6);
    if (app) p.remove("papanApp");
    p.end();
}

void Board::updated() {
    Preferences p;
    p.begin("botjah", false);
    p.putBool("papanApp", true);
    p.end();
}
