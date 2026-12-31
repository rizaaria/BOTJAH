# BOTJAH Digital Companion — Implementation Plan V3.2 (Final)

> **"your moody little pookie"**
> Companion ekspresif berbentuk oblate bertelinga kucing — telinga bisa digerakkan sebagai tombol navigasi, ngobrol via Xiaozhi AI, walkie-talkie, tumbuh dekat denganmu, dan bisa berpasangan.

---

## 1. Desain Perangkat

### 1.1 Bentuk Fisik
- **Bentuk:** Oblate / Squished (bukan bola sempurna) — menyesuaikan layar rectangular TFT 1.69"
- **Telinga:** 2 buah telinga kucing di atas, terhubung ke servo SG90 yang dimodifikasi
- **Layar:** TFT 1.69" 280×240 IPS (ST7789V2), rectangular, di bagian depan
- **Port:** USB Type-C (bawaan Wemos ESP32 Lite) di bagian bawah/belakang
- **Lubang Mic:** Lubang kecil di cangkang untuk INMP441
- **Switch:** Switch kecil di samping/bawah — memutus jalur 5V ke Step-Up
- **Cangkang:** 3D Print, 2 bagian (depan + belakang), bentuk oblate + telinga kucing

### 1.2 Exploded View (Urutan Rakit)
1. Cangkang depan + telinga kucing (3D Print)
2. Display TFT 1.69" (SPI)
3. Servo ×2 (Input/Feedback ADC — modifikasi potensio)
4. Wemos ESP32 Lite V1.0.0 (JST + USB-C)
5. Speaker 20mm + PAM8403
6. ADXL345 (Sensor goyang)
7. INMP441 (Mic I2S)
8. DS1307 + Level Shifter (I2C, 5V)
9. Baterai LiPo 1500mAh
10. Step-Up 5V + Switch Hard-Power
11. Komponen pasif (resistor, kapasitor) — dead-bug / perfboard
12. Cangkang belakang (3D Print)

---

## 2. Bill of Materials (BOM Final V3)

> **Perubahan kritis V3:** Tidak lagi memakai MOSFET. Switch memutus suplai ke Step-Up 5V saja. Jalur baterai selalu terkoneksi ke MCU via JST, sehingga **bisa dicas meskipun Switch OFF.**

| No | Komponen | Qty | Harga Sat. | Catatan |
|----|----------|-----|------------|---------|
| 1 | **WEMOS ESP32 Lite V1.0.0** | 1 | Rp 51.800 | ESP32 klasik · Type-C · JST baterai bawaan |
| 2 | Display TFT 1.69" 280×240 | 1 | Rp 82.202 | ST7789V2 · Rectangular · Pin BLK tersedia |
| 3 | INMP441 | 1 | Rp 29.200 | Mic I2S (input untuk Xiaozhi AI & Walkie-talkie) |
| 4 | Baterai LiPo 3.7V **1500mAh** | 1 | Rp 33.050 | Arus tinggi, non-abal |
| 5 | DS1307 + Baterai Kancing | 1 | Rp 8.400 | RTC 5V — jam tetap jalan saat ESP32 tidur |
| 6 | Level Shifter I2C (BSS138) | 1 | Rp 2.625 | Jembatan 3.3V ↔ 5V untuk DS1307 |
| 7 | Servo SG90 180° | 2 | Rp 15.400 | Potensio dimodifikasi jadi **Input/Tombol** manual |
| 8 | ADXL345 (GY-291) | 1 | Rp 18.810 | Wake-on-motion (INT0 → GPIO32) |
| 9 | Speaker 8Ω 0.5W 20mm | 1 | Rp 5.065 | |
| 10 | PAM8403 | 1 | Rp 4.000 | Amp analog (tanpa MOSFET cut) |
| 11 | Step Up 5V 1.5A | 1 | Rp 5.900 | Daya 5V untuk Servo, PAM8403, DS1307 |
| 12 | 3D Print Enclosure | 1 set | Rp 50.000 | Bentuk Oblate + Telinga kucing |
| 13 | Switch Kecil | 1 | Rp 500 | Pemutus jalur baterai → Step Up 5V |
| 14 | Resistor 100kΩ | 2 | Rp 100 | Voltage divider baterai ke GPIO39 (ADC) |
| 15 | Resistor 10kΩ | 4 | Rp 70 | 2× divider Switch 5V ke GPIO33, 2× proteksi ADC servo |
| 16 | Kapasitor 100nF | 4 | Rp 150 | Decoupling IC (VCC masing-masing modul) |
| 17 | Kapasitor 10µF Polarized | 1 | Rp 890 | Coupling audio: DAC GPIO25 → PAM8403 IN L |
| 18 | Kapasitor 470µF | 1 | Rp 750 | Bulk penstabil arus Step-Up 5V |
| 19 | Kabel Tunggal / Serabut | secukupnya | Rp 2.900 | Wiring |
| | | | **Total:** | **~Rp 328.000** |

