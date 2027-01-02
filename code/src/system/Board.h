#ifndef BOARD_H
#define BOARD_H
#include <stdint.h>

/// LCD_INVERT, LCD_HAS_BLK, dan SHAKE_PULSES milik alat ini. Disimpan, supaya firmware dari aplikasi
/// (yang memakai config.h bawaan) tidak membatalkan config.h yang dipasang lewat USB.
struct Board {
    uint8_t invert, blk, shake;
    void load();                    // sebelum layar dinyalakan
    static void updated();          // firmware baru dari aplikasi sudah terpasang: pertahankan isinya
    /// saved = [yang dipakai 3, config.h terakhir 3]
    static Board choose(const uint8_t saved[6], bool valid, bool fromApp, Board built);
};
extern Board board;
#endif
