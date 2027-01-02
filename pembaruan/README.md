# Pembaruan

Aplikasi membaca `katalog.json` dari GitHub Pages, paling sering tiap 12 jam. Mengubah berkas di sini lalu push = sampai ke pengguna. Untuk mengecek langsung: Pengaturan > Cek pembaruan.

## Menambah latar

Tambah satu baris di `latar`:

```json
{ "id": "mentari", "nama": "Mentari", "level": 3, "atas": "#FFB347", "bawah": "#FFF1C9", "lantai": "#E89A2E", "motif": "bintang" }
```

- `id`: huruf kecil, unik, jangan diubah sesudah dipakai orang.
- `level`: 1 sampai 10, terbuka di level itu.
- `motif`: `hati`, `bintang`, `salju`, `gelembung`, atau kosongkan.
- `nama_en`: nama dalam bahasa Inggris, boleh kosong. Catatan versi juga punya `catatan_en`.
- `gelap`: isi `true` bila latarnya gelap, supaya tulisannya putih.

Baris yang salah tulis dilewati aplikasi. Foto tidak bisa dikirim lewat katalog; pengguna memilih fotonya sendiri di Dandani.

## Aplikasi baru

Unggah `BOTJAH.apk` ke GitHub Release dulu, lalu push katalog dengan `aplikasi.versi` yang baru. Langkah lengkap: `app/README.md`.

## Firmware baru

1. Naikkan `FIRMWARE_VERSION` di `code/include/config.h`, lalu `pio run`.
2. Dari folder `code`: `~/.platformio/penv/Scripts/python.exe tools/rilis_firmware.py "Catatan untuk pengguna" "Note in English"`. Berkas dan katalog terisi sendiri.
3. Coba di satu alat dulu, baru commit dan push folder ini.

Alat hanya menerima firmware yang ditandatangani dengan `code/kunci-firmware.pem` dan versinya lebih baru. Bila firmware baru gagal menyala atau mati sebelum 10 detik, alat kembali ke versi lama. Alat dengan firmware sebelum 4.3 perlu dipasang sekali lewat kabel USB.
