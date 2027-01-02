#include "WifiLink.h"
#include <Preferences.h>
#include <esp_random.h>
#include "../system/DeviceId.h"
#ifndef BOTJAH_UJI
#include <WiFi.h>
#include <mqtt_client.h>
static volatile uint8_t s_reason = 0;
#endif

static const uint32_t NEED_RAM = 70000;     // Wi-Fi + MQTT; di bawah ini alat tetap memakai Bluetooth saja

// ── Simpanan ─────────────────────────────────────────────────
void WifiLink::load() {
    Preferences p;
    p.begin("jaringan", false);
    uint8_t k[32];
    if (p.getBytesLength("kunci") != 32 || p.getBytes("kunci", k, 32) != 32) {
        esp_fill_random(k, 32);
        p.putBytes("kunci", k, 32);
    }
    seal.setKey(k);
    _want = p.getBool("wifi", true);
    _count = constrain((int)p.getUChar("jumlah", 0), 0, MAX);
    for (int i = 0; i < _count; i++) {
        _ssid[i] = p.getString((String("s") + i).c_str(), "");
        _pass[i] = p.getString((String("p") + i).c_str(), "");
    }
    p.end();
}

void WifiLink::save() {
    Preferences p;
    p.begin("jaringan", false);
    p.putUChar("jumlah", _count);
    for (int i = 0; i < MAX; i++) {
        const String s = String("s") + i, k = String("p") + i;
        if (i < _count) { p.putString(s.c_str(), _ssid[i]); p.putString(k.c_str(), _pass[i]); }
        else if (p.isKey(s.c_str())) { p.remove(s.c_str()); p.remove(k.c_str()); }
    }
    p.end();
}

void WifiLink::begin(void (*onData)(uint8_t, const uint8_t*, size_t), void (*onState)(const uint8_t*, size_t)) {
    _onData = onData;
    _onState = onState;
    load();
    Preferences p;
    p.begin("jaringan", false);
    const bool wrong = p.getBool("salah", false);
    _fresh = p.getBool("pindah", false);
    if (_fresh) p.remove("pindah");
    p.end();
    _near = !wanted();
    _state = !_count ? WIFI_NONE : !_near ? WIFI_SEARCHING : wrong ? WIFI_BAD_PASSWORD : WIFI_STANDBY;
}

void WifiLink::choose(bool wifi) {
    Preferences p;
    p.begin("jaringan", false);
    p.putBool("wifi", _want = wifi);
    p.putBool("salah", !wifi && _state == WIFI_BAD_PASSWORD);      // supaya aplikasi tahu sesudah Bluetooth menyala
    p.putBool("pindah", true);
    p.end();
}

void WifiLink::forget() {
#ifndef BOTJAH_UJI
    radio(false);
#endif
    Preferences p;
    p.begin("jaringan", false);
    p.clear();
    p.end();
    for (int i = 0; i < MAX; i++) _ssid[i] = _pass[i] = "";
    _now = "";
    load();         // kunci baru: HP lama tidak bisa lagi lewat internet
    setState(WIFI_NONE);
    notifyState();
}

// ── Perintah dari aplikasi ───────────────────────────────────
/// [1, panjang nama, nama, panjang sandi, sandi] daftar; [2] cari Wi-Fi; [3] hapus semua
bool WifiLink::command(const uint8_t* d, size_t n) {
    if (!n) return false;
    if (d[0] == 1) return add(d + 1, n - 1);
    if (d[0] == 2) _wantScan = true;
    else if (d[0] == 3) forget();
    return false;
}

