#ifndef BLE_MANAGER_H
#define BLE_MANAGER_H
#include <Arduino.h>
#include <NimBLEDevice.h>
#include "config.h"

enum BleEventType : uint8_t {
    BLE_EV_CONNECTED, BLE_EV_DISCONNECTED, BLE_EV_STATUS_WANTED,
    BLE_EV_TIME, BLE_EV_NOTIF, BLE_EV_COUPLE, BLE_EV_WALKIE, BLE_EV_ALARM, BLE_EV_SETTINGS, BLE_EV_LOOK, BLE_EV_OTA, BLE_EV_WIFI,
    BLE_EV_PASSKEY,     // [kode 4 byte, kecil dulu]: tampilkan di layar
};
/// Alat -> aplikasi lewat karakteristik quick action. 0-2 = pelukan, cubitan, mood ring.
enum : uint8_t { DEV_EV_VOICE_START = 0x10, DEV_EV_VOICE_END = 0x11, DEV_EV_VOICE_STOP = 0x12, DEV_EV_VOW = 0x13, DEV_EV_LISTEN = 0x14 };   // END diikuti jumlah byte suara (3 byte, kecil dulu)
struct BleEvent { BleEventType type; uint8_t len; uint8_t data[200]; };

/// HP baru harus memasukkan 6 angka yang tampil di layar, sekali saja. Kuncinya disimpan di alat (maks 3 HP,
/// yang terlama diganti). Sebelum lolos, HP hanya bisa membaca kode alat dan versi firmware.
///
/// NimBLE menjalankan callback di task lain. Semua perintah dimasukkan ke antrean dan
/// diproses di loop(), jadi layar dan data tidak diubah dari dua task sekaligus.
class BLEManager : public NimBLEServerCallbacks, public NimBLECharacteristicCallbacks {
public:
    void begin(void (*onVoice)(const uint8_t*, size_t), void (*onOta)(const uint8_t*, size_t), bool radio);     // radio = false: mode Wi-Fi, Bluetooth tidak dinyalakan
    bool poll(BleEvent& e);
    void setOn(bool on);
    bool isOn() const { return _on; }
    /// true hanya bila HP sudah lolos kode dan sambungannya terenkripsi
    bool connected() const { return _connected; }
    void update(uint32_t now);      // putuskan HP yang tidak kunjung memasukkan kode
    void dropPeer();
    int phones() const;             // HP yang terdaftar
    void forgetPhones();
    void sendCoupleAction(uint8_t type) { sendEvent(&type, 1); }
    void sendVoiceStart();
    void sendVoice(const uint8_t* d, size_t n);
    void sendVoiceEnd();
    void sendVoiceStop() { const uint8_t e = DEV_EV_VOICE_STOP; sendEvent(&e, 1); }     // jangan lanjutkan bicara
    void sendVow() { const uint8_t e = DEV_EV_VOW; sendEvent(&e, 1); }                  // kedua telinga sudah ditahan
    void sendListen() { const uint8_t e = DEV_EV_LISTEN; sendEvent(&e, 1); }            // putar suara teman
    void sendWifi(const uint8_t* d, size_t n);
    void postKind(uint8_t kind, const uint8_t* d, size_t n);                            // kiriman dari internet
#ifdef BOTJAH_UJI
    void ujiSambung(bool on) { _connected = on; }
    int ujiHp = 0; bool ujiPutus = false;
    static bool ujiLolos(bool enc, bool auth) { return trusted(enc, auth); }
    void ujiTamu(uint32_t t) { _since = t; _peer = 1; }
    uint8_t ujiEvent[4] = {}; size_t ujiVoice = 0; uint8_t ujiOta = 0; uint32_t ujiOtaOffset = 0;
#endif
    void sendStatus(uint8_t battery, uint8_t mood);
    void setLevels(uint8_t brightness, uint8_t volume);
    void setLook(const uint8_t look[3]);
    void sendOta(uint8_t code, uint32_t offset);

    void onConnect(NimBLEServer*, NimBLEConnInfo&) override;
    void onDisconnect(NimBLEServer*, NimBLEConnInfo&, int) override;
    uint32_t onPassKeyDisplay() override;
    void onAuthenticationComplete(NimBLEConnInfo&) override;
    void onWrite(NimBLECharacteristic*, NimBLEConnInfo&) override;
    void onSubscribe(NimBLECharacteristic*, NimBLEConnInfo&, uint16_t) override;
    void post(BleEventType t, const uint8_t* d = nullptr, size_t n = 0);     // masukkan ke antrean
private:
    static bool trusted(bool encrypted, bool authenticated) { return encrypted && authenticated; }
    void advertise();
    void sendEvent(const uint8_t* d, size_t n, bool near = false);
    bool notify(NimBLECharacteristic* c, const uint8_t* d, size_t n);
    uint32_t _voiceBytes = 0;
    NimBLECharacteristic* add(NimBLEService* s, const char* uuid, uint32_t props);
    void (*_onVoice)(const uint8_t*, size_t) = nullptr;
    void (*_onOta)(const uint8_t*, size_t) = nullptr;
    QueueHandle_t _queue = nullptr;
    NimBLEServer* _server = nullptr;
    NimBLECharacteristic *_time = nullptr, *_notif = nullptr, *_couple = nullptr, *_status = nullptr, *_audio = nullptr,
                         *_walkie = nullptr, *_quick = nullptr, *_alarm = nullptr, *_settings = nullptr, *_look = nullptr,
                         *_ota = nullptr, *_otaData = nullptr, *_wifi = nullptr;
    static constexpr uint16_t NO_PEER = 0xFFFF;
    bool _voiceNear = true;      // rekaman yang sedang berjalan lewat Bluetooth
    volatile uint16_t _peer = NO_PEER;
    volatile uint32_t _since = 0;
    bool _radio = false;
    volatile bool _on = false, _connected = false;
};
#endif
