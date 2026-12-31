# Dokumen MVP v1.0 — Smart Face Companion Device

## 1. Ringkasan Proyek

Perangkat companion kecil terinspirasi dari Espressif EchoEar, disederhanakan agar hemat biaya dan hemat daya. Fungsi utama: menampilkan ekspresi wajah animatif, jam, alarm/timer, pencatat repetisi olahraga, indikator baterai, notifikasi HP, chart harga emas real-time, dan fitur "couple" (notifikasi antar dua device berpasangan). Juga berfungsi sebagai kartu e-toll/e-money tertanam.

Tersedia dalam dua varian bentuk casing (bulat & kotak) dengan mounting yang bisa dilepas-pasang (meja, dashboard mobil, gantungan kunci).

---

## 2. Bill of Materials (BOM)

| No | Komponen | Spesifikasi | Keterangan |
|---|---|---|---|
| 1 | MCU | ESP32-C3 SuperMini | Dipilih karena harga (~Rp30rb), BLE 5.0, cukup untuk kebutuhan tanpa audio input |
| 2 | LCD (varian bulat) | GC9A01, 1.28", 240×240, SPI | RST hardwired ke 3.3V, BLK hardwired ke 3.3V |
| 2b | LCD (varian kotak) | ST7789, 1.3", IPS TFT, 240×240, SPI | Pin identik dengan GC9A01 (MOSI/SCK/CS/DC) |
| 3 | RTC | DS1307 | Butuh **I2C level shifter (BSS138)** karena chip ini 5V, bus utama 3,3V. Baterai cadangan CR2032 (cek & nonaktifkan trickle-charge kalau breakout board masih untuk baterai rechargeable) |
| 4 | Motion sensor | MPU6050 | I2C, dibaca via polling (tanpa pin INT, untuk hemat GPIO) |
| 5 | Baterai | LiPo 3,7V 550mAh, 2×3cm | Diturunkan dari rencana 800mAh untuk hemat ukuran/biaya |
| 6 | Charging | TP4056, USB Type-C | — |
| 7 | Step-up | Boost converter LiPo → 5V stabil | **Wajib pakai fixed-5V** (bukan adjustable multi-voltage) untuk hindari risiko default 12V. Diverifikasi pakai multimeter sebelum disambung ke board |
| 8 | Speaker | 2W, 8Ω, 28mm | Output saja, untuk alarm/notifikasi bunyi |
| 9 | Amplifier audio | MAX98357A | I2S, TX only (tanpa mic) |
| 10 | Tombol | Tactile switch 6x5x5mm ×3 | UP, DOWN, SELECT |
| 11 | Switch power | Slide/recessed switch | Di jalur baterai → boost converter (bukan lewat GPIO, bukan di jalur baterai → TP4056) |
| 12 | I2C level shifter | Modul BSS138 bidirectional | Jembatani bus 3,3V (ESP32, MPU6050) ke DS1307 (5V) |
| 13 | Kartu pembayaran | Kartu e-money/e-toll asli milik sendiri | Ditanam pasif di casing, **bukan hasil clone** |
| 14 | Mounting | Magnet neodymium kecil (backplate) | Untuk sistem lepas-pasang antar jenis dudukan |
| 15 | Enclosure | 3D print, 2 varian | Bulat & kotak, dengan slot magnet mounting |

---

## 3. Peta Pin — ESP32-C3 SuperMini (13 dari 13 GPIO terpakai)