bool WifiLink::add(const uint8_t* d, size_t n) {
    if (n < 2 || !d[0] || d[0] > 32 || (size_t)d[0] + 2 > n) return false;
    const size_t s = d[0], p = d[1 + s];
    if (p > 63 || (p && p < 8) || s + 2 + p != n) return false;       // sandi Wi-Fi 8-63 huruf, atau kosong
    String name, pass;
    for (size_t i = 0; i < s; i++) name += (char)d[1 + i];
    for (size_t i = 0; i < p; i++) pass += (char)d[2 + s + i];
    int at = -1;
    for (int i = 0; i < _count; i++) if (_ssid[i] == name) at = i;
    if (at < 0) {
        if (_count == MAX) { for (int i = 1; i < MAX; i++) { _ssid[i - 1] = _ssid[i]; _pass[i - 1] = _pass[i]; } _count--; }   // yang terlama diganti
        at = _count++;
    }
    _ssid[at] = name;
    _pass[at] = pass;
    save();
    _now = name;
    setState(WIFI_SEARCHING);
    notifyState();
    return true;
}

size_t WifiLink::info(uint8_t* o) const {
    o[0] = 1;
    o[1] = _state;
    o[2] = _count;
#ifdef BOTJAH_UJI
    o[3] = 0;
#else
    o[3] = _step == UP ? (uint8_t)-WiFi.RSSI() : 0;
#endif
    memcpy(o + 4, seal.key(), 32);
    const String& s = name();
    memcpy(o + 36, s.c_str(), s.length());
    return 36 + s.length();
}

void WifiLink::setState(WifiState s) {
    if (s == _state) return;
    _state = s;
    if (s != WIFI_ONLINE) _liveFor = 0;
    notifyState();
}

void WifiLink::notifyState() {
    uint8_t b[72];
    if (_onState) _onState(b, info(b));
}

// ── Isi ──────────────────────────────────────────────────────
bool WifiLink::send(uint8_t kind, const uint8_t* d, size_t n) {
    static uint8_t out[1600 + Seal::TO_PHONE + Seal::EXTRA];
    if (!online()) return false;
    const size_t m = seal.seal(kind, d, n, out, sizeof(out));
    return m && publish(out, m);
}

void WifiLink::voice(const uint8_t* d, size_t n) {
    for (size_t i = 0; i < n; i++) {
        _voice[_voiceLen++] = d[i];
        if (_voiceLen == 800) flushVoice();
    }
}

void WifiLink::flushVoice() {
    if (_voiceLen) send(0x06, _voice, _voiceLen);
    _voiceLen = 0;
}

void WifiLink::receive(uint8_t* p, size_t n) {
    uint8_t kind;
    const uint8_t* d;
    size_t len;
    if (!seal.open(p, n, kind, d, len)) return;
    if (kind == LINK_PING) {        // [acak 8]: dibalas dengan angka yang sama, jadi HP tahu balasannya bukan rekaman
        if (len != 8) return;
        _pong = true;
        memcpy(_pongOf, d, 8);
        return;
    }
    _heard = millis();
    if (kind == LINK_KEEP) { if (len == 1) _liveFor = d[0] * 10000UL; return; }
    if (!_liveFor) _liveFor = 120000;
    if (_onData) _onData(kind, d, len);
}

#ifdef BOTJAH_UJI
bool WifiLink::publish(const uint8_t* d, size_t n) { memcpy(ujiOut, d, n); ujiLen = n; ujiCount++; return true; }
void WifiLink::pause(bool v) { _paused = v; }
void WifiLink::update(uint32_t) { answer(); }
WifiTrouble WifiLink::trouble() const { return ujiSulit; }
#else
WifiTrouble WifiLink::trouble() const {
    if (_near || _paused) return WIFI_FINE;
    if (_state == WIFI_NO_MEMORY) return WIFI_RAM;
    if (_state == WIFI_BAD_PASSWORD) return WIFI_WRONG;
    if (_step == UP) return !_mqttUp && millis() - _since > 45000 ? WIFI_NO_INTERNET : WIFI_FINE;
    return _tries >= 2 ? WIFI_NOT_FOUND : WIFI_FINE;        // dua kali dicari, kira-kira 20 detik
}

// ── Radio ────────────────────────────────────────────────────
bool WifiLink::publish(const uint8_t* d, size_t n) {
    esp_mqtt_client_handle_t c = (esp_mqtt_client_handle_t)_client;
    if (!c || !_mqttUp || esp_mqtt_client_get_outbox_size(c) > 12000) return false;     // jaringan macet: jangan menumpuk di RAM
    return esp_mqtt_client_enqueue(c, _out.c_str(), (const char*)d, n, 0, 0, true) >= 0;
}