### 2.1 Penempatan Kapasitor
- **100nF ×4:** Di VCC/GND masing-masing INMP441, ADXL345, DS1307 (sisi 5V), Display TFT (3.3V)
- **10µF Polar ×1:** Kaki (+) ke DAC GPIO25, kaki (-) ke PAM8403 IN L (blocking DC offset)
- **470µF ×1:** Di jalur output Step-Up 5V, dekat kabel servo (redam lonjakan arus)

---

## 3. Peta Pin (Wemos ESP32 Lite V1.0.0)

> Board ini **TIDAK** memiliki built-in battery voltage divider (berbeda dengan Lolin D32).

| GPIO | Fungsi | Terhubung Ke |
|------|--------|-------------|
| 18 / 23 / 16 | SPI SCLK / MOSI / DC | Display TFT (CS→GND, RST→GPIO4) |
| **5** | Display BLK | Kontrol backlight (PWM support) |
| 13 / 22 | I2C SDA / SCL | ADXL345 + Level Shifter → DS1307 |
| 26 / 27 / 14 | I2S WS / SCK / SD | INMP441 (L/R digroundkan = ch Kiri) |
| **25** | DAC Audio Out | Elco 10µF → PAM8403 IN L |
| 17 / 19 | Servo PWM L / R | Servo kiri / kanan |
| **34 / 35** | ADC Servo Input L / R | Wiper potensio servo (via R 10k) |
| **39** (VN) | ADC Battery | Divider baterai (100k+100k) |
| **32** | ADXL345 INT | Wake-up ext0 (goyangan) |
| **33** | Status Switch 5V | Divider 5V (10k+10k), Wake-up ext1 |

**Pin dihindari:** GPIO6–11 (flash), GPIO0/2/12/15 (strapping boot). Semua ADC input pakai ADC1 (aman saat BLE aktif).

---

## 4. Skema Daya & Deep Sleep Cerdas

### 4.1 Routing Daya (Tanpa MOSFET)

```
                                          ┌──> Servo ×2
 Baterai ──┬──> [SWITCH] ──> Step Up 5V ──┼──> PAM8403
            │       (Hanya 5V)            ├──> DS1307 VCC
            │                             └──> GPIO33 (divider 10k+10k)
            │
            └──> JST Wemos (Selalu ON) ──> LDO 3.3V ──> ESP32, Display, Sensor
                    └──> USB-C (Bisa dicas kapanpun)
                    └──> GPIO39 (divider 100k+100k)
```

### 4.2 Trik Deteksi Switch
Jalur 5V → Voltage Divider (10k+10k) → **GPIO33:**
- Switch ON → GPIO33 = `HIGH` (~2.5V) → ESP32 bangun via `ext1`
- Switch OFF → GPIO33 = `LOW` → ESP32 langsung deep sleep kembali

### 4.3 State Machine Daya

| State | Kondisi | Konsumsi | Cara Bangun |
|-------|---------|----------|-------------|
| **ACTIVE** | Interaksi / pesan masuk | ~150-200mA | — |
| **LIGHT SLEEP** | Idle >10 mnt, **BLE masih ON** | ~20-30mA | Pesan BLE / goyangan / telinga |
| **DEEP SLEEP** | Idle >15 mnt, **BLE terputus** | ~10-15mA* | Timer 1 mnt / goyangan / switch ON |
| **SWITCH OFF** | Switch fisik dimatikan | <0.05mA | Switch dinyalakan (ext1) |

