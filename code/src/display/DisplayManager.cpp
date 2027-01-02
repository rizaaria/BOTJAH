#include "DisplayManager.h"
#include <driver/gpio.h>
#include "system/Board.h"

BotjahLcd::BotjahLcd() {
    auto b = _bus.config();
    b.spi_host = SPI2_HOST;
    b.spi_mode = 0;
    b.freq_write = LCD_SPI_HZ;
    b.spi_3wire = false;
    b.use_lock = true;
    b.dma_channel = SPI_DMA_CH_AUTO;
    b.pin_sclk = PIN_LCD_SCLK;
    b.pin_mosi = PIN_LCD_MOSI;
    b.pin_miso = -1;
    b.pin_dc = PIN_LCD_DC;
    _bus.config(b);
    _panel.setBus(&_bus);

    auto p = _panel.config();
    p.pin_cs = -1;
    p.pin_rst = PIN_LCD_RST;
    p.pin_busy = -1;
    p.panel_width = p.memory_width = LCD_SIZE;
    p.panel_height = p.memory_height = LCD_SIZE;
    p.readable = false;
    p.bus_shared = false;
    _panel.config(p);

    setPanel(&_panel);
}

void BotjahLcd::apply() {
    auto p = _panel.config();
    p.invert = board.invert;
    _panel.config(p);
    if (!board.blk) return;
    auto l = _light.config();
    l.pin_bl = PIN_LCD_BLK;
    l.invert = false;
    l.freq = 12000;
    l.pwm_channel = 0;
    _light.config(l);
    _panel.setLight(&_light);
}

DisplayManager::DisplayManager() : _canvas(&_lcd) {}

bool DisplayManager::begin() {
#ifndef BOTJAH_UJI
    gpio_hold_dis((gpio_num_t)PIN_LCD_BLK);
    gpio_deep_sleep_hold_dis();
    _lcd.apply();
    _lcd.init();
    _lcd.fillScreen(COLOR_BG);
#endif
    _canvas.setColorDepth(16);
    if (!_canvas.createSprite(LCD_SIZE, LCD_SIZE)) {
        Serial.println("[LCD] RAM tidak cukup untuk kanvas");
        return false;
    }
    _canvas.setTextWrap(false);
    setBrightness(_percent);
    return true;
}

void DisplayManager::setBrightness(uint8_t percent) {
    _percent = min<uint8_t>(percent, 100);
#ifndef BOTJAH_UJI
    if (board.blk) _lcd.setBrightness(_percent * 255 / 100);
#endif
}

void DisplayManager::push() {
#ifndef BOTJAH_UJI
    if (!board.blk && _percent < 100) {   // tanpa BLK: gelapkan pikselnya (kanvas digambar ulang tiap frame)
        uint16_t* px = (uint16_t*)_canvas.getBuffer();
        const uint32_t k = _percent * 32 / 100;
        for (uint32_t i = 0; i < LCD_SIZE * LCD_SIZE; i++) {
            if (!px[i]) continue;
            uint16_t c = __builtin_bswap16(px[i]);
            c = ((((c & 0xF81F) * k) >> 5) & 0xF81F) | ((((c & 0x07E0) * k) >> 5) & 0x07E0);
            px[i] = __builtin_bswap16(c);
        }
    }
    _canvas.pushSprite(0, 0);
#endif
}

void DisplayManager::sleep() {
#ifndef BOTJAH_UJI
    setBrightness(0);
    _lcd.sleep();
#endif
}
