# BOTJAH V4 - kabel, upload, dan uji pertama

Baru pertama kali merakit? Ikuti [`PANDUAN_MERAKIT.md`](../PANDUAN_MERAKIT.md). Berkas ini ringkasan pin untuk acuan cepat.

Versi 3D yang bisa diputar: buka `../3D Design/BOTJAH_Cangkang/lihat_kucing_3d.html`, pilih **Kabel**.

Board: ESP32-C3 Super Mini. Semua modul memakai kabel, tanpa PCB. Lepas pin header supaya muat di cangkang.

## 1. Daya

```
kaki 5V ESP32-C3 --> TP4056 IN+      (satu USB untuk isi baterai dan program)
GND ESP32-C3 --> TP4056 IN-
LiPo 603040 --> TP4056 (B+ B-)
TP4056 OUT+ --> SAKLAR --> titik VBAT
TP4056 OUT- --> GND bersama

VBAT --> kaki 5V/VCC PAM8403
VBAT --> dioda 1N5819 (garis putih ke arah ESP32) --> kaki 5V ESP32-C3
VBAT --> 100k --> GPIO0 --> 100k --> GND     (tambah 100nF dari GPIO0 ke GND)
3V3 ESP32-C3 --> VCC LCD, VDD INMP441, VCC kedua TTP223
```

**Dioda 1N5819 wajib.** Tanpa dioda, saat USB ESP32 dicolok ke laptop, 5 V dari USB masuk langsung ke baterai LiPo dan bisa membuatnya panas atau rusak.

Hanya ada **satu lubang USB-C**, milik ESP32-C3, untuk mengisi baterai sekaligus memprogram. USB milik TP4056 ada di dalam badan dan tidak dipakai. Mengisi tetap jalan walau saklar mati, tetapi ESP32 ikut menyala selama USB tercolok.

- Sebelum menyambung IN+: colok USB ke ESP32 saja, lalu ukur kaki 5V ke GND. Harus sekitar 4,6-5,1 V.
- Arus isi TP4056 bawaan 1 A, terlalu besar untuk jalur ESP32 yang kecil. Ganti resistor R3 (tertulis `122`, 1,2k) dengan 2,4k supaya menjadi sekitar 0,5 A. Mengisi jadi lebih lama, tetapi lebih dingin.
- Pakai kabel tebal (AWG 26-28) untuk 5V dan GND ini.

## 2. Sinyal

| GPIO | Ke | Catatan |
|---|---|---|
| 0 | tengah 2x 100k | baca baterai |
| 1 | OUT TTP223 kiri | bisa membangunkan dari tidur |
| 2 | LCD DC | |
| 3 | OUT TTP223 kanan | bisa membangunkan dari tidur |
| 4 | SW-18010P, kaki lain ke GND | tanpa resistor |
| 5 | rangkaian suara di bawah | |
| 6 | LCD SCL / SCK | |
| 7 | LCD SDA / MOSI | |
| 8 | INMP441 SCK | LED biru di board ikut menyala saat merekam, itu normal |
| 9 | INMP441 WS | satu jalur dengan tombol BOOT |
| 10 | LCD BLK / BL | bila modul tidak punya pin ini (LCD 7 kaki), kosongkan dan set `LCD_HAS_BLK` ke 0 |
| 20 | INMP441 SD | |
| 21 | LCD RST | |
| GND | LCD CS, INMP441 L/R | keduanya langsung ke GND |

Telinga tidak punya tombol. Sensornya TTP223 (sentuh kapasitif) di dalam badan, disambung ke lakban tembaga di balik bagian pink telinga. Jalurnya: lakban di balik pink > celah di telinga > lidah tengah klip > lakban di tepi slot badan > kabel pendek > bidang sentuh TTP223. Gambar: `../3D Design/BOTJAH_Cangkang/cara_sambung_telinga.png`.

"Kiri" dan "kanan" dilihat dari depan, sama dengan di aplikasi.

## 3. Suara

ESP32-C3 tidak punya DAC, jadi butuh filter kecil:

```
GPIO5 --> 10k --+--> 1uF --> L-IN PAM8403
                |
                +-- 1k ---- GND
                +-- 22nF -- GND
```

Resistor 10k dan 1k mengecilkan sinyal; tanpa itu suara PAM8403 pecah. Speaker 8 ohm ke L+ dan L-. Jangan sambungkan L- ke GND.

## 4. Upload