void WifiLink::onMqtt(void* self, const char*, int32_t id, void* data) {
    WifiLink* w = (WifiLink*)self;
    esp_mqtt_event_handle_t e = (esp_mqtt_event_handle_t)data;
    if (id == MQTT_EVENT_CONNECTED) {
        w->seal.newSession();
        esp_mqtt_client_subscribe(e->client, w->_in.c_str(), 1);
        w->_mqttUp = true;
    } else if (id == MQTT_EVENT_DISCONNECTED) w->_mqttUp = false;
    else if (id == MQTT_EVENT_DATA && !e->current_data_offset && e->data_len == e->total_data_len) w->receive((uint8_t*)e->data, e->data_len);
}

void WifiLink::startMqtt() {
    _in = seal.topic('a');
    _out = seal.topic('h');
    const String id = "bjd" + _in.substring(10, 30);
    esp_mqtt_client_config_t c = {};
    c.broker.address.uri = LINK_BROKER;
    c.credentials.client_id = id.c_str();
    c.session.keepalive = 60;
    c.network.reconnect_timeout_ms = 10000;
    c.buffer.size = 2048;
    c.buffer.out_size = 1024;
    c.task.stack_size = 5120;
    esp_mqtt_client_handle_t h = esp_mqtt_client_init(&c);
    if (!h) return;
    _client = h;
    esp_mqtt_client_register_event(h, MQTT_EVENT_ANY, (esp_event_handler_t)onMqtt, this);
    esp_mqtt_client_start(h);
}

void WifiLink::stopMqtt() {
    _mqttUp = false;
    if (!_client) return;
    esp_mqtt_client_destroy((esp_mqtt_client_handle_t)_client);     // ikut menghentikan
    _client = nullptr;
}

void WifiLink::radio(bool on) {
    if (on == _radio) return;
    _radio = on;
    if (on) {
        static bool once = false;
        if (!once) {
            once = true;
            WiFi.onEvent([](WiFiEvent_t, WiFiEventInfo_t i) { s_reason = i.wifi_sta_disconnected.reason; }, ARDUINO_EVENT_WIFI_STA_DISCONNECTED);
        }
        WiFi.persistent(false);
        WiFi.mode(WIFI_STA);
        WiFi.setSleep(true);            // hemat baterai, dan wajib saat Bluetooth juga menyala
        WiFi.setAutoReconnect(false);
        Serial.printf("[Wi-Fi] menyala, RAM sisa %u\n", ESP.getFreeHeap());
    } else {
        stopMqtt();
        WiFi.disconnect(true);
        WiFi.mode(WIFI_OFF);
        _step = IDLE;
        _now = "";
    }
}

void WifiLink::pause(bool v) {
    if (v == _paused) return;
    _paused = v;
    if (v) { radio(false); if (!_near) setState(WIFI_SEARCHING); }
    else { _next = millis(); _tries = 0; }
}

void WifiLink::retry(uint32_t now, bool soon) {
    static const uint16_t wait[] = {15, 30, 60, 120, 300};      // detik; di luar rumah makin jarang mencari
    _step = IDLE;
    _now = "";
    _next = now + (soon ? 3000 : wait[min<uint8_t>(_tries, 4)] * 1000UL);
    if (!soon) _tries++;
}

void WifiLink::startScan() {
    WiFi.scanDelete();
    WiFi.scanNetworks(true);
    _step = SCAN;
    _since = millis();
}

