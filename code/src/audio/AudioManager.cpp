#include "AudioManager.h"
#include <driver/sdm.h>
#include <math.h>

// f0 -> f1 = nada meluncur; f0 == 0 = hening; ms == 0 = selesai
struct Step { uint16_t f0, f1, ms; };
static const Step SOUNDS[][8] = {
    /* TICK    */ {{1800, 1800, 35}},
    /* BOOT    */ {{660, 660, 110}, {0, 0, 30}, {880, 880, 110}, {0, 0, 30}, {1320, 1320, 180}},
    /* MEOW    */ {{560, 980, 130}, {980, 900, 120}, {900, 520, 260}},
    /* NOTIF   */ {{1320, 1320, 90}, {0, 0, 50}, {1760, 1760, 140}},
    /* LOVE    */ {{880, 1175, 140}, {0, 0, 40}, {1175, 1568, 140}, {0, 0, 40}, {1568, 1568, 220}},
    /* DIZZY   */ {{900, 500, 150}, {500, 900, 150}, {900, 500, 150}, {500, 300, 260}},
    /* DRINK   */ {{260, 520, 90}, {0, 0, 420}, {260, 520, 90}, {0, 0, 420}, {260, 520, 90}, {0, 0, 420}, {300, 640, 130}},
    /* EAT     */ {{420, 300, 60}, {0, 0, 290}, {440, 300, 60}, {0, 0, 290}, {420, 300, 60}, {0, 0, 290}, {880, 1320, 160}},
    /* COUPLE  */ {{784, 784, 150}, {988, 988, 150}, {1175, 1175, 150}, {1568, 1568, 300}, {0, 0, 60}, {1319, 1319, 150}, {1568, 1976, 200}, {1976, 1976, 420}},
    /* ALARM 1 */ {{800, 800, 180}, {0, 0, 60}, {1000, 1000, 180}, {0, 0, 60}, {1200, 1200, 260}, {0, 0, 700}},
    /* ALARM 2 */ {{1000, 1000, 200}, {1500, 1500, 200}, {1000, 1000, 200}, {1500, 1500, 200}, {0, 0, 600}},
    /* ALARM 3 */ {{560, 980, 130}, {980, 520, 330}, {0, 0, 200}, {560, 1100, 130}, {1100, 520, 380}, {0, 0, 800}},
};

static const uint32_t RATE = 16000;
static const size_t RING = 8192;                 // 1 detik suara
static int8_t s_sine[256];
static uint8_t s_ring[RING];
static volatile uint32_t s_in = 0, s_out = 0;    // satu penulis (BLE), satu pembaca (timer)
static volatile uint32_t s_skip = 0;             // waktu potongan terakhir yang diabaikan, 0 = terima
static volatile bool s_running = false, s_voice = false;
static volatile uint8_t s_gain = 60;
static const Step* s_steps = nullptr;
static bool s_loop = false, s_half = false;
static uint8_t s_index = 0;
static uint32_t s_left = 0, s_done = 0, s_phase = 0, s_inc = 0, s_empty = 0;
static int32_t s_slide = 0;
static int s_last = 0;
static hw_timer_t* s_timer = nullptr;
static sdm_channel_handle_t s_sdm = nullptr;

static inline uint32_t incFor(uint32_t hz) { return hz * (0xFFFFFFFFUL / RATE); }

static void loadStep() {
    const Step& s = s_steps[s_index];
    s_left = s.ms * (RATE / 1000);
    s_done = 0;
    s_inc = incFor(s.f0);
    s_slide = s_left ? ((int32_t)incFor(s.f1) - (int32_t)incFor(s.f0)) / (int32_t)s_left : 0;
}

