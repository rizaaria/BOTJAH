#ifndef AUDIO_MANAGER_H
#define AUDIO_MANAGER_H
#include <Arduino.h>
#include "config.h"

enum Sound : uint8_t {
    SOUND_TICK, SOUND_BOOT, SOUND_MEOW, SOUND_NOTIF, SOUND_LOVE, SOUND_DIZZY, SOUND_DRINK, SOUND_EAT, SOUND_COUPLE,
    SOUND_ALARM_1, SOUND_ALARM_2, SOUND_ALARM_3,
};

/// ESP32-C3 tidak punya DAC: suara dibuat dengan sigma-delta di satu pin + filter RC.
class AudioManager {
public:
    bool begin();
    void play(Sound s, bool loop = false);
    void stop();
    void pushVoice(const uint8_t* data, size_t len);    // aman dipanggil dari task BLE
    void update(bool farAway = false);                  // mulai putar suara masuk; lewat internet menunggu lebih banyak data
    void skipVoice();                                   // hentikan, dan abaikan sisa kirimannya
    void expectVoice();                                 // suara baru diminta: jangan diabaikan
    bool isPlaying() const;
    bool isVoice() const;
    void setVolume(uint8_t v);
    uint8_t volume() const { return _volume; }
    void setMuted(bool m);
    bool muted() const { return _muted; }
private:
    uint8_t _volume = 60;
    bool _muted = false;
};
#endif
