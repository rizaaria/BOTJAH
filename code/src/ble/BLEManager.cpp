#include "BLEManager.h"
#include "../system/DeviceId.h"

void BLEManager::begin(void (*onVoice)(const uint8_t*, size_t), void (*onOta)(const uint8_t*, size_t)) {
    _onVoice = onVoice;
    _onOta = onOta;
    _queue = xQueueCreate(8, sizeof(BleEvent));
#ifndef BOTJAH_UJI
    const String name = DeviceId::bleName();
    NimBLEDevice::init(name.c_str());
    NimBLEDevice::setPower(6);
    NimBLEDevice::setMTU(BLE_MTU_SIZE);
    // Kunci identitas (ID) wajib ikut: HP mengganti alamat Bluetooth-nya terus, tanpa itu ia dianggap HP baru.
    NimBLEDevice::setSecurityAuth(true, true, true);
    NimBLEDevice::setSecurityIOCap(BLE_HS_IO_DISPLAY_ONLY);
    NimBLEDevice::setSecurityInitKey(BLE_SM_PAIR_KEY_DIST_ENC | BLE_SM_PAIR_KEY_DIST_ID);
    NimBLEDevice::setSecurityRespKey(BLE_SM_PAIR_KEY_DIST_ENC | BLE_SM_PAIR_KEY_DIST_ID);
    _server = NimBLEDevice::createServer();
    _server->setCallbacks(this, false);
    NimBLEService* s = _server->createService(BLE_SERVICE_UUID);
    // Aplikasi menulis "tanpa balasan", jadi WRITE_NR wajib ada di semua karakteristik
    const uint32_t W = NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR | NIMBLE_PROPERTY::WRITE_ENC | NIMBLE_PROPERTY::WRITE_AUTHEN,
                   R = NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::READ_ENC | NIMBLE_PROPERTY::READ_AUTHEN, N = NIMBLE_PROPERTY::NOTIFY;
    _time = add(s, BLE_CHAR_TIME_SYNC_UUID, W);
    _notif = add(s, BLE_CHAR_NOTIFICATION_UUID, W);
    _couple = add(s, BLE_CHAR_COUPLE_UUID, W | R | N);
    _status = add(s, BLE_CHAR_DEVICE_STATUS_UUID, R | N);
    _audio = add(s, BLE_CHAR_AUDIO_STREAM_UUID, W | N);
    _walkie = add(s, BLE_CHAR_WALKIE_CMD_UUID, W);
    _quick = add(s, BLE_CHAR_QUICK_ACTION_UUID, W | N);
    _alarm = add(s, BLE_CHAR_ALARM_SYNC_UUID, W);
    _settings = add(s, BLE_CHAR_SETTINGS_UUID, W | R);
    _look = add(s, BLE_CHAR_LOOK_UUID, W | R);
    _ota = add(s, BLE_CHAR_OTA_UUID, W | N);
    _otaData = add(s, BLE_CHAR_OTA_DATA_UUID, W);
    uint8_t info[9];
    DeviceId::info(info);
    // Satu-satunya yang terbuka: aplikasi memakainya untuk tahu alat ini meminta kode
    add(s, BLE_CHAR_INFO_UUID, NIMBLE_PROPERTY::READ)->setValue(info, sizeof(info));
    NimBLEAdvertising* a = NimBLEDevice::getAdvertising();
    a->addServiceUUID(BLE_SERVICE_UUID);
    a->enableScanResponse(true);
    a->setName(name.c_str());
#endif
}

NimBLECharacteristic* BLEManager::add(NimBLEService* s, const char* uuid, uint32_t props) {
    NimBLECharacteristic* c = s->createCharacteristic(uuid, props, 244);
    c->setCallbacks(this);
    return c;
}

void BLEManager::advertise() {
#ifndef BOTJAH_UJI
    NimBLEDevice::getAdvertising()->start();
#endif
}

void BLEManager::setOn(bool on) {
    if (on == _on) return;
    _on = on;
#ifndef BOTJAH_UJI
    if (on) { advertise(); return; }
    NimBLEDevice::getAdvertising()->stop();
    for (uint16_t h : _server->getPeerDevices()) _server->disconnect(h);
#endif
}

void BLEManager::post(BleEventType t, const uint8_t* d, size_t n) {
    BleEvent e;
    e.type = t;
    e.len = min(n, sizeof(e.data));
    if (e.len) memcpy(e.data, d, e.len);
    if (_queue) xQueueSend(_queue, &e, pdMS_TO_TICKS(50));
}

bool BLEManager::poll(BleEvent& e) { return _queue && xQueueReceive(_queue, &e, 0) == pdTRUE; }

/// Belum dianggap terhubung: tunggu sampai lolos kode
void BLEManager::onConnect(NimBLEServer*, NimBLEConnInfo& c) { _since = millis(); _peer = c.getConnHandle(); }

uint32_t BLEManager::onPassKeyDisplay() {
    const uint32_t k = esp_random() % 1000000;      // baru tiap kali, tidak pernah dipakai ulang
    post(BLE_EV_PASSKEY, (const uint8_t*)&k, 4);
    return k;
}

