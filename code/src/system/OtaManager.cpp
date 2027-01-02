#include "OtaManager.h"
#include "OtaKey.h"
#include "Board.h"
#include <mbedtls/ecdsa.h>

// Arduino biasanya langsung menganggap firmware baru sehat. Ditunda sampai benar-benar berjalan (lihat update()).
extern "C" bool verifyRollbackLater() { return true; }

void OtaManager::confirm() {
    esp_ota_img_states_t s;
    if (esp_ota_get_state_partition(esp_ota_get_running_partition(), &s) == ESP_OK && s == ESP_OTA_IMG_PENDING_VERIFY)
        esp_ota_mark_app_valid_cancel_rollback();
}

bool OtaManager::verify(const uint8_t* h, const uint8_t key[65]) {
    uint8_t hash[32];
    if (memcmp(h, "BJFW\x01", 5) || h[7] || mbedtls_sha256(h, SIGNED, hash, 0)) return false;
    mbedtls_ecp_group g;
    mbedtls_ecp_point q;
    mbedtls_mpi r, s;
    mbedtls_ecp_group_init(&g);
    mbedtls_ecp_point_init(&q);
    mbedtls_mpi_init(&r);
    mbedtls_mpi_init(&s);
    const bool ok = !mbedtls_ecp_group_load(&g, MBEDTLS_ECP_DP_SECP256R1) && !mbedtls_ecp_point_read_binary(&g, &q, key, 65)
        && !mbedtls_ecp_check_pubkey(&g, &q)
        && !mbedtls_mpi_read_binary(&r, h + SIGNED, 32) && !mbedtls_mpi_read_binary(&s, h + SIGNED + 32, 32)
        && !mbedtls_ecdsa_verify(&g, hash, sizeof(hash), &q, &r, &s);
    mbedtls_mpi_free(&s);
    mbedtls_mpi_free(&r);
    mbedtls_ecp_point_free(&q);
    mbedtls_ecp_group_free(&g);
    return ok;
}

void OtaManager::command(const uint8_t* d, size_t n, OtaReply block) {
    if (!n || _restartAt) return;
    if (d[0] == 2) { cancel(); return; }
    if (d[0] != 1) return;
    if (_active) fail(OTA_ERR_STOPPED);
    const uint8_t* h = d + 1;
    const uint8_t* key = OTA_PUBLIC_KEY;
#ifdef BOTJAH_UJI
    if (ujiKey) key = ujiKey;
#endif
    if (n != HEADER + 1 || !verify(h, key)) { _reply(OTA_ERR_SIGNATURE, 0); return; }
    // Versi lama yang sah pun ditolak, supaya celah lama tidak bisa dipasang kembali
    const int now = atoi(FIRMWARE_VERSION) * 256 + atoi(strchr(FIRMWARE_VERSION, '.') + 1);
    if (h[5] * 256 + h[6] <= now) { _reply(OTA_ERR_VERSION, 0); return; }
    if (block != OTA_OK) { _reply(block, 0); return; }
    memcpy(&_size, h + 8, 4);
    memcpy(_hash, h + 12, 32);
    _part = esp_ota_get_next_update_partition(nullptr);
    if (!_part || !_size || _size > _part->size) { _reply(OTA_ERR_SIZE, 0); return; }
    if (!_buf) _buf = (uint8_t*)malloc(BLOCK);
    if (!_buf || esp_ota_begin(_part, OTA_WITH_SEQUENTIAL_WRITES, &_handle) != ESP_OK) { _reply(OTA_ERR_FLASH, 0); return; }
    mbedtls_sha256_init(&_sha);
    mbedtls_sha256_starts(&_sha, 0);
    _offset = 0;
    _fill = 0;
    _full = false;
    _again = false;
    _lastData = millis();
    _active = true;
    _reply(OTA_OK, 0);
}

/// Hanya mengisi penampung. Selama _full, penampung milik loop().
void OtaManager::data(const uint8_t* d, size_t n) {
    if (!_active || _full || _restartAt || n < 5) return;
    uint32_t at;
    memcpy(&at, d, 4);
    const uint32_t want = _offset + _fill;
    const size_t block = min((uint32_t)BLOCK, _size - _offset);
    if (at < want && !_fill) _again = true;     // jawaban terakhir tidak sampai ke aplikasi
    if (at != want) return;
    n = min(n - 4, block - _fill);
    memcpy(_buf + _fill, d + 4, n);
    _lastData = millis();
    _fill = _fill + n;
    if (_fill == block) _full = true;
}

void OtaManager::update() {
    static bool confirmed = false;
    if (!confirmed && millis() > OTA_CONFIRM_MS) { confirmed = true; confirm(); }
    if (_restartAt) {
        if ((int32_t)(millis() - _restartAt) >= 0) ESP.restart();
        return;
    }
    if (!_active) return;
    if (_full) {
        const size_t n = _fill;
        if (esp_ota_write(_handle, _buf, n) != ESP_OK) { fail(OTA_ERR_FLASH); return; }
        mbedtls_sha256_update(&_sha, _buf, n);
        _offset += n;
        _fill = 0;
        _again = false;
        if (_offset == _size) { finish(); return; }
        _full = false;
        _reply(OTA_OK, _offset);
    } else if (_again) {
        _again = false;
        _reply(OTA_OK, _offset);
    } else if (millis() - _lastData > OTA_TIMEOUT_MS) fail(OTA_ERR_STOPPED);
}

void OtaManager::finish() {
    uint8_t h[32];
    mbedtls_sha256_finish(&_sha, h);
    if (memcmp(h, _hash, 32)) { fail(OTA_ERR_HASH); return; }
    const esp_err_t e = esp_ota_end(_handle);       // juga memeriksa bentuk berkasnya
    _handle = 0;
    if (e != ESP_OK || esp_ota_set_boot_partition(_part) != ESP_OK) { fail(OTA_ERR_FLASH); return; }
    Board::updated();
    _restartAt = (millis() + 1500) | 1;             // beri waktu jawaban sampai ke aplikasi
    _reply(OTA_DONE, _offset);
}

void OtaManager::fail(OtaReply r) {
    _active = false;
    if (_handle) esp_ota_abort(_handle);
    _handle = 0;
    mbedtls_sha256_free(&_sha);
    _reply(r, _offset);
}
