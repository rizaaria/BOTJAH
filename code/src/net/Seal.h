#ifndef SEAL_H
#define SEAL_H
#include <Arduino.h>

/// Amplop terenkripsi antara HP dan alat lewat internet (AES-256-GCM). Kuncinya dibuat alat dan hanya dibaca HP
/// yang sudah lolos kode lewat Bluetooth, jadi perantara tidak bisa membaca, memalsukan, atau mengulang isinya.
///   paket : [1][acak 12][isi terenkripsi][tanda 16], arah 'a' = ke alat, 'h' = ke HP
///   ke alat: [sesi 8][HP 4][nomor 8][jenis][isi]   ke HP: [sesi 8][nomor 4][jenis][isi]
/// Sesi baru tiap tersambung dan nomor selalu naik: rekaman kiriman lama ditolak. LINK_PING boleh tanpa sesi.
enum : uint8_t { LINK_PING = 0x01, LINK_KEEP = 0x0F };     // jenis lain = angka akhir UUID karakteristiknya

class Seal {
public:
    static const size_t TO_DEVICE = 21, TO_PHONE = 13, EXTRA = 1 + 12 + 16;
    void setKey(const uint8_t k[32]) { memcpy(_key, k, 32); }
    const uint8_t* key() const { return _key; }
    void newSession();
    String topic(char dir) const;       // botjah1/d/<sidik kunci>/a atau /h
    /// Mengembalikan panjang paket, 0 = gagal. out minimal n + TO_PHONE + EXTRA.
    size_t seal(uint8_t kind, const uint8_t* d, size_t n, uint8_t* out, size_t cap);
    /// Membuka di tempat. false = bukan dari HP yang sah, atau pengulangan.
    bool open(uint8_t* p, size_t n, uint8_t& kind, const uint8_t*& body, size_t& len);
    /// Dipakai dua sisi; HP punya versi Dart yang sama.
    static size_t encrypt(const uint8_t key[32], char dir, const uint8_t* plain, size_t n, uint8_t* out);
    static bool decrypt(const uint8_t key[32], char dir, uint8_t* p, size_t n);
    const uint8_t* session() const { return _session; }
private:
    struct Phone { uint32_t id; uint64_t last; uint32_t used; } _phones[4] = {};
    uint8_t _key[32] = {}, _session[8] = {};
    uint32_t _n = 0;
};
#endif