> *Tanpa MOSFET, PAM8403 + Step-Up tetap nyedot. Baterai tahan ~4 hari. Edukasi user: matikan switch jika tidak dipakai semalaman.*

---

## 5. Navigasi & Input via Telinga (Sistem Kontrol Hardware)

Ini adalah fitur inti yang membuat BOTJAH unik — **tidak ada tombol fisik**, semua navigasi dilakukan via telinga kucing.

### 5.1 Cara Kerja Input Telinga
Potensio di dalam Servo SG90 dimodifikasi:
- **Sebagai output:** ESP32 kirim PWM → servo gerakkan telinga (animasi ekspresi)
- **Sebagai input:** User gerakkan telinga manual → posisi ADC dibaca → diinterpretasi sebagai aksi

### 5.2 Pemetaan Aksi Telinga

| Aksi Telinga | Fungsi di Layar Default (Ekspresi) | Fungsi di Menu |
|---|---|---|
| **Klik Kanan** (geser cepat telinga kanan) | Geser layar → Jam | Geser ke item berikutnya (kanan/bawah) |
| **Klik Kiri** (geser cepat telinga kiri) | Geser layar ← Kembali | Geser ke item sebelumnya (kiri/atas) |
| **Klik Kedua Bersamaan** | Masuk ke Menu Utama | **Enter / Pilih / Konfirmasi** |
| **Tahan Kedua Bersamaan** | — | **Kembali / Back** ke menu sebelumnya |
| **Tahan Kanan** (saat di mode walkie/AI) | Push-to-Talk (rekam suara) | — |
| **Tahan Kiri** | **Kirim Quick Action ke Couple** (misal: Cubitan/Pelukan) | — |

> *Catatan: Aksi untuk "Tahan Kiri" dapat dikonfigurasi di menu aplikasi HP (mengubah default pengiriman Quick Action).*

### 5.3 Alur Navigasi Layar (Horizontal Scroll)

```
 ←[Klik Kiri]                                              [Klik Kanan]→

  ┌──────────┐     ┌──────────┐     ┌──────────┐     ┌──────────┐
  │ EKSPRESI │ ──→ │   JAM    │ ──→ │  ALARM   │ ──→ │  STATUS  │
  │ (Default)│     │  Analog  │     │  Daftar  │     │  Baterai │
  └──────────┘     └──────────┘     └──────────┘     └──────────┘
       ↓ Klik Kedua
  ┌──────────────────┐
  │   MENU UTAMA     │
  │  · Brightness    │  ← Klik Kiri/Kanan untuk scroll
  │  · Volume        │  ← Klik Kedua untuk masuk
  │  · Sleep Timer   │  ← Tahan Kedua untuk kembali
  │  · About         │
  └──────────────────┘
```

---

## 6. Fitur Utama

### 6.1 Ekspresi Animatif
- Animasi prosedural / sprite via LVGL (bukan GIF)
- Di-render di layar TFT 1.69" (280×240)
- Ekspresi baru dibuka via flag dari server / level naik
- Aset tersimpan di Flash ESP32, update via **OTA BLE**

### 6.2 Jam & Alarm (RTC DS1307)
- Jam di chip DS1307 (baterai kancing, tetap jalan saat ESP32 mati)
- Sinkronisasi jam dari HP saat BLE connect
- Alarm tersimpan di NVS Flash
- Deep sleep: ESP32 bangun tiap 1 menit, baca DS1307, cocokkan alarm

### 6.3 Xiaozhi AI Voice Chat

**Alur:**
```
🎤 Device: rekam via INMP441 → kompresi (ADPCM) → chunks via BLE
📱 HP: rangkai chunks → forward via WebSocket → Xiaozhi AI Server
🤖 Server: STT + LLM + TTS → audio response
📱 HP: potong response → chunks via BLE → Device
🔊 Device: play via DAC → PAM8403 + animasi "berbicara"
```

**Trigger:** User menahan telinga kanan saat di layar ekspresi (Push-to-Talk).

### 6.4 Walkie-Talkie