void BLEManager::onAuthenticationComplete(NimBLEConnInfo& c) {
    if (!trusted(c.isEncrypted(), c.isAuthenticated())) {     // kode salah, atau HP meminta pairing tanpa kode
        _server->disconnect(c.getConnHandle());
        return;
    }
    if (_connected) return;
    _connected = true;
    post(BLE_EV_CONNECTED);
}

void BLEManager::update(uint32_t now) {
    if (_peer != NO_PEER && !_connected && (int32_t)(now - _since) >= (int32_t)BLE_PAIR_MS) { _since = now; dropPeer(); }
}

void BLEManager::dropPeer() {
#ifdef BOTJAH_UJI
    ujiPutus = true;
#else
    if (_peer != NO_PEER) _server->disconnect(_peer);
#endif
}

int BLEManager::phones() const {
#ifdef BOTJAH_UJI
    return ujiHp;
#else
    return NimBLEDevice::getNumBonds();
#endif
}

void BLEManager::forgetPhones() {
#ifdef BOTJAH_UJI
    ujiHp = 0;
#else
    NimBLEDevice::deleteAllBonds();     // HP yang sedang tersambung ikut diputus
#endif
}

void BLEManager::onDisconnect(NimBLEServer*, NimBLEConnInfo&, int) {
    _connected = false;
    _peer = NO_PEER;
    post(BLE_EV_DISCONNECTED);
    if (_on) advertise();
}

void BLEManager::onSubscribe(NimBLECharacteristic* c, NimBLEConnInfo&, uint16_t v) {
    if (c == _status && v) post(BLE_EV_STATUS_WANTED);
}

void BLEManager::onWrite(NimBLECharacteristic* c, NimBLEConnInfo&) {
    const NimBLEAttValue v = c->getValue();
    const uint8_t* d = v.data();
    const size_t n = v.size();
    if (!n || !_connected) return;
    if (c == _otaData) { if (_onOta) _onOta(d, n); }
    else if (c == _audio) { if (_onVoice) _onVoice(d, n); }
    else if (c == _time) post(BLE_EV_TIME, d, n);
    else if (c == _notif) post(BLE_EV_NOTIF, d, n);
    else if (c == _couple || c == _quick) post(BLE_EV_COUPLE, d, n);
    else if (c == _walkie) post(BLE_EV_WALKIE, d, n);
    else if (c == _alarm) post(BLE_EV_ALARM, d, n);
    else if (c == _settings) post(BLE_EV_SETTINGS, d, n);
    else if (c == _look) post(BLE_EV_LOOK, d, n);
    else if (c == _ota) post(BLE_EV_OTA, d, n);
}

/// Antrean radio bisa penuh sesaat: coba lagi maks 20 ms (penampung mic 120 ms, jadi suara tidak terputus).
bool BLEManager::notify(NimBLECharacteristic* c, const uint8_t* d, size_t n) {
    for (int i = 0; _connected && c && i < 5; i++) {
        if (c->notify(d, n)) return true;
        delay(4);
    }
    return false;
}

void BLEManager::sendEvent(const uint8_t* d, size_t n) {
#ifdef BOTJAH_UJI
    if (_connected) memcpy(ujiEvent, d, min(n, sizeof(ujiEvent)));
#endif
    notify(_quick, d, n);
}

void BLEManager::sendVoiceStart() {
    const uint8_t e = DEV_EV_VOICE_START;
    _voiceBytes = 0;
    sendEvent(&e, 1);
}

void BLEManager::sendVoice(const uint8_t* d, size_t n) {
    _voiceBytes += n;       // dihitung walau gagal terkirim, supaya aplikasi tahu ada yang hilang
#ifdef BOTJAH_UJI
    ujiVoice += n;
#endif
    notify(_audio, d, n);
}

void BLEManager::sendVoiceEnd() {
    const uint8_t e[4] = {DEV_EV_VOICE_END, (uint8_t)_voiceBytes, (uint8_t)(_voiceBytes >> 8), (uint8_t)(_voiceBytes >> 16)};
    sendEvent(e, 4);
}

void BLEManager::sendStatus(uint8_t battery, uint8_t mood) {
    if (!_status) return;
    const uint8_t p[2] = {battery, mood};
    _status->setValue(p, 2);
    if (_connected) _status->notify();
}

void BLEManager::setLevels(uint8_t brightness, uint8_t volume) {
    const uint8_t p[2] = {brightness, volume};
    if (_settings) _settings->setValue(p, 2);
}

void BLEManager::setLook(const uint8_t look[3]) {
    const uint8_t p[4] = {1, look[0], look[1], look[2]};
    if (_look) _look->setValue(p, 4);
}

void BLEManager::sendOta(uint8_t code, uint32_t offset) {
#ifdef BOTJAH_UJI
    ujiOta = code; ujiOtaOffset = offset;
#endif
    const uint8_t p[5] = {code, (uint8_t)offset, (uint8_t)(offset >> 8), (uint8_t)(offset >> 16), (uint8_t)(offset >> 24)};
    notify(_ota, p, sizeof(p));
}
