#ifndef MIC_MANAGER_H
#define MIC_MANAGER_H
#include <Arduino.h>
#include <driver/i2s_std.h>
#include "config.h"

typedef void (*MicChunkCallback)(const uint8_t* data, size_t len);

/// INMP441 -> PCM 8-bit 8 kHz per 20 ms. Mic hanya menyala saat merekam.
class MicManager {
public:
    bool begin();
    void start();
    void stop();
    bool recording() const { return _recording; }
    void update();
    void setCallback(MicChunkCallback cb) { _cb = cb; }
private:
    i2s_chan_handle_t _rx = nullptr;
    MicChunkCallback _cb = nullptr;
    bool _recording = false;
    uint8_t _out[VOICE_CHUNK];
    size_t _n = 0;
    int32_t _dc = 0;
    uint32_t _skip = 0;
};
#endif
