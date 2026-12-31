#include "MicManager.h"

bool MicManager::begin() {
#ifdef BOTJAH_UJI
    return false;
#else
    i2s_chan_config_t c = I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_AUTO, I2S_ROLE_MASTER);
    c.dma_desc_num = 6;
    c.dma_frame_num = 320;      // 6 x 20 ms: cukup selama layar digambar
    if (i2s_new_channel(&c, nullptr, &_rx) != ESP_OK) return false;
    // INMP441 butuh 64 clock per frame, jadi slot harus 32 bit
    i2s_std_config_t s = {
        .clk_cfg = I2S_STD_CLK_DEFAULT_CONFIG(MIC_SAMPLE_RATE),
        .slot_cfg = I2S_STD_PHILIPS_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_32BIT, I2S_SLOT_MODE_MONO),
        .gpio_cfg = {
            .mclk = I2S_GPIO_UNUSED,
            .bclk = (gpio_num_t)PIN_MIC_SCK,
            .ws = (gpio_num_t)PIN_MIC_WS,
            .dout = I2S_GPIO_UNUSED,
            .din = (gpio_num_t)PIN_MIC_SD,
            .invert_flags = {},
        },
    };
    s.slot_cfg.slot_mask = I2S_STD_SLOT_LEFT;   // L/R ke GND
    return i2s_channel_init_std_mode(_rx, &s) == ESP_OK;
#endif
}

void MicManager::start() {
    if (!_rx || _recording) return;
    _n = 0;
    _dc = 0;
    _skip = MIC_SAMPLE_RATE / 10;    // 100 ms pertama mic belum stabil
    _recording = i2s_channel_enable(_rx) == ESP_OK;
}

void MicManager::stop() {
    if (!_recording) return;
    _recording = false;
    i2s_channel_disable(_rx);
    if (_n && _cb) _cb(_out, _n);
    _n = 0;
}

void MicManager::update() {
    if (!_recording) return;
    static int32_t buf[320];
    size_t bytes = 0;
    while (i2s_channel_read(_rx, buf, sizeof(buf), &bytes, 0) == ESP_OK && bytes >= 8) {
        const size_t n = bytes / 4;
        for (size_t i = 0; i + 1 < n; i += 2) {
            if (_skip) { _skip = _skip > 2 ? _skip - 2 : 0; continue; }
            int32_t v = (buf[i] >> 15) + (buf[i + 1] >> 15);    // rata-rata 2 sampel, penguatan 4x
            _dc += (v * 256 - _dc) / 256;                       // buang komponen DC
            v = constrain((v - _dc / 256) >> 8, -128, 127);
            _out[_n++] = v + 128;
            if (_n == VOICE_CHUNK) { if (_cb) _cb(_out, _n); _n = 0; }
        }
    }
}
