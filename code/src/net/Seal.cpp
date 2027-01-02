#include "Seal.h"
#include <esp_random.h>
#include <mbedtls/gcm.h>
#include <mbedtls/sha256.h>

void Seal::newSession() {
    esp_fill_random(_session, 8);
    _n = 0;
    memset(_phones, 0, sizeof(_phones));
}

String Seal::topic(char dir) const {
    uint8_t b[45], h[32];
    memcpy(b, "botjah-alat-1", 13);
    memcpy(b + 13, _key, 32);
    mbedtls_sha256(b, sizeof(b), h, 0);
    char s[48];
    int n = snprintf(s, sizeof(s), "botjah1/d/");
    for (int i = 0; i < 16; i++) n += snprintf(s + n, sizeof(s) - n, "%02x", h[i]);
    snprintf(s + n, sizeof(s) - n, "/%c", dir);
    return s;
}

size_t Seal::encrypt(const uint8_t key[32], char dir, const uint8_t* plain, size_t n, uint8_t* out) {
    out[0] = 1;
    esp_fill_random(out + 1, 12);
    mbedtls_gcm_context g;
    mbedtls_gcm_init(&g);
    const bool ok = !mbedtls_gcm_setkey(&g, MBEDTLS_CIPHER_ID_AES, key, 256) &&
                    !mbedtls_gcm_crypt_and_tag(&g, MBEDTLS_GCM_ENCRYPT, n, out + 1, 12, (const uint8_t*)&dir, 1, plain, out + 13, 16, out + 13 + n);
    mbedtls_gcm_free(&g);
    return ok ? n + EXTRA : 0;
}

bool Seal::decrypt(const uint8_t key[32], char dir, uint8_t* p, size_t n) {
    if (n <= EXTRA || p[0] != 1) return false;
    const size_t m = n - EXTRA;
    mbedtls_gcm_context g;
    mbedtls_gcm_init(&g);
    const bool ok = !mbedtls_gcm_setkey(&g, MBEDTLS_CIPHER_ID_AES, key, 256) &&
                    !mbedtls_gcm_auth_decrypt(&g, m, p + 1, 12, (const uint8_t*)&dir, 1, p + 13 + m, 16, p + 13, p + 13);
    mbedtls_gcm_free(&g);
    return ok;
}

size_t Seal::seal(uint8_t kind, const uint8_t* d, size_t n, uint8_t* out, size_t cap) {
    if (n + TO_PHONE + EXTRA > cap) return 0;
    uint8_t* plain = (uint8_t*)malloc(n + TO_PHONE);
    if (!plain) return 0;
    _n++;
    memcpy(plain, _session, 8);
    for (int i = 0; i < 4; i++) plain[8 + i] = _n >> (24 - i * 8);
    plain[12] = kind;
    if (n) memcpy(plain + 13, d, n);
    const size_t r = encrypt(_key, 'h', plain, n + TO_PHONE, out);
    free(plain);
    return r;
}

bool Seal::open(uint8_t* p, size_t n, uint8_t& kind, const uint8_t*& body, size_t& len) {
    if (n < TO_DEVICE + EXTRA || !decrypt(_key, 'a', p, n)) return false;
    const uint8_t* b = p + 13;
    kind = b[20];
    body = b + TO_DEVICE;
    len = n - EXTRA - TO_DEVICE;
    if (kind == LINK_PING) return true;
    if (memcmp(b, _session, 8)) return false;
    uint32_t id = 0;
    uint64_t no = 0;
    for (int i = 0; i < 4; i++) id = id << 8 | b[8 + i];
    for (int i = 0; i < 8; i++) no = no << 8 | b[12 + i];
    Phone* f = nullptr;
    for (auto& x : _phones) if (x.used && x.id == id) f = &x;
    if (!f) {       // maksimal 4 HP per sesi; yang kelima ditolak, supaya catatan nomornya tidak pernah hilang
        for (auto& x : _phones) if (!x.used) { f = &x; break; }
        if (!f) return false;
        f->id = id;
        f->last = 0;
        f->used = 1;
    }
    if (no <= f->last) return false;
    f->last = no;
    return true;
}
