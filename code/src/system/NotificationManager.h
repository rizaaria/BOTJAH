#ifndef NOTIFICATION_MANAGER_H
#define NOTIFICATION_MANAGER_H
#include <Arduino.h>

/// Satu popup di layar; yang baru menggantikan yang lama. (Riwayat ada di aplikasi.)
class NotificationManager {
public:
    void push(const String& title, const String& message);
    /// [panjang judul][judul][pesan] dari aplikasi
    bool pushFromApp(const uint8_t* d, size_t len);
    /// Sambungan pesan panjang: [255][lanjutan]
    bool append(const uint8_t* d, size_t len);
    /// Halaman berikutnya; false bila sudah halaman terakhir
    bool next(uint32_t now);
    void setPages(uint8_t n) const { _pages = n; }       // dihitung saat digambar
    bool active() const { return _active; }
    void dismiss() { _active = false; }
    void update(uint32_t now);
    const String& title() const { return _title; }
    const String& message() const { return _message; }
    /// Pesan panjang tampil lebih lama supaya semua halamannya terbaca
    uint32_t duration() const;
    uint8_t page(uint32_t now) const;
    uint8_t serial() const { return _serial; }
    static String clean(const uint8_t* d, size_t len);   // buang emoji & huruf yang tidak ada di font
private:
    String _title, _message;
    uint32_t _start = 0;
    uint8_t _serial = 0;
    mutable uint8_t _pages = 0;
    bool _active = false;
};
#endif