static void onTimer() {
    if (!s_running) return;
    int v = 0;
    if (s_voice) {
        s_half = !s_half;                        // data 8 kHz, keluaran 16 kHz
        if (s_half) {
            const uint32_t o = s_out;
            if (o != s_in) { s_last = (int)s_ring[o % RING] - 128; s_out = o + 1; s_empty = 0; }
            else { s_last = 0; if (++s_empty > VOICE_RATE / 2) { s_running = false; s_voice = false; } }
        }
        v = s_last;
    } else {
        while (!s_left) {
            s_index++;
            if (s_index >= 8 || !s_steps[s_index].ms) {
                if (!s_loop) { s_running = false; sdm_channel_set_pulse_density(s_sdm, 0); return; }
                s_index = 0;
            }
            loadStep();
        }
        if (s_inc) {
            const int e = min<uint32_t>(min(s_left, s_done), 96);     // naik-turun 6 ms agar tidak "klik"
            v = (s_sine[s_phase >> 24] * 3 + s_sine[(uint32_t)(s_phase * 2) >> 24]) * e / (4 * 96);
        }
        s_phase += s_inc;
        s_inc += s_slide;
        s_left--;
        s_done++;
    }
    sdm_channel_set_pulse_density(s_sdm, v * s_gain * 7 / 1000);      // batas aman sigma-delta +-90
}

bool AudioManager::begin() {
    for (int i = 0; i < 256; i++) s_sine[i] = lroundf(127 * sinf(i * 2 * PI / 256));
#ifndef BOTJAH_UJI
    sdm_config_t c = {};
    c.gpio_num = (gpio_num_t)PIN_AUDIO;
    c.clk_src = SDM_CLK_SRC_DEFAULT;
    c.sample_rate_hz = 10000000;
    if (sdm_new_channel(&c, &s_sdm) != ESP_OK || sdm_channel_enable(s_sdm) != ESP_OK) return false;
    sdm_channel_set_pulse_density(s_sdm, 0);
    s_timer = timerBegin(8000000);
    if (!s_timer) return false;
    timerAttachInterrupt(s_timer, onTimer);
    timerAlarm(s_timer, 8000000 / RATE, true, 0);
#endif
    return true;
}

void AudioManager::play(Sound s, bool loop) {
    if (!s_timer || (_muted && !loop)) return;       // alarm tetap berbunyi walau senyap
    s_running = false;                               // timer melewatkan datanya selama diganti
    s_voice = false;
    s_steps = SOUNDS[s];
    s_index = 0;
    s_loop = loop;
    s_phase = 0;
    s_gain = loop ? max<uint8_t>(_volume, 60) : _volume;
    loadStep();
    s_running = true;
}

void AudioManager::stop() {
    { s_running = false; s_voice = false; }
    s_out = s_in;
    if (s_sdm) sdm_channel_set_pulse_density(s_sdm, 0);
}

void AudioManager::pushVoice(const uint8_t* d, size_t n) {
    if (_muted) return;
    if (s_skip) {       // pendengar sudah menyentuh telinga: buang sampai kirimannya berhenti
        if (millis() - s_skip < 500) { s_skip = millis() | 1; return; }
        s_skip = 0;
    }
    uint32_t in = s_in;
    for (size_t i = 0; i < n && in - s_out < RING; i++, in++) s_ring[in % RING] = d[i];
    s_in = in;
}

void AudioManager::skipVoice() { s_skip = millis() | 1; stop(); }
void AudioManager::expectVoice() { stop(); s_skip = 0; }

void AudioManager::update(bool farAway) {
    // tunggu 100 ms data terkumpul agar tidak putus-putus; jeda 300 ms tanpa data = kiriman pendek sudah lengkap
    static uint32_t seen = 0, since = 0;
    if (s_in != seen) { seen = s_in; since = millis(); }
    const uint32_t got = s_in - s_out;
    if (!s_timer || s_voice || (s_running && s_loop) || !got) return;
    if (got < (farAway ? VOICE_RATE / 2 : VOICE_RATE / 10) && millis() - since < 300) return;
    s_running = false;
    s_gain = _volume;
    s_empty = 0;
    s_voice = true;
    s_running = true;
}

bool AudioManager::isPlaying() const { return s_running; }
bool AudioManager::isVoice() const { return s_running && s_voice; }
void AudioManager::setVolume(uint8_t v) { _volume = min<uint8_t>(v, 100); if (!s_loop) s_gain = _volume; }
void AudioManager::setMuted(bool m) { _muted = m; if (m && !(s_running && s_loop)) stop(); }