| GPIO | Fungsi | Keterangan |
|---|---|---|
| GPIO0 | ADC — voltage divider baterai | 100kΩ + 100kΩ + kapasitor 100nF, resistor toleransi 1% disarankan |
| GPIO1 | I2C SDA (RTC via level shifter + MPU6050) | Bus bareng |
| GPIO2 | I2C SCL (RTC via level shifter + MPU6050) | Strapping pin, aman karena idle HIGH via pull-up |
| GPIO3 | LCD MOSI | SPI ke LCD |
| GPIO4 | LCD SCK | SPI clock |
| GPIO5 | LCD CS | Chip select |
| GPIO6 | LCD DC | Data/command |
| GPIO7 | I2S BCLK | Ke MAX98357A |
| GPIO8 | Tombol DOWN | Strapping pin — jangan ditekan saat power-on/flashing |
| GPIO9 | Tombol UP | Berimpit dengan tombol BOOT bawaan board, aktif LOW |
| GPIO10 | I2S LRC (WS) | Ke MAX98357A |
| GPIO20 | I2S DIN | Ke MAX98357A (pakai pin UART0 RX — Serial debug tetap via native USB CDC) |
| GPIO21 | Tombol SELECT | Pakai pin UART0 TX |

**Hardwired (di luar GPIO):**
- LCD RST → 3,3V langsung (soft-reset command sudah cukup, tanpa RC network)
- LCD BLK → 3,3V langsung (backlight selalu menyala penuh)
- Power on/off → switch mekanik fisik di jalur baterai→boost, di luar kendali software

**Catatan:** Budget pin sudah pas tanpa sisa. Penambahan hardware baru (misal kompas) butuh pin ekstra dan **sengaja tidak dimasukkan ke MVP v1.0** karena alasan ini.

---

## 4. Arsitektur Sistem

```
Device 1                                          Device 2
(ESP32-C3, LCD, RTC, MPU6050, speaker)             (sama)
     |  BLE (on-demand, tombol khusus)                  |  BLE
     v                                                    v
  Phone 1 (app) <---- Internet (push/API) ----> Phone 2 (app)
     |                                                    |
     +-- Notification listener (Android) / ANCS (iOS)
     +-- Fetch harga emas dari API finansial
     +-- Sinkronisasi waktu RTC
     +-- Relay fitur couple (Firebase Cloud Functions + FCM/APNs)
     +-- Riwayat & grafik rep olahraga
```

Device **tidak** terhubung WiFi/internet langsung — semua data eksternal (notifikasi, harga emas, waktu, relay couple) lewat HP via BLE, yang hanya aktif saat dinyalakan manual lewat tombol (auto-timeout ~30–60 detik tanpa koneksi).

---

## 5. Fitur di Device (mandiri, tanpa HP)

| Fitur | Detail |
|---|---|
| Ekspresi wajah animatif | 10 state (senang, senang sekali, sedih, marah, kesal, pusing, bingung, ngantuk, tidur, idle), dari file GIF dikonversi ke .cpp, dirender via `lv_gif` (LVGL), disusun berlapis (background/mata/mulut) untuk hemat flash |
| Mood engine lokal | Ekspresi berubah otomatis berdasar waktu, level baterai, lama tidak berinteraksi — logika rule-based, bukan AI berat |
| Jam | Dari RTC DS1307 |
| Alarm & timer | Bunyi via speaker + MAX98357A |
| Menu navigasi | UP/DOWN/SELECT — isi menu belum final (kandidat: ganti ekspresi manual, mute, koneksi BLE) |
| Indikator baterai | Ikon di layar dari pembacaan ADC + voltage divider |
| LED charging | Bawaan modul TP4056, independen dari ESP32 |
| Kartu e-money | Tertanam pasif, berfungsi tanpa daya elektronik |

## 6. Fitur di Device, Data dari Aplikasi (butuh BLE aktif)

| Fitur | Alur |
|---|---|
| Notifikasi HP | App forward notifikasi → BLE → tampil di layar |
| Chart harga emas real-time | App fetch dari API finansial → kirim berkala via BLE → device gambar sparkline/chart (LVGL chart widget) |
| Fitur couple | Long-press SELECT di Device 1 → BLE ke Phone 1 → cloud relay → Phone 2 → BLE ke Device 2 → Device 2 tampilkan ekspresi + bunyi respons |
| Sinkronisasi waktu | RTC di-set otomatis dari waktu HP setiap BLE connect |
| Catatan olahraga | User input manual jumlah rep/set di app (bukan deteksi otomatis) → sync via BLE → device tampilkan sebagai pengingat |

