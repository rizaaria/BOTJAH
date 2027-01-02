# Panduan merakit BOTJAH

Untuk yang sudah bisa menyolder kabel kecil dan memakai multimeter. Siapkan waktu satu hari, belum termasuk mencetak 3D.

> **Belum pernah dirakit.** Firmware sudah diuji di emulator dan muat tidaknya komponen dihitung dari model 3D, tetapi belum ada alat fisik yang jadi. Kerjakan berurutan dan jangan melewati pengukuran. Kalau ada yang tidak cocok, percayai multimeter dan tulisan di papanmu, bukan panduan ini.

![Urutan memasang komponen ke badan](doc/gambar/rakit_urutan.jpg)

Urutannya: [siapkan](#1-siapkan) > [isi firmware](#2-isi-firmware-ke-esp32-yang-masih-polos) > [sambung dan uji di meja](#3-sambung-dan-uji-di-meja) > [baterai](#4-baterai-dan-pengisian) > [telinga](#5-telinga-sentuh) > [masukkan ke badan](#6-masukkan-ke-badan) > [uji akhir](#7-uji-akhir).

## Empat hal yang bisa merusak alat atau berbahaya

1. **Dioda 1N5819 wajib dan arahnya harus benar.** Tanpa dioda, 5 V dari USB masuk langsung ke baterai LiPo. Baterai bisa panas, menggembung, atau terbakar.
2. **Ukur kutub baterai sebelum menyolder.** Warna kabel dari penjual kadang terbalik. Solder satu kabel sampai selesai dan terbungkus Kapton, baru kabel berikutnya. Kedua ujungnya tidak boleh bersentuhan.
3. **B- di TP4056 bukan GND.** GND bersama diambil dari OUT-. Kalau B- disambung ke GND, proteksi baterai tidak bekerja.
4. **Jangan memakai baterai yang menggembung, penyok, atau tertusuk.** Jangan menyolder dekat badan baterai, dan jangan meninggalkan pengisian pertama tanpa dijaga.

## 1. Siapkan

**Komponen:** lihat [`DAFTAR_BELANJA.md`](DAFTAR_BELANJA.md). Ukur dulu sebelum mencetak:

| Komponen | Batas |
|---|---|
| LCD, diameter papan bulat | 38,4 mm |
| ESP32-C3, termasuk USB | 18,3 x 24,2 mm |
| TP4056, lebar | 17,6 mm |
| Baterai | 6,5 x 30,5 x 41 mm |
| Tonjolan solder di belakang ESP32 dan TP4056 | 0,5 mm |

**Cetak** dari `3D Design/BOTJAH_Cangkang/STL_kucing`: satu pasang badan (`miring` atau `tegak`, jangan dicampur), dua telinga, dua sisipan pink, satu ekor, `klip_x3`, dan alas kaki. Cetak `klip_x3`, badan depan, dan satu telinga lebih dulu untuk mencoba kaitnya. Setelan cetak ada di [README cangkang](3D%20Design/BOTJAH_Cangkang/README.md).

**Alat:** solder ujung kecil, timah, multimeter, pinset, tang potong, lem panas, Kapton, laptop, dan kabel USB-C yang bisa mengirim data. Kabel khusus cas tidak bisa.

**Persiapan papan:**
- Lepas atau jangan pasang pin header di semua modul. Kabel disolder langsung ke lubangnya.
- TP4056: ganti resistor R3 (tertulis `122`) dengan 2,4k. Arus isi turun dari 1 A ke sekitar 0,5 A, supaya jalur di ESP32 tidak terlalu panas.
- Hitung kaki LCD. **Tujuh kaki** berarti tidak ada BLK: ubah `LCD_HAS_BLK` menjadi `0` di [`code/include/config.h`](code/include/config.h). **Delapan kaki**: biarkan `1`, lalu sambung BLK ke GPIO10.
- Di berkas yang sama, sesuaikan `DEFAULT_COLOR`, `DEFAULT_EARS`, dan `DEFAULT_TAIL` dengan hasil cetakmu.

## 2. Isi firmware ke ESP32 yang masih polos

Kerjakan sebelum menyolder apa pun. Kalau gagal di sini, masalahnya pasti papan, kabel USB, atau laptop.

1. Pasang [VS Code](https://code.visualstudio.com), lalu ekstensi **PlatformIO IDE**.
2. File > Open Folder, pilih folder `code`. Tunggu sampai PlatformIO selesai menyiapkan. Yang pertama mengunduh cukup banyak.
3. Colok ESP32-C3 ke laptop.
4. Klik tanda panah **Upload** di bar bawah, atau jalankan `pio run -t upload`.
5. Kalau gagal: tahan BOOT, tekan RESET sekali, lepas BOOT, lalu upload lagi.
6. Buka **Serial Monitor** (115200), lalu tekan RESET.

**Berhasil bila** muncul tulisan seperti ini:

```
--- BOTJAH 5.0 ---
[Kode alat] A1B2-C3D4-E5F6
```

Catat kode alatnya. Nama Bluetooth-nya `BOTJAH-` ditambah empat huruf terakhir.

## 3. Sambung dan uji di meja

Pasang satu bagian, uji, baru lanjut. Selama bab ini **baterai belum dipakai**; daya dari USB. Cabut USB setiap kali menyolder.

![Kaki tiap modul](doc/gambar/kabel_sinyal.svg)

"Kiri" dan "kanan" selalu dilihat dari depan, yaitu saat kamu menatap wajahnya.

ESP32-C3 hanya punya satu kaki GND dan satu 3V3, padahal banyak modul membutuhkannya. Jangan menumpuk semua kabel di satu lubang: sambung dari modul ke modul, seperti di tabel.

### Panjang potong kabel

Dihitung dari model 3D dan sudah dilebihkan 15 mm. Jalur **tebal** memakai dua helai 30 AWG digabung.

| Dari | Ke | Potong |
|---|---|---|
| **Layar** | | |
| ESP32 3V3 | LCD VCC | 60 mm |
| ESP32 GND | LCD GND | 60 mm |
| LCD GND | LCD CS | 25 mm |
| GPIO6 | LCD SCL | 45 mm |
| GPIO7 | LCD SDA | 40 mm |
| GPIO2 | LCD DC | 55 mm |
| GPIO21 | LCD RST | 30 mm |
| **Telinga** | | |
| ESP32 3V3 | TTP223 kiri VCC | 50 mm |
| TTP223 kiri VCC | TTP223 kanan VCC | 30 mm |
| PAM8403 GND | TTP223 kiri GND | 25 mm |
| TTP223 kiri GND | TTP223 kanan GND | 30 mm |
| TTP223 kiri OUT | GPIO1 | 40 mm |
| TTP223 kanan OUT | GPIO3 | 55 mm |
| **Sensor getar** | | |
| GPIO4 | SW-18010P | 55 mm |
| SW-18010P | TP4056 IN- | 40 mm |
| **Suara** | | |
| GPIO5 | PAM8403 L-IN, lewat saringan | 40 mm |
| PAM8403 L+ | Speaker + | 35 mm |
| PAM8403 L- | Speaker - | 40 mm |
| **Mic** | | |
| ESP32 3V3 | INMP441 VDD | 45 mm |
| ESP32 GND | INMP441 GND | 50 mm |
| INMP441 GND | INMP441 L/R | 25 mm |
| GPIO8 | INMP441 SCK | 50 mm |
| GPIO9 | INMP441 WS | 55 mm |
| GPIO20 | INMP441 SD | 55 mm |
| **Daya** (bab 4) | | |
| ESP32 5V | TP4056 IN+, **tebal** | 65 mm |
| ESP32 GND | TP4056 IN-, **tebal** | 55 mm |
| Baterai + | TP4056 B+, **tebal** | 25 mm |
| Baterai - | TP4056 B-, **tebal** | 40 mm |
| TP4056 OUT+ | Saklar, **tebal** | 55 mm |
| Saklar | PAM8403 5V, **tebal** | 40 mm |
| TP4056 OUT- | PAM8403 GND, **tebal** | 55 mm |
| PAM8403 5V | ESP32 5V, lewat dioda, **tebal** | 40 mm |
| PAM8403 5V | GPIO0, lewat 100k | 50 mm |

Jalur tiap kabel bisa dilihat di [tampilan 3D](https://rizaaria.github.io/BOTJAH/3D%20Design/BOTJAH_Cangkang/lihat_kucing_3d.html): pilih **Kabel**, lalu klik salah satunya.

### 3a. Layar

Solder tujuh kabel LCD. Sebelum mencolok USB, ukur dengan multimeter mode bunyi: **3V3 ke GND dan 5V ke GND tidak boleh berbunyi.**

**Berhasil bila** wajah kucing muncul. Warnanya seperti negatif foto: ubah `LCD_INVERT` ke `false`, lalu upload lagi.

### 3b. Sensor sentuh

Solder kedua TTP223. Karena PAM8403 belum terpasang, GND-nya sementara diambil dari GND LCD.

**Berhasil bila** mengetuk bidang TTP223 kanan dan kiri menggeser layar: wajah, jam, alarm, status. Kalau terbalik, tukar kabel OUT-nya. Jangan menyentuh sensor saat baru menyala, karena ia sedang menyesuaikan diri.

### 3c. Sensor getar

Kakinya dua dan bebas arah. Yang satu ke GPIO4, yang lain ke GND. **Berhasil bila** digoyang membuat matanya pusing. Terlalu peka atau kurang peka: ubah `SHAKE_PULSES`.

### 3d. Suara

![Saringan suara](doc/gambar/kabel_suara.svg)

Solder empat komponen kecil itu langsung di kaki PAM8403 supaya ringkas, lalu bungkus Kapton. Untuk sementara ambil daya PAM8403 dari kaki 5V dan GND ESP32.

**Berhasil bila** terdengar bunyi saat menyala. Suara pecah biasanya berarti resistor 10k atau 1k belum terpasang benar.

### 3e. Mic

Lubang suaranya kecil. Jangan sampai tertutup timah, lem, atau Kapton.

**Berhasil bila** menahan telinga kanan sambil bicara, lalu rekamannya muncul di aplikasi (lihat 3f). Lampu biru di ESP32 menyala saat merekam; itu normal.

### 3f. Sambungkan ke HP

1. Pasang [BOTJAH.apk](https://github.com/rizaaria/BOTJAH/releases/latest/download/BOTJAH.apk) dan masuk dengan Google.
2. Pilih **Hubungkan alat BOTJAH**. Kalau sudah terlanjur memakai BOTJAH virtual: Pengaturan > **Pakai alat asli**.
3. Ketik enam angka yang tampil di layar alat.

**Berhasil bila** jam di alat langsung benar dan pelukan dari aplikasi mengubah wajahnya.

## 4. Baterai dan pengisian

![Jalur daya](doc/gambar/kabel_daya.svg)

**Lepas dulu** kabel daya sementara PAM8403 dari langkah 3d. Lalu ikuti urutan ini; baterai selalu paling akhir.

1. Colok USB ke ESP32 saja. Ukur kaki 5V ke GND: harus **4,6 sampai 5,1 V**. Cabut USB.
2. Solder ESP32 5V ke IN+, dan GND ke IN-.
3. Solder OUT+ ke kaki **tengah** saklar, lalu salah satu kaki pinggirnya ke 5V PAM8403. Titik ini disebut **VBAT**. Solder OUT- ke GND PAM8403.
4. Solder dioda dari VBAT ke 5V ESP32, **garis putih ke arah ESP32**. Cek dengan multimeter mode dioda: merah di VBAT dan hitam di 5V harus terbaca sekitar 0,2-0,4 V. Dibalik harus tidak terbaca.
5. Solder 100k dari VBAT ke GPIO0, 100k lagi dari GPIO0 ke GND, dan 100nF dari GPIO0 ke GND.
6. Cek mode bunyi: VBAT ke GND, 5V ke GND, dan 3V3 ke GND **tidak boleh berbunyi** terus.
7. Matikan saklar. Ukur baterai: harus **3,5 sampai 4,2 V**. Solder **B- dulu**, bungkus, baru **B+**.
8. Ukur OUT+ ke OUT-. Kalau 0 V padahal baterainya baik, proteksinya belum aktif: colok USB sebentar.
9. Nyalakan saklar. VBAT harus kira-kira sama dengan baterai, dan wajah muncul tanpa USB.

**Uji isi pertama, dijaga:** colok USB. Lampu merah di TP4056 menyala. Sesudah 10 menit sentuh TP4056, ESP32, dan baterai. Hangat itu wajar untuk papan. **Baterai yang panas atau berubah bentuk: cabut segera** dan jangan dipakai lagi.

Selama USB tercolok ESP32 tetap menyala walau saklar mati. Itu memang rancangannya.

## 5. Telinga sentuh

![Sambungan sentuh telinga](3D%20Design/BOTJAH_Cangkang/cara_sambung_telinga.png)

Kerjakan satu telinga, coba, baru yang kedua.

1. Tempel lakban tembaga di ceruk telinga. Sisakan ekor lebar 3 mm, masukkan lewat celah ke lubang klip.
2. Tempel ekor itu di sisi depan **lidah tengah** klip. Jangan mengenai dua kait lenturnya.
3. Lem ujung polos klip ke dalam telinga. Lem hanya di ujung itu, supaya kaitnya tetap bisa melentur.
4. Pasang sisipan pink di atas lakban.
5. Tempel lakban kedua, lebar 3 mm, di tepi depan lubang badan, lipat ke dalam.
6. Solder kabel tipis 35 mm dari lakban dalam ke bidang sentuh TTP223. Kalau bidangnya berlapis cat, kerik sedikit.
7. Tekan telinga ke badan sampai berbunyi klik. Ukur: lakban telinga ke bidang TTP223 harus tersambung.

Perekat beberapa lakban tembaga tidak menghantar. Di tempat dua potong lakban bertemu, lebih aman disolder.

**Berhasil bila** menyentuh bagian pink terbaca sebagai ketukan.

## 6. Masukkan ke badan

Gambar di awal panduan diambil **dari belakang**, jadi sisi kirinya adalah kanan BOTJAH. Coba dulu tanpa lem sampai semuanya muat.

1. **LCD** dari dalam badan depan, konektor ke bawah. Lepas plastik pelindungnya.
2. **ESP32** di sebelah LCD, soket USB masuk ke lubang di dinding. Coba colok kabel USB: harus masuk penuh.
3. **TP4056** berdiri di sebelahnya, menempel ke rusuk penahan. Tahan ujung papan ESP32 dengan sedikit lem panas supaya tidak terdorong saat kabel dicolok.
4. **Mic** di atas ESP32, dekat lubang kecil di puncak. **Sensor getar** di sisi lain.
5. Tutup punggung ESP32 dan TP4056 dengan **Kapton**. Tidak boleh ada ujung solder yang tajam menghadap baterai.
6. **Baterai**, direbahkan tanpa dipaksa. Kalau harus ditekan, ada kabel yang terjepit.
7. **PAM8403 dan kedua TTP223** di belakang baterai, diberi Kapton di antaranya. Bidang sentuh TTP223 menghadap ke belakang.
8. **Speaker** di cincin badan belakang, dan **saklar** di dasar. Lem tepinya saja.
9. Nyalakan saklar sebelum menutup. Ulangi ketuk telinga, goyang, dan bunyi.
10. Satukan kedua badan, lalu dua sekrup M2x6 dari bawah. Cukup sampai rapat; plastiknya mudah dol.
11. Alas kaki, telinga, dan ekor. Ujung atas ekor kucing hanya menempel; beri selotip dobel kalau goyang.

Tali gantungan diikat ke palang yang tenggelam di puncak belakang.

## 7. Uji akhir

- [ ] Wajah muncul dari baterai, tanpa USB
- [ ] Ketuk kanan dan kiri menggeser layar
- [ ] Ketuk keduanya membuka menu
- [ ] Tahan kiri mengirim pelukan ke aplikasi
- [ ] Tahan kanan merekam suara, dan suaranya jelas di aplikasi
- [ ] Suara terdengar jelas di speaker alat: pesan suara dari teman (ketuk telinga kanan) dan jawaban AI
- [ ] Digoyang, matanya pusing
- [ ] Alarm dari aplikasi berbunyi pada waktunya
- [ ] Persen baterai masuk akal, dan bertambah saat diisi
- [ ] Aplikasi ditutup lalu dibuka: tersambung lagi sendiri
- [ ] Wi-Fi bisa didaftarkan dari Pengaturan > Wi-Fi BOTJAH (hanya 2,4 GHz)
- [ ] Diisi sampai penuh satu kali sambil dijaga, tidak ada yang panas

Arti tiap ketukan ada di [`code/WIRING.md`](code/WIRING.md#kontrol-telinga).

## Kalau ada yang tidak jalan

| Gejala | Kemungkinan | Coba |
|---|---|---|
| Laptop tidak mengenali ESP32 | kabel USB khusus cas | ganti kabel, lalu cara BOOT + RESET |
| Layar gelap, Serial Monitor normal | kabel LCD salah | cek DC, RST, dan CS ke GND |
| Layar menyala putih atau bergaris | SCL atau SDA longgar | solder ulang, perpendek kabel |
| Merah dan biru tertukar | urutan warna modul berbeda | tambah `p.rgb_order = true;` di `DisplayManager.cpp` |
| Layar tidak pernah redup | LCD tanpa kaki BLK | `LCD_HAS_BLK` ke `0` |
| Telinga menyentuh sendiri | kabel sensor terlalu panjang atau menempel kabel lain | perpendek, jauhkan, nyalakan ulang tanpa disentuh |
| Telinga tidak terasa | lakban tidak tersambung | ukur dari lakban pink ke TTP223 |
| Suara berdengung atau pecah | saringan atau GND | cek 1k, 22nF, dan GND PAM8403 |
| Menyala ulang saat bersuara | tegangan turun | pakai kabel tebal di VBAT dan GND, isi baterai |
| Hidup dari USB, mati dari baterai | dioda terbalik atau saklar | ukur VBAT, lalu 5V ESP32 (sekitar 0,3 V di bawah VBAT) |
| Baterai selalu 100% | pembagi 100k belum tersambung | ukur GPIO0: harus setengah VBAT |
| Aplikasi tidak menemukan alat | alat sedang tidur, atau memakai Wi-Fi | sentuh telinganya; di menu alat pilih Bluetooth |
| `[Mic] GAGAL` di Serial Monitor | pengaturan mic gagal dimulai | nyalakan ulang; kalau tetap, upload ulang |

## Memperbarui firmware nanti

Lewat aplikasi: Pengaturan akan menawarkan versi baru, tanpa membuka badan. Sejak firmware 5.0, `LCD_HAS_BLK`, `LCD_INVERT`, dan `SHAKE_PULSES` yang kamu pasang lewat USB disimpan di alat, jadi tidak hilang sesudah diperbarui dari aplikasi. Kalau ingin kembali ke nilai bawaan, hapus dulu isi alat dengan `pio run -t erase`, lalu upload lagi. Alarm, Wi-Fi, dan HP yang terdaftar ikut terhapus.