void WifiLink::scanned(int n) {
    if (_wantScan) {        // [2, sinyal, 1 = bersandi, nama...] per Wi-Fi, ditutup [3]
        _wantScan = false;
        for (int i = 0; i < n && i < 15; i++) {
            const String s = WiFi.SSID(i);
            if (!s.length()) continue;
            uint8_t b[36] = {2, (uint8_t)-WiFi.RSSI(i), (uint8_t)(WiFi.encryptionType(i) != WIFI_AUTH_OPEN)};
            memcpy(b + 3, s.c_str(), min<size_t>(s.length(), 32));
            if (_onState) _onState(b, 3 + min<size_t>(s.length(), 32));
        }
        const uint8_t end = 3;
        if (_onState) _onState(&end, 1);
    }
    if (_near) { WiFi.scanDelete(); _step = IDLE; return; }
    int best = -1, net = -1;
    for (int i = 0; i < n; i++)
        for (int k = 0; k < _count; k++)
            if (WiFi.SSID(i) == _ssid[k] && (best < 0 || WiFi.RSSI(i) > WiFi.RSSI(best))) { best = i; net = k; }
    WiFi.scanDelete();
    if (net < 0) { retry(millis(), false); if (_state != WIFI_BAD_PASSWORD) setState(_count ? WIFI_SEARCHING : WIFI_NONE); return; }
    s_reason = 0;
    _now = _ssid[net];
    WiFi.begin(_ssid[net].c_str(), _pass[net].length() ? _pass[net].c_str() : nullptr);
    _step = JOIN;
    _since = millis();
}

void WifiLink::update(uint32_t now) {
    answer();
    static uint32_t last = 0;
    if (_paused || now - last < 200) return;
    last = now;
    if ((!_count || _near) && !_wantScan && _step != SCAN) { radio(false); return; }
    if (!_radio) {
        if (ESP.getFreeHeap() < NEED_RAM) { _wantScan = false; setState(WIFI_NO_MEMORY); return; }
        radio(true);
    }
    switch (_step) {
        case IDLE:
            if (_wantScan || (_count && !_near && (int32_t)(now - _next) >= 0)) startScan();
            break;
        case SCAN: {
            const int n = WiFi.scanComplete();
            if (n >= 0) scanned(n);
            else if (n == WIFI_SCAN_FAILED || now - _since > 15000) scanned(0);
            break;
        }
        case JOIN:
            if (WiFi.status() == WL_CONNECTED) {
                _step = UP;
                _tries = 0;
                _since = now;
                setState(WIFI_JOINED);
                startMqtt();
            } else if (now - _since > 15000 || s_reason) {
                const uint8_t r = s_reason;
                const bool bad = r == WIFI_REASON_AUTH_FAIL || r == WIFI_REASON_4WAY_HANDSHAKE_TIMEOUT || r == WIFI_REASON_HANDSHAKE_TIMEOUT;
                if (!bad && now - _since < 15000 && r == WIFI_REASON_ASSOC_LEAVE) { s_reason = 0; break; }    // sisa pemutusan sebelumnya
                WiFi.disconnect();
                retry(now, false);
                setState(bad ? WIFI_BAD_PASSWORD : WIFI_SEARCHING);
            }
            break;
        case UP:
            if (WiFi.status() != WL_CONNECTED) { stopMqtt(); retry(now, true); setState(WIFI_SEARCHING); break; }
            if (_mqttUp) _since = now;
            if (_mqttUp && _state != WIFI_ONLINE) { setState(WIFI_ONLINE); send(0x05, _status, 2); }     // HP yang menunggu langsung berkenalan
            setState(_mqttUp ? WIFI_ONLINE : WIFI_JOINED);
            if (_wantScan) { stopMqtt(); WiFi.disconnect(); startScan(); }
            break;
    }
}
#endif

/// Balasan ping dikirim dari loop(), bukan dari task MQTT: nomor urutnya hanya disentuh satu task.
void WifiLink::answer() {
    if (!_pong) return;
    _pong = false;
    uint8_t b[13], info[9];
    memcpy(b, _pongOf, 8);
    b[8] = _status[0];
    b[9] = _status[1];
    b[10] = 1;
    DeviceId::info(info);
    b[11] = info[7];        // versi firmware: mayor, minor
    b[12] = info[8];
    send(LINK_PING, b, sizeof(b));
}