## 7. Fitur di Aplikasi (Android & iOS)

- Pairing device + link akun pasangan (untuk fitur couple)
- Notification listener: Android (`NotificationListenerService`, pilih aplikasi mana yang di-forward), iOS (setup ANCS)
- Fetch & kirim harga emas real-time secara berkala
- Input manual catatan olahraga (rep/set sebagai pengingat, bukan deteksi otomatis) + riwayat/grafik progress dari waktu ke waktu
- Pengaturan device: kecerahan (via software dimming jika nanti ditambahkan), mute, dll
- (Cadangan masa depan) Pemanggilan API AI untuk fitur chat/personality — device hanya jadi layar penampil hasil

---

## 8. Keputusan Desain Kunci & Alasannya

| Keputusan | Alasan |
|---|---|
| Tanpa touchscreen, pakai 3 tombol fisik | Hemat pin & biaya, lebih reliable untuk pemakaian outdoor/keychain |
| Tanpa WiFi/NTP | Hemat daya signifikan; waktu dari RTC + sync manual via BLE saat connect ke HP |
| Tanpa mic (voice command didrop) | ESP32-C3 tidak punya AI acceleration; ESP-SR MultiNet officially tidak dukung Bahasa Indonesia; hemat daya & pin |
| Speaker tetap ada | Untuk alarm/notifikasi bunyi saja, bukan voice interaction |
| ESP32-C3 SuperMini dipilih atas S3 | Lebih murah, cukup untuk kebutuhan tanpa audio input/AI lokal berat |
| DS1307 dipilih atas DS3231 | Lebih murah, dikompensasi dengan I2C level shifter untuk isu 5V vs 3,3V |
| MPU6050 dipilih atas LIS3DH | Lebih murah/gampang dicari, meski tanpa hardware tap-detection asli |
| Fitur couple pakai tombol (bukan shake-detection) | Menghindari false-trigger dari guncangan biasa saat dibawa-bawa |
| RST LCD hardwired, tanpa RC network | Soft-reset command dari library sudah cukup, hemat komponen |
| Boost converter tetap dipakai | Regulator on-board board clone tidak terjamin resmi menerima input LiPo langsung |
| Power switch di jalur baterai→boost (bukan baterai→TP4056) | Supaya charging tetap bisa jalan walau device dimatikan |
| Kompas (magnetometer) — didrop | Tidak ingin nambah hardware baru lagi; juga berisiko interferensi dengan magnet speaker |

---

## 9. Di Luar Cakupan MVP v1.0

- Kompas/magnetometer
- Voice command & mic
- WiFi/koneksi internet langsung dari device
- Touchscreen
- AI lokal berbasis neural network (di luar mood engine rule-based)
- TinyML gesture classifier (dipertimbangkan untuk versi mendatang)

---

## 10. Estimasi Daya (Baterai 550mAh)

| Skenario | Perkiraan runtime |
|---|---|
| Layar terus nyala (ekspresi/animasi), BLE tidak aktif | ~7,5–9,5 jam |
| Layar terus nyala + BLE aktif terus-menerus | ~2,5–3,5 jam |
| Power-saving (dim/sleep otomatis saat idle, BLE on-demand) | Berpotensi 1+ hari, tergantung seberapa agresif sleep diterapkan |

Power management (auto-dim, sleep antar update) menjadi prioritas implementasi karena kapasitas baterai diturunkan dari rencana awal 800mAh.

---

## 11. Item Terbuka / Belum Diputuskan

- Isi lengkap menu (selain ganti ekspresi manual, mute, koneksi BLE)
- Desain final layer gambar ekspresi (jumlah frame per GIF, palet warna)
- Backend/infra spesifik untuk relay fitur couple (Firebase vs alternatif lain)
- Mekanisme detail magnet mounting (kekuatan magnet, posisi di casing)