**Alur pengiriman pesan suara:**
1. **Di Aplikasi HP:** User buka tab Friend/Couple → pilih penerima → tap "Walkie-Talkie"
2. **Aplikasi mengaktifkan mode Walkie-Talkie** di Device via BLE command
3. **Di Device:** Layar menampilkan indikator "🎤 Walkie-talkie aktif → [Nama Penerima]"
4. **User tahan telinga kanan** → mulai rekam suara
5. **Lepas telinga** → audio terkompresi dikirim ke HP → HP kirim ke HP penerima (via Firebase / P2P)
6. **Di Device penerima:** Tampil ekspresi "ada pesan masuk" + telinga goyang. Klik telinga = putar pesan.

> **Jika tidak sedang di mode Walkie-talkie**, telinga kanan berfungsi sebagai navigasi layar seperti biasa (klik = geser ke jam, dst). Mode walkie hanya aktif saat di-trigger dari aplikasi HP.

**Walkie-talkie TIDAK auto-play:** Device kasih ekspresi "ada pesan" + notif HP → user pilih kapan memutar.

### 6.5 Peta Device Sekitar (Radar BLE)

**Teknologi:** Menggunakan BLE Advertising scan dari HP.
- **Range realistis:** BLE 4.2/5.0 bisa mencapai **10–30 meter indoor**, **50–100 meter outdoor** (tergantung hambatan dan daya transmit)
- **Cara kerja:** Setiap device BOTJAH melakukan BLE advertising dengan UUID unik. HP mem-scan advertising BLE di sekitar dan menampilkan device yang terdeteksi sebagai titik di radar.
- **Estimasi jarak:** Berdasarkan RSSI (kekuatan sinyal). Tidak presisi seperti GPS, tapi cukup untuk "device ini dekat" vs "device ini agak jauh".
- **Ditampilkan di UI aplikasi** sebagai radar grid dengan titik-titik device

---

## 7. Fitur Sosial

### 7.1 Pairing — Friend (Cepat & Casual)
1. Dekatkan device (BLE advertising saling deteksi)
2. Gerakkan telinga 1× → "halo"
3. Auto-connect → masuk daftar friend di kedua HP

### 7.2 Pairing — Couple (Eksklusif & Spesial)
Sederhana tanpa mengetik kode rumit.

1. **HP ke HP:** User mengirim Link Undangan / QR Code via aplikasi chat biasa (WhatsApp/Line)
2. Pasangan meng-klik link / scan QR → Aplikasi terbuka
3. Konfirmasi di App ("Terima ajakan dari Miko?")
4. Sinkronisasi Room Firebase terjalin → bond mulai Lv 1

**Fitur Eksklusif Couple (tidak ada di Friend):**
- 🎨 **Mood Ring** — Set mood di app, pasangan melihat warna aura di layar device-nya
- 📅 **Anniversary Tracker** — Hitung hari sejak bonded, perayaan otomatis setiap milestone (**Bisa di-edit manual di pengaturan jika ingin mengubah tanggal jadian**).
- 🔒 **Ekspresi Couple Eksklusif** — Wajah dan animasi yang hanya terbuka untuk couple
- 📻 **Priority Walkie** — Pesan walkie dari couple selalu muncul di atas friend
- 🤗 **Quick Action (Cubitan/Pelukan)** — Kirim dengan menahan Telinga Kiri.

### 7.3 Bond Level — Friend (Maks 5 Level)

Hubungan pertemanan biasa.

| Level | Nama | XP | Reward |
|-------|------|----|--------|
| Lv 1 | Kenalan (`·ᴗ·`) | 0 | Bisa saling lihat di peta |
| Lv 2 | Teman (`^‿^`) | 150 | Bisa walkie-talkie |
| Lv 3 | Dekat (`≧◡≦`) | 400 | Unlock ekspresi friend |
| Lv 4 | Akrab (`♡ᴗ♡`) | 800 | Animasi sapaan spesial |
| ⭐ Lv 5 | Bestie (`✦ᴗ✦`) | 1500 | Badge eksklusif di radar |

### 7.4 Bond Level — Couple

Hubungan pasangan, leveling lebih dalam dan spesial.

