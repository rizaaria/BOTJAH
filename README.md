# BOTJAH

Robot kecil berbentuk kucing untuk meja, bisa juga jadi gantungan kunci. Wajahnya tampil di layar bulat, telinganya bisa disentuh, dan ia terhubung ke aplikasi Android untuk mengobrol, mengirim pelukan, dan bertukar pesan dengan teman atau pasangan.

![Alat dan jalur kabelnya](doc/gambar/alat.png)

![Aplikasi](doc/gambar/aplikasi.png)

> Status: purwarupa. Firmware diuji di emulator dan aplikasi lewat tes otomatis. Alat fisiknya belum dirakit.

## Isi

| Folder | Isi |
|---|---|
| [`app`](app) | Aplikasi Flutter (Android). Bisa dipakai tanpa alat lewat BOTJAH virtual |
| [`code`](code) | Firmware ESP32-C3 (PlatformIO). Kabel dan upload: [`WIRING.md`](code/WIRING.md) |
| [`3D Design/BOTJAH_Cangkang`](3D%20Design/BOTJAH_Cangkang) | Cangkang siap cetak (`STL_kucing`) dan pembuatnya |
| [`Ekspresi/lcd_kucing`](Ekspresi/lcd_kucing) | Gambar 19 ekspresi wajah |
| [`DAFTAR_BELANJA.md`](DAFTAR_BELANJA.md) | Komponen dan kisaran harga |
| [`pembaruan`](pembaruan) | Latar tambahan, versi aplikasi, dan firmware yang dibaca aplikasi |
| [`KEPERLUAN.md`](KEPERLUAN.md) | Yang masih kurang sampai siap dipakai penuh |

## Coba langsung

- **Aplikasi Android:** [unduh BOTJAH.apk](https://github.com/rizaaria/BOTJAH/releases/latest/download/BOTJAH.apk), buka di HP, lalu izinkan pemasangan dari browser.
- **Tampilan 3D:** [buka di browser](https://rizaaria.github.io/BOTJAH/3D%20Design/BOTJAH_Cangkang/lihat_kucing_3d.html) untuk memutar model, membuka isinya, dan melihat jalur kabel.
- **Rakitan CAD:** [`BOTJAH_rakitan.step`](3D%20Design/BOTJAH_Cangkang/BOTJAH_rakitan.step) untuk SolidWorks/Fusion, [`BOTJAH_rakitan.glb`](3D%20Design/BOTJAH_Cangkang/BOTJAH_rakitan.glb) untuk 3D Viewer/Blender.

## Perangkat keras

ESP32-C3 Super Mini, LCD bulat GC9A01 1,28", mic INMP441, PAM8403 + speaker 20 mm, 2x TTP223 dengan lakban tembaga di telinga, SW-18010P, LiPo 603040 + TP4056. Tanpa PCB khusus.

## Mulai

```
# aplikasi
cd app && flutter pub get && flutter test
flutter build apk --release --target-platform android-arm64

# firmware
cd code && pio run -t upload
```