1. Buka folder `code` di VS Code dengan ekstensi PlatformIO/pioarduino.
2. Colok USB ESP32-C3 ke laptop.
3. Klik tanda panah **Upload** di bar bawah, atau jalankan `pio run -t upload`.
4. Bila gagal: tahan BOOT, tekan RESET sekali, lepas BOOT, upload lagi.

## 5. Uji pertama, di meja, sebelum dimasukkan ke cangkang

Pasang satu per satu, jangan sekaligus:

1. ESP32 + LCD saja, daya dari USB: wajah kucing muncul. Warna seperti negatif foto: ubah `LCD_INVERT` ke `false`. Merah dan biru tertukar: tambah `p.rgb_order = true;` di `DisplayManager.cpp`.
2. Dua TTP223: ketuk kanan/kiri menggeser layar.
3. SW-18010P: digoyang, matanya berputar. Kurang/terlalu peka: ubah `SHAKE_PULSES`.
4. PAM8403 + speaker: bunyi saat menyala.
5. Aplikasi: tekan "Hubungkan alat BOTJAH", lalu ketik 6 angka di layar alat. Jam langsung tersetel.
6. INMP441.
7. Terakhir baterai, TP4056, saklar, dioda. Cek dulu tegangan VBAT 3,5-4,2 V dengan multimeter.

## Kontrol telinga

| Gerakan | Fungsi |
|---|---|
| ketuk kanan / kiri | geser: wajah, jam, alarm, status |
| ketuk keduanya | buka menu / pilih |
| tahan keduanya | kembali ke wajah |
| tahan kiri | kirim pelukan ke aplikasi |
| tahan kanan | merekam selama ditahan (maks 30 detik), terkirim ke aplikasi saat dilepas |
| saat ada pesan di layar | ketuk = tutup pesan, tahan = tutup lalu langsung balas |
| ada suara dari teman | ketuk kanan = putar di speaker, ketuk kiri = nanti |
| ketuk apa saja | mematikan alarm, menutup pesan, membangunkan |

Tanpa sentuhan: 1 menit redup, 5 menit ngantuk, 10 menit tidur, 13 menit layar mati, 15 menit deep sleep (hanya bila HP tidak terhubung). Saat deep sleep aplikasi tidak bisa menemukan BOTJAH, jadi sentuh telinganya dulu. Alarm dan pengingat minum tetap membangunkannya; sesudah mengingatkan ia tidur lagi dalam 1 menit bila tidak disentuh. Semua angka ada di `include/config.h`.

Jam hilang bila saklar dimatikan, lalu tersetel lagi saat aplikasi terhubung.

## Bentuk bawaan

Hitam, telinga kucing, ekor kucing. Ubah `DEFAULT_COLOR`, `DEFAULT_EARS`, dan `DEFAULT_TAIL` di `include/config.h` sesuai hasil cetak, sebelum upload. Aplikasi menyesuaikan saat pairing.

## Kode alat

Tiap alat memakai MAC bawaan ESP32-nya sebagai kode, misalnya `A1B2-C3D4-E5F6`. Kode ini sama dengan baris `MAC:` saat upload, dan tampil di layar Status, log serial, serta aplikasi (Pengaturan). Nama Bluetooth-nya `BOTJAH-` ditambah 4 huruf terakhir. Kode ini bukan rahasia, jadi jangan dipakai sebagai kata sandi.

## Kode pairing

HP baru harus mengetik 6 angka acak yang tampil di layar alat, sekali saja. Sesudah itu sambungannya terenkripsi dan tersambung sendiri. Sebelum lolos, HP hanya bisa membaca kode alat dan versi firmware, dan diputus sesudah 1 menit. Menyentuh telinga saat kode tampil = menolak.

Alat mengingat 3 HP; HP keempat menggantikan yang terlama. Untuk menghapus semuanya: menu > Lupakan HP, lalu pilih dua kali. Lakukan ini bila HP hilang atau alat diberikan ke orang lain. Memasang firmware lewat USB tidak menghapusnya, kecuali memori dihapus penuh (`pio run -t erase`).

## Mengubah wajah

Edit `Ekspresi/lcd_kucing/gen_ekspresi.py`, lalu `python tools/gen_wajah.py` dan upload ulang.

## Menguji tanpa alat

`pio run -e uji`, lalu `python tools/uji_qemu.py <qemu-system-riscv32.exe> <folder hasil>`. LCD, Bluetooth, mic, dan speaker asli tidak ikut diuji di sini.
