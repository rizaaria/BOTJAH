#ifndef OTA_MANAGER_H
#define OTA_MANAGER_H
#include <Arduino.h>
#include <esp_ota_ops.h>
#include <mbedtls/sha256.h>
#include "config.h"

/// Jawaban ke aplikasi: [kode, posisi 4 byte (kecil dulu)]
enum OtaReply : uint8_t {
    OTA_OK = 1,             // kirim mulai dari posisi ini
    OTA_DONE = 2,           // lengkap dan sah, alat menyala ulang
    OTA_ERR_SIGNATURE = 0x81, OTA_ERR_VERSION, OTA_ERR_BATTERY, OTA_ERR_FLASH, OTA_ERR_HASH, OTA_ERR_SIZE, OTA_ERR_STOPPED, OTA_ERR_ALARM,
};

/// Update firmware lewat Bluetooth.
/// Perintah: [1][kepala 108 byte] = mulai, [2] = batal.
/// Kepala  : "BJFW", format 1, mayor, minor, 0, ukuran (4), SHA-256 isi (32), tanda tangan ECDSA P-256 atas 44 byte pertama (64).
/// Isi dikirim per blok 4 KB. Aplikasi menunggu OTA_OK sebelum blok berikutnya, dan mengulang blok bila tidak dijawab.
/// Berkas dibuat oleh tools/rilis_firmware.py.
class OtaManager {
public:
    static constexpr size_t HEADER = 108, SIGNED = 44, BLOCK = 4096;
    void begin(void (*reply)(OtaReply, uint32_t)) { _reply = reply; }
    void command(const uint8_t* d, size_t n, OtaReply block = OTA_OK);     // dari loop()
    void data(const uint8_t* d, size_t n);                                 // dari task Bluetooth
    void update();                                                         // dari loop()
    void cancel() { if (_active && !_restartAt) fail(OTA_ERR_STOPPED); }
    bool active() const { return _active; }
    uint8_t percent() const { return _size ? (uint64_t)_offset * 100 / _size : 0; }
    static bool verify(const uint8_t* header, const uint8_t key[65]);
    static void confirm();      // firmware ini sehat, jangan kembali ke yang lama
#ifdef BOTJAH_UJI
    const uint8_t* ujiKey = nullptr;
    void ujiReset() { _active = false; _restartAt = 0; }
#endif
private:
    void fail(OtaReply r);
    void finish();
    void (*_reply)(OtaReply, uint32_t) = nullptr;
    uint8_t* _buf = nullptr;    // dipakai task Bluetooth, jadi tidak pernah dilepas sesudah dibuat
    volatile bool _active = false, _full = false, _again = false;
    volatile size_t _fill = 0;
    volatile uint32_t _lastData = 0;
    uint32_t _offset = 0, _size = 0, _restartAt = 0;
    uint8_t _hash[32];
    esp_ota_handle_t _handle = 0;
    const esp_partition_t* _part = nullptr;
    mbedtls_sha256_context _sha;
};
#endif