| Level | Nama | XP | Reward |
|-------|------|----|--------|
| Lv 1 | Awal (`·ᴗ·`) | 0 | Mood ring |
| Lv 2 | Dekat (`^‿^`) | 250 | + Ekspresi couple dasar |
| Lv 3 | Mesra (`≧◡≦`) | 600 | + Quick action khusus, animasi berdua |
| Lv 4 | Bonded (`♡ᴗ♡`) | 1200 | + Ekspresi tersinkron, anniversary tracker |
| ⭐ Maks | Soulmate (`✦ᴗ✦`) | 2500 | Reward ekspresi couple eksklusif premium 🔒 |

### 7.5 Daily Quest System (XP Rolling)

Setiap hari, sistem memberikan **maks 5 quest** yang di-rolling secara acak dari pool quest. Akan diperbanyak variasi questnya di masa depan.

**Mekanisme:**
- Setiap hari pukul 00:00, sistem pilih **5 quest acak** dari pool (minimal 1 couple quest jika user punya couple)
- Quest ditampilkan di halaman Home app sebagai checklist
- **Cap harian:** Maksimal ~100 XP per hari → bond naik dari rutinitas, bukan grinding
- Quest yang sudah selesai ditandai ✅, belum selesai reset keesokan harinya

---

## 8. Aplikasi Flutter (Android + iOS) — Detail

*(Akan di-mockup dalam HTML secara terpisah di folder `UI`)*

### 8.1 Navigasi (Bottom Tab Bar — 4 Tab Konsisten)
- **Home** (🏠)
- **Sosial** (👥)
- **Peta** (📍)
- **Notifikasi** (🔔)

### 8.2 Offline Graceful Degradation
- **Tanpa device terhubung:** Fitur yang butuh device (chat, kontrol ekspresi, atur alarm, walkie-record) di-**disable** secara visual (grayed out). Fitur data cloud (progress, peta, riwayat, quest) tetap jalan.
- **Couple Message Queue:**
  1. HP B menerima couple trigger dari Firebase
  2. Jika Device B terhubung → kirim langsung → animasi di device
  3. Jika Device B mati/terputus → Push Notification: *"Pasanganmu mengirim cubitan! Hubungkan BOTJAH-mu."*
  4. Pesan masuk antrean. Saat Device B dihidupkan + BLE connect → animasi tertunda dimainkan otomatis

---

## 9. Arsitektur & Penyimpanan Data

### 9.1 Pembagian Data

| Data | Device (ESP32) | HP (App) | Cloud |
|------|---------------|----------|-------|
| Jam (RTC DS1307) | ✅ Utama | — | — |
| Alarm List | ✅ Eksekusi (NVS Flash) | Mengatur & Cache | ✅ Cloud Backup |
| Nama Device & ID | ✅ | ✅ | ✅ |
| XP / Level / Bond | — | Cache Sementara | ✅ Sumber Kebenaran |
| Antrean Pesan (Queue) | — | ✅ Menampung saat OFF | ✅ Firebase Queue |
| Reminder | — | ✅ | ✅ |
| Aset ekspresi | ✅ (Flash) | — | Paket OTA |
| Daily Quest | — | ✅ tampil | ✅ generate & track |

---

## 10. Rencana Eksekusi

### Fase 1: Pembuatan Mockup UI App (HTML)
- [ ] Buat file HTML untuk masing-masing screen aplikasi di folder `UI/`
- [ ] Update Design Sheet Utama V3 (HTML & MD)

### Fase 2: Hardware Assembly & Basic Firmware
- [ ] Rakit di perfboard (dead-bug style)
- [ ] Test power routing, charging, switch detection
- [ ] Test display, servo, ADXL345, DS1307, mic, speaker
- [ ] Test deep sleep + wake sources

### Fase 3: BLE & Audio
- [ ] BLE GATT server + characteristics
- [ ] Audio streaming chunked via BLE
- [ ] Navigasi telinga (ADC → aksi)

### Fase 4: Aplikasi Flutter MVP & Integrasi
- [ ] Home dashboard + Daily Quest
- [ ] AI Chat bridge → Xiaozhi AI
- [ ] Friend / Couple system + Firebase
- [ ] Radar peta BLE
- [ ] OTA via BLE

---

**Mohon konfirmasi jika rencana akhir (V3.2) ini sudah OKE!**
