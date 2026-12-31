# BOTJAH - daftar belanja 1 unit (Tokopedia)

Harga dari halaman pencarian Tokopedia, dilihat 31/12/2026. Belum termasuk ongkir. Harga dan stok berubah, jadi cek lagi sebelum bayar.

## Komponen utama

| # | Barang | Jml | Kisaran | Dipakai di hitungan | Pastikan |
|---|---|---|---|---|---|
| 1 | [ESP32-C3 Super Mini](https://www.tokopedia.com/find/esp32-c3-super-mini) | 1 | Rp 44.500 - 53.000 | Rp 45.000 | tanpa OLED, USB-C, header belum disolder |
| 2 | [LCD bulat 1,28" GC9A01 240x240](https://www.tokopedia.com/find/gc9a01) | 1 | Rp 62.000 - 98.600 | Rp 78.000 | PCB BULAT diameter 38 mm dengan "lidah" konektor di bawah. Bukan versi "Square", bukan versi sentuh |
| 3 | [Baterai LiPo 603040 3,7 V](https://www.tokopedia.com/find/baterai-603040) | 1 | Rp 28.000 - 48.900 | Rp 36.000 | tebal maks 6,5 mm, ada papan proteksi |
| 4 | [Mic INMP441 I2S](https://www.tokopedia.com/find/inmp441) | 1 | Rp 27.750 - 51.500 | Rp 32.000 | papan bulat 14 mm |
| 5 | [TP4056 Type-C + proteksi](https://www.tokopedia.com/find/tp4056-tipe-c) | 1 | Rp 3.500 - 9.000 | Rp 6.000 | ada pad OUT+ dan OUT-, lebar maks 17,6 mm |
| 6 | [PAM8403 mini polos](https://www.tokopedia.com/find/pam8403) | 1 | Rp 4.600 - 6.400 | Rp 5.000 | tanpa potensio, tanpa Bluetooth |
| 7 | [Speaker 20 mm 8 ohm](https://www.tokopedia.com/find/speaker-mini-8-ohm) | 1 | Rp 11.400 - 11.600 | Rp 11.400 | diameter 20 mm, tebal maks 4 mm |
| 8 | [TTP223 mini](https://www.tokopedia.com/find/switch-touch-ttp) | 2 | Rp 1.100 - 6.000 / pcs | Rp 6.000 | ukuran 15 x 11 mm, BUKAN 24 x 24 mm |
| 9 | [Sensor getar SW-18010P](https://www.tokopedia.com/ejogja) | 1 | Rp 1.400 - 7.500 | Rp 1.400 | komponen polos 2 kaki, bukan modul 3/4 pin |
| 10 | [Saklar geser SS12D00](https://www.tokopedia.com/find/slide-switch-ss12d00) | 1 | Rp 650 - 2.000 | Rp 1.500 | 3 kaki |
| 11 | [Dioda 1N5819](https://www.tokopedia.com/find/1n5819) | 1 | Rp 500 - 2.000 | Rp 1.000 | bentuk tabung berkaki. WAJIB ada |

**Subtotal: Rp 223.300** (termurah sekitar Rp 186.500, termahal sekitar Rp 302.500)

## Bahan kecil (sebagian besar cukup untuk beberapa unit)

| Barang | Beli | Harga |
|---|---|---|
| [Resistor 1/4 W](https://www.tokopedia.com/find/resistor-10k): 100k (pakai 2), 10k (1), 1k (1) | 3 x 10 pcs | Rp 3.700 |
| Resistor 2,4k SMD 0603, pengganti R3 di TP4056 | 1 pack | +- Rp 1.000 (perkiraan, tidak dicari) |
| [Kapasitor keramik](https://www.tokopedia.com/find/kapasitor-keramik-100nf): 22nF, 100nF, 1uF | 1 masing-masing | Rp 1.300 |
| [Kabel silikon 30 AWG](https://www.tokopedia.com/find/awg30-silicone) | 20 m | Rp 34.000 |
| [Kapton tape 10 mm](https://www.tokopedia.com/find/kapton-tape) | 1 rol | Rp 13.500 |
| [Lakban tembaga 50 mm x 1 m](https://www.tokopedia.com/find/lakban-tembaga), untuk sentuh telinga | 1 | Rp 18.800 |
| [Sekrup M2 x 6](https://www.tokopedia.com/find/baut-m2-6mm), cari yang self-tapping (pakai 2) | 10 pcs | Rp 2.000 |
| [Karet kaki bulat 8 mm](https://www.tokopedia.com/find/rubber-feet-3m), pengganti cetakan TPU | 1 pack | Rp 6.500 |

**Subtotal: Rp 80.800**

Jalur 5V, GND, dan baterai butuh kabel lebih tebal: pakai 2 helai 30 AWG digabung.

## Cetak 3D

[Jasa cetak PLA+/PETG](https://www.tokopedia.com/find/jasa-3d-print-petg) sekitar Rp 700/gram untuk layer 0,2 mm. Satu unit kira-kira 45 gram termasuk support: **+- Rp 31.500**. Beberapa toko punya minimum order.

## Total

| | |
|---|---|
| Unit pertama | **+- Rp 335.600** + ongkir |
| Unit berikutnya (komponen utama + cetak) | **+- Rp 255.000** + ongkir |

Belum termasuk solder, timah, lem panas, dan multimeter.

Hemat ongkir: cari satu toko elektronik yang menjual nomor 5-11 dan bahan kecil sekaligus. Beli nomor 1-4 lebih dulu dan ukur sebelum mencetak; batas ukuran ada di `3D Design/BOTJAH_Cangkang/README.md`.
