#ifndef WIFI_LINK_H
#define WIFI_LINK_H
#include <Arduino.h>
#include "Seal.h"
#include "config.h"

enum WifiState : uint8_t { WIFI_NONE = 0, WIFI_SEARCHING, WIFI_JOINED, WIFI_ONLINE, WIFI_BAD_PASSWORD, WIFI_NO_MEMORY, WIFI_STANDBY };   // sama dengan aplikasi

enum WifiTrouble : uint8_t { WIFI_FINE = 0, WIFI_NOT_FOUND, WIFI_WRONG, WIFI_NO_INTERNET, WIFI_RAM };

/// Jalur internet: Wi-Fi yang didaftarkan lewat aplikasi, lalu perantara MQTT. Tanpa jaringan terdaftar radio Wi-Fi
/// mati total. Tidak memakai TLS karena RAM-nya tidak cukup bersama layar; isinya dilindungi Seal.
class WifiLink {
public:
    /// onData dipanggil dari task MQTT. onState: kabari HP lewat Bluetooth.
    void begin(void (*onData)(uint8_t kind, const uint8_t* d, size_t n), void (*onState)(const uint8_t* d, size_t n));
    void update(uint32_t now);
    bool command(const uint8_t* d, size_t n);       // dari karakteristik Wi-Fi; true = Wi-Fi baru terdaftar
    bool wanted() const { return _count && _want; }  // alat menyala dalam mode Wi-Fi
    void choose(bool wifi);                         // berlaku sesudah mulai ulang
    bool fresh() const { return _fresh; }           // baru saja pindah
    WifiTrouble trouble() const;
    const String& name() const { return _now.length() || !_count ? _now : _ssid[_count - 1]; }
    void forget();                                  // hapus semua Wi-Fi dan ganti kunci
    void pause(bool v);                             // selama update firmware
    bool online() const { return _state == WIFI_ONLINE; }
    /// Ada HP yang mendengarkan lewat internet
    bool live() const { return online() && _liveFor && millis() - _heard < _liveFor; }
    bool send(uint8_t kind, const uint8_t* d, size_t n);
    void voice(const uint8_t* d, size_t n);         // dikumpulkan dulu, 10 paket per detik
    void flushVoice();
    WifiState state() const { return _state; }
    int saved() const { return _count; }
    size_t info(uint8_t* out) const;                // [1, keadaan, jumlah tersimpan, sinyal, kunci 32, nama Wi-Fi]
    void receive(uint8_t* p, size_t n);             // satu paket dari perantara
    void setPong(const uint8_t status[2]) { _status[0] = status[0]; _status[1] = status[1]; }
    Seal seal;
#ifdef BOTJAH_UJI
    void ujiOnline(bool on) { setState(on ? WIFI_ONLINE : WIFI_NONE); if (on) seal.newSession(); _liveFor = 0; }
    WifiTrouble ujiSulit = WIFI_FINE;
    uint8_t ujiOut[2200]; size_t ujiLen = 0; int ujiCount = 0;
#endif
    static const int MAX = 3;
private:
    void load();
    void save();
    bool add(const uint8_t* d, size_t n);
    void setState(WifiState s);
    void notifyState();
    bool publish(const uint8_t* d, size_t n);
    void answer();
    volatile bool _pong = false;
    uint8_t _pongOf[8] = {};
#ifndef BOTJAH_UJI
    void radio(bool on);
    void startScan();
    void scanned(int n);
    void startMqtt();
    void stopMqtt();
    void retry(uint32_t now, bool soon);
    static void onMqtt(void* self, const char* base, int32_t id, void* data);
    void* _client = nullptr;
    enum { IDLE, SCAN, JOIN, UP } _step = IDLE;
    String _in, _out;
    uint32_t _next = 0, _since = 0;
    bool _radio = false;
    uint8_t _tries = 0;
#endif
    void (*_onData)(uint8_t, const uint8_t*, size_t) = nullptr;
    void (*_onState)(const uint8_t*, size_t) = nullptr;
    volatile WifiState _state = WIFI_NONE;
    volatile uint32_t _heard = 0, _liveFor = 0;
    volatile bool _mqttUp = false;
    bool _want = true, _near = true, _fresh = false;     // _near: Bluetooth yang menyala, Wi-Fi hanya untuk mencari daftar
    bool _paused = false, _wantScan = false;
    int _count = 0;
    String _ssid[MAX], _pass[MAX], _now;
    uint8_t _status[2] = {0, 0}, _voice[1600];
    size_t _voiceLen = 0;
};
extern WifiLink net;
#endif
