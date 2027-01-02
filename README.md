<img src="doc/logo/logo-512.png" width="96" alt="Logo BOTJAH">

# BOTJAH

Robot kecil berbentuk kucing untuk meja, bisa juga jadi gantungan kunci. Wajahnya tampil di layar bulat, telinganya bisa disentuh, dan ia terhubung ke aplikasi Android untuk mengobrol, mengirim pelukan, dan bertukar pesan dengan teman atau pasangan.

![BOTJAH dari depan, belakang, dan isinya](doc/gambar/alat.jpg)

> Status: purwarupa. Aplikasinya sudah bisa dipakai di HP. Firmware baru diuji di emulator, dan alat fisiknya belum dirakit.

## Aplikasi

![Beranda, misi, pasangan, obrolan AI, dan rekap bulanan](doc/gambar/aplikasi.jpg)

![Login, dandani, janji pasangan, fokus, dan pengaturan](doc/gambar/aplikasi_lain.jpg)

- **BOTJAH virtual:** hampir semua fitur bisa dicoba tanpa alat. Bentuknya bisa diputar 3D dan didandani dengan telinga, ekor, pita, topi, rok, dan fotomu sebagai latar.
- **Ngobrol dengan AI,** lewat ketikan atau telinga kanan alat. Jawabannya bisa diucapkan, dan riwayatnya tersimpan.
- **Teman dan pasangan:** pesan, pelukan, dan suara yang terenkripsi dan bisa diputar di speaker alat, pertanyaan harian, janji dengan menahan dua telinga, serta main suit dan tebak gambar.
- **Menemani harian:** misi dan level, pengingat makan dan minum, alarm, fokus, tebak ekspresi, dan rekap bulanan.
- **Widget layar depan:** muka BOTJAH, lapar, dan hausnya terlihat tanpa membuka aplikasi.
- **Akun Google:** teman, level, dan obrolan kembali saat ganti HP.
- **Wi-Fi atau Bluetooth:** lewat Wi-Fi, BOTJAH tetap bisa dijangkau saat HP-mu jauh.
- **Notifikasi** masuk walau aplikasi ditutup. Tersedia bahasa Indonesia dan Inggris.

## Isi

| Folder | Isi |
|---|---|
| [`PANDUAN_MERAKIT.md`](PANDUAN_MERAKIT.md) | Merakit dari nol: kabel, firmware, pengujian, dan memasang ke badan |
| [`app`](app) | Aplikasi Flutter (Android). Bisa dipakai tanpa alat lewat BOTJAH virtual |
| [`code`](code) | Firmware ESP32-C3 (PlatformIO). Daftar pin dan arti ketukan: [`WIRING.md`](code/WIRING.md) |
| [`3D Design/BOTJAH_Cangkang`](3D%20Design/BOTJAH_Cangkang) | Cangkang (`STL_kucing`) dan aksesori (`STL_aksesori`) siap cetak, beserta pembuatnya |
| [`Ekspresi/lcd_kucing`](Ekspresi/lcd_kucing) | Gambar 19 ekspresi wajah |
| [`DAFTAR_BELANJA.md`](DAFTAR_BELANJA.md) | Komponen dan kisaran harga |
| [`pembaruan`](pembaruan) | Latar tambahan, versi aplikasi, dan firmware yang dibaca aplikasi |
| [`server/ai`](server/ai) | Perantara AI dan notifikasi gratis di Cloudflare, supaya kunci rahasia tidak ada di aplikasi |
| [`server/firebase`](server/firebase) | Login Google, cadangan akun, halaman web, dan dasbor pengelola: cara memasang dan aturannya |
| [`PRIVASI.md`](PRIVASI.md) | Kebijakan privasi aplikasi |
| [`KEPERLUAN.md`](KEPERLUAN.md) | Yang masih kurang sampai siap dipakai penuh |

## Coba langsung

- **Di browser:** [botjah-cc00f.web.app](https://botjah-cc00f.web.app) untuk mengelus, menyuapi, dan mendandani BOTJAH tanpa memasang apa pun, atau mendaftar kalau mau alatnya.
- **Aplikasi Android:** [unduh BOTJAH.apk](https://github.com/rizaaria/BOTJAH/releases/latest/download/BOTJAH.apk), buka di HP, lalu izinkan pemasangan dari browser. Lihat [spesifikasi HP](#spesifikasi-hp).
- **Tampilan 3D:** [buka di browser](https://rizaaria.github.io/BOTJAH/3D%20Design/BOTJAH_Cangkang/lihat_kucing_3d.html) untuk memutar model, membuka isinya, dan melihat jalur kabel.
- **Rakitan CAD:** [`BOTJAH_rakitan.step`](3D%20Design/BOTJAH_Cangkang/BOTJAH_rakitan.step) untuk SolidWorks/Fusion, [`BOTJAH_rakitan.glb`](3D%20Design/BOTJAH_Cangkang/BOTJAH_rakitan.glb) untuk 3D Viewer/Blender.

## Perangkat keras

ESP32-C3 Super Mini, LCD bulat GC9A01 1,28", mic INMP441, PAM8403 + speaker 20 mm, 2x TTP223 dengan lakban tembaga di telinga, SW-18010P, LiPo 603040 + TP4056. Tanpa PCB khusus. Perkiraan biaya unit pertama Rp 335.600 di luar ongkir; rinciannya di [`DAFTAR_BELANJA.md`](DAFTAR_BELANJA.md).

[**Panduan merakit**](PANDUAN_MERAKIT.md)

![Urutan memasang komponen](doc/gambar/rakit_urutan.jpg)

## Dasbor pengelola

Jumlah pengguna, alat, dan versi yang dipakai. Hanya akun yang didaftarkan pemilik proyek yang bisa membukanya, dan isi obrolan tetap tertutup. Cara memasang: [`server/firebase`](server/firebase). Data di gambar ini contoh.

![Dasbor pengelola](doc/gambar/dasbor.jpg)

## Mulai

```
# aplikasi
cd app && flutter pub get && flutter test
flutter build apk --release --target-platform android-arm,android-arm64 --split-debug-info=build/simbol

# firmware
cd code && pio run -t upload
```

## Spesifikasi HP

| | Minimal | Disarankan |
|---|---|---|
| Android | 7.0 | 10 ke atas |
| RAM | 2 GB | 3 GB ke atas |
| Prosesor | ARM 32-bit atau 64-bit | ARM 64-bit |
| Ruang kosong | 100 MB | 200 MB |
| Bluetooth | 4.0 (BLE), hanya untuk menyambung ke alat | 5.0 |
| Internet | Untuk login, teman, AI, dan pembaruan | |

Tanpa alat pun aplikasi bisa dipakai lewat BOTJAH virtual. Animasinya hemat dari awal supaya ringan di semua HP. Yang ingin lebih mulus bisa menyalakan **Animasi halus** di Pengaturan. Android 11 ke bawah perlu izin lokasi untuk mencari alat lewat Bluetooth. Angka RAM dan ruang adalah perkiraan, belum diuji di banyak HP.
