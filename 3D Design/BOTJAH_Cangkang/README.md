# BOTJAH - cangkang 3D

## BOTJAH BOLA MODULAR (versi yang dipakai)

Buka `lihat_kucing_3d.html` di browser: putar, buka isi, ganti warna, telinga, dan ekspresi. Pilih **Kabel** untuk melihat jalur kabel, lakban tembaga, dan perkiraan panjang potongnya. Gambar: `preview_kucing.png`. File cetak: `STL_kucing`.

Bola diameter 55,6 mm; dengan kaki, telinga kucing, dan ekor 55,6 x 45,4 x 70,4 mm (lebar x tebal x tinggi). Badan miring (layar mendongak 12 derajat): 55,6 x 48,7 x 71,0 mm. Total dengan komponen +-65 g. Belum pernah dicetak.

| File STL | Jumlah | Bahan / warna |
|---|---|---|
| `badan_tegak_depan/belakang` ATAU `badan_miring_depan/belakang` | 1 + 1 | PLA+ atau PETG, warna badan. Pilih satu, jangan dicampur |
| `telinga_klasik_kiri/kanan` (atau `mungil`, `lancip`, `beruang`, `kelinci`) | 2 | PLA+/PETG, warna badan |
| `ekor_kucing`, `ekor_beruang`, atau `ekor_kelinci` | 1 | PLA+/PETG, warna badan |
| `klip_x3` | 3 (cetak 4-5 untuk cadangan) | **PETG**, karena kaitnya lentur |
| `telinga_*_pink` | 2 | pink |
| `alas_kaki_TPU_x4` | 4 | TPU; atau ganti karet tempel bulat 8 mm |

| Komponen | Ukuran di model | Sumber ukuran |
|---|---|---|
| LCD GC9A01 1,28" | PCB bulat 38,03 mm, bagian konektor lebar 23 mm sampai 26,8 mm dari pusat, kaca 35,6 mm, tebal 3,5 mm tanpa header | hasil ukur modul MSP1281 (github.com/medpex/display-case-gc9a01) |
| ESP32-C3 Super Mini | 18 x 24 x 4,1 mm termasuk USB | CAD (github.com/mrtnvgr/KiCad_ESP32-C3-SuperMini) |
| TP4056 + proteksi (USB-nya tidak dipakai) | 29 x 17,3 x 4,2 mm | datasheet AZ-Delivery |
| INMP441, PAM8403, saklar geser | 14,2 mm / 21,5 x 18 x 3,2 / 8,6 x 3,9 mm | CAD di folder `Mentahan` |
| LiPo 603040 | 40 x 30 x 6,1 mm | kode ukuran baterai |
| Speaker 20 mm, SW-18010P, 2x TTP223 (15 x 11) | lihat `komponen_asli.py` | ukuran umum, ukur dulu barangnya |

Cetak: layer 0,16-0,2 mm, 3 dinding, infill 15%. Badan, telinga, dan ekor pakai support. Klip dicetak rebah, tanpa support, infill 100%. Tidak perlu printer multi-warna. **Cetak dulu `klip_x3`, `badan_*_depan`, dan satu telinga** untuk mencoba kait; bila sesak/longgar ubah `SLOT` di `gen_kucing.py`.

Semua telinga dan ekor cocok untuk kedua badan. Ujung atas ekor kucing hanya menempel, tidak berkait; beri sedikit selotip dobel bila goyang.

Klip: ujung polos dilem ke dalam soket telinga/ekor (lem HANYA di ujung itu, kaki klip harus bebas bergerak), ujung berkait ditekan ke lubang badan sampai klik. Melepas: tarik lurus keluar. Telinga kucing baru: tambah satu baris angka di `KUCING` dan namanya di `SETS`. Bentuk lain: `telinga()` dan `profil()`; klip dan badan tidak berubah.

Sentuh telinga (rancangan, belum dicoba di alat asli), lihat `cara_sambung_telinga.png`:
1. Tempel lakban tembaga di ceruk telinga, sisakan ekor lebar 3 mm, masukkan lewat celah 4,4 x 1 mm ke soket klip. Pasang sisipan pink di atasnya.
2. Tempel ekor lakban di sisi depan lidah TENGAH klip sampai ujung bawah, jangan kena dua kait lenturnya. Lem klip ke telinga.
3. Tempel lakban kedua (lebar 3 mm) di tepi depan slot badan, lipat ke dalam badan. Kedua lakban bersentuhan saat telinga dipasang.
4. Solder kabel tipis sependek mungkin dari lakban slot ke bidang sentuh TTP223. Bila tidak ada titik solder, kerik sedikit lapisan di bidang itu. Isolasi dengan Kapton.
5. Bidang sentuh TTP223 menghadap ke BELAKANG, sisi chip ke baterai (beri Kapton). Jangan pegang telinga saat baru dinyalakan karena TTP223 sedang kalibrasi.
Coba dulu di meja sebelum dirakit. Lem dan perekat lakban ada yang tidak menghantar: sambungan antar potongan lakban lebih baik disolder.

Rakit: lepas semua header > LCD dari dalam, konektor ke BAWAH > ESP32 di tengah kiri, soket USB masuk ke lubang di dinding > TP4056 berdiri di kanannya, menempel ke rusuk penahan > mic di atas ESP32 > sensor getar di kanan > isolasi Kapton > baterai > PAM8403 dan 2 TTP223 di belakang baterai > speaker di ring belakang, saklar di dasar > tutup, 2 sekrup M2x6 dari bawah > alas kaki > telinga dan ekor. Tali gantungan diikat ke palang yang tenggelam di puncak belakang.

Colokan: hanya satu lubang USB-C 9,6 x 3,8 mm di sisi kiri, untuk mengisi baterai dan memprogram. ESP32 harus terpasang rapat ke dinding supaya colokan masuk penuh; beri lem panas di ujung papannya.

### Aksesori

`STL_aksesori`, dibuat oleh `gen_aksesori.py`. Bentuk yang sama dipakai di aplikasi dan halaman web. Badan, klip, dan telinga tidak berubah. Belum pernah dicetak; di komputer semuanya lolos uji tabrakan dengan badan, layar, mic, dan colokan.

![Aksesori BOTJAH](aksesori.jpg)

| File | Bahan | Cara memasang |
|---|---|---|
| `pita_telinga_*`, `bunga_telinga_*` + `bunga_tengah` | PLA+ | Punggungnya pas dengan satu jenis telinga kanan. Lem ke telinga **cadangan**, lalu ganti telinganya lewat klip |
| `mahkota`, `topi` + `topi_pompom` | PETG, supaya penjepitnya lentur | Tekan ke palang gantungan di puncak belakang. Selama dipakai, BOTJAH tidak bisa digantung |
| `rok_TPU` | **TPU**, harus lentur saat dipasang | Lepas ekornya, masukkan dari bawah, lalu tekan pita belakangnya ke klip di lubang ekor |

Untuk mencoba kait, cetak dulu `mahkota` dan `rok_TPU`. Kalau penjepit mahkota sesak atau longgar, ubah angka 1.78 di `penjepit()`.

### Muat atau tidak

`cek_muat.py` (jalan otomatis dari `gen_kucing.py`) memeriksa kedua badan: tabrakan, jarak antar komponen, dan apakah tiap komponen bisa dimasukkan satu per satu sesuai urutan rakit lalu cangkang ditutup. Hasil: lolos. Ruang dalam 61,6 cm3, komponen 15,5 cm3.

Ini hanya di komputer. Ukur dulu barangnya; batas terbesar yang masih masuk:

| Komponen | Ukur | Maksimal |
|---|---|---|
| LCD | diameter PCB bulat | 38,4 mm |
| ESP32-C3 | lebar x panjang termasuk USB | 18,3 x 24,2 mm |
| TP4056 | lebar | 17,6 mm |
| Baterai | tebal x lebar x panjang | 6,5 x 30,5 x 41 mm |
| Solder di belakang ESP32 dan TP4056 | tonjolan | 0,5 mm (celah ke baterai 0,7-0,8 mm, termasuk Kapton) |

Versi sebelumnya: `_arsip/kucing_duduk`, `_arsip/telinga_runcing`, `_arsip/ekor_lepas`. Diagram kabel: `code/WIRING.md`.

Ubah: `gen_kucing.py` (badan), `komponen_asli.py` (komponen), `kabel.py` (kabel dan lakban), lalu `buat_penampil.py`. Untuk 3D di aplikasi: `buat_mesh_app.py`. Butuh numpy scipy trimesh manifold3d scikit-image.

## MINI BULAT (versi sebelumnya) - `preview_bulat.png`

| | `STL_bulat_lolin` | `STL_bulat_c3` |
|---|---|---|
| Badan | diameter 64,4 x tebal 32 mm | diameter 62,4 x tebal 30 mm |
| Board | LOLIN32 Lite | ESP32-C3 Super Mini + TP4056 Type-C proteksi + 2x TTP223 |
| LCD | ST7789 1,54" 240x240 (44 x 32 x 4 mm) | sama |
| Baterai maks. | 40 x 30 x 6,4 mm (603040) | sama |
| Lainnya | INMP441, PAM8403, speaker 20 mm, SW-18010P polos, saklar geser | sama |

Tanpa servo, RTC, level shifter, step-up, ADXL345.

Satu karakter = `depan` + `belakang` (sama untuk semua) + `muka_*` + 2 `telinga_*`.
Cetak PLA+/PETG, layer 0,2 mm, 3 dinding, infill 15%, support aktif. Total +-28 g.
Lebih cepat dan rapi: badan satu warna, muka dan telinga warna lain (tidak perlu printer multi-warna).

Rakit (lolin): lepas semua header > LCD dari dalam, geser sampai gambar pas di jendela, lalu tempel > lem `muka` > ESP32 di belakang LCD (USB kanan, ujung lain menempel ke rusuk penahan) > isolasi Kapton > baterai > PAM8403 > speaker dan saklar di dinding belakang, mic di dinding kiri > tutup, 2 sekrup M2x6 dari bawah > lem telinga.
Foil tembaga di dalam telinga disolder ke kabel lewat lubang di pasak telinga.

Ubah ukuran: edit daftar `C` di `gen_bulat.py`, lalu `python gen_bulat.py lolin` atau `python gen_bulat.py c3`.

---
# Versi kotak (lama)

Preview semua varian: `preview.png`. Satu badan dipakai untuk 4 karakter; yang diganti hanya telinga (kucing, beruang, kelinci, kodok).

| | FULL (meja) | MINI (gantungan kunci) |
|---|---|---|
| Badan L x T x H, tanpa telinga/kaki/ring | 66,8 x 49,2 x 50,7 mm | 61,4 x 26,8 x 47,8 mm |
| Isi | semua komponen BOM V3.2 | tanpa servo, RTC, level shifter, step-up |
| Telinga | digerakkan 2x SG90 | diam, bisa jadi sensor sentuh |
| Baterai maksimal | 50 x 34 x 8,4 mm | 40 x 30 x 6,4 mm |

## Cetak
- PLA+ atau PETG (PETG lebih baik untuk gantungan), layer 0,2 mm, 3 dinding, infill 15%.
- STL `depan` dan `belakang` sudah direbahkan pada sisi rata. Support hanya perlu untuk kaki dan ring.
- Cetak SATU set dulu. Yang perlu dites: kelonggaran lidah (`CLR`), lubang USB, horn servo.

## Rakit FULL
1. Lepas semua pin header, solder kabel langsung ke pad. Header membuat modul tidak muat.
2. LCD masuk dari dalam ke jendela depan, kunci dengan double tape/lem tembak di sudut PCB.
3. Sekrup 2 servo ke `dudukan_servo`; as servo menghadap atas dan ke sisi depan. Tempel PAM8403 dan ADXL345 di bawah pelat, di antara servo.
4. Ke cangkang belakang: ESP32 tegak di dinding belakang (USB di sisi kiri dilihat dari depan), saklar, speaker di ring atas.
5. Baterai di lantai. RTC di tengah atasnya; level shifter + elco di bawah servo kiri; step-up di bawah servo kanan.
6. Geser dudukan servo ke rel, tempel mic di cangkang depan, tutup, 2 sekrup M2x6 dari bawah.
7. Set servo ke posisi tengah, pasang horn 2 lengan (potong jadi total 14 mm), lalu lem telinga ke horn.

## Rakit MINI
Urutan dari depan: LCD > ESP32 (USB di sisi kanan) > baterai > speaker, mic, PAM8403, ADXL345. Beri busa/isolasi Kapton di kedua sisi baterai. Telinga masuk ke slot atas; tersedia lubang kabel untuk foil tembaga.

Wiring usulan (BELUM ada di firmware): foil telinga ke GPIO32 (T9) dan GPIO33 (T8); INT ADXL pindah ke GPIO34; deteksi saklar pindah ke GPIO35; PAM8403 diberi daya langsung dari baterai lewat saklar.

## Ubah ukuran
Ukuran dan posisi komponen ada di `layout.py`, bentuk di `gen.py`. Badan dihitung ulang otomatis mengikuti komponen.

    pip install numpy scipy trimesh manifold3d
    python gen.py

Skrip melaporkan tabrakan antar bagian, sapuan telinga +-40 derajat, dan STL yang tidak rapat. Folder `_rakit` berisi semua bagian + model kotak komponen (`k_*`) pada posisi terpasang.

Model komponen di `_model_asli` (`.stp`, `.stl`) tidak ikut di repo karena izin sebarnya belum jelas. Tanpa berkas itu STL cetak dan penampil tetap bisa dipakai; hanya pembuatan ulang penampil yang membutuhkannya.

## Rakitan (assembly)

`python rakitan.py [telinga] [ekor] [tegak|miring]` membuat dua berkas berisi semua bagian di posisi terpasang: cangkang, komponen, 35 kabel, dan lakban tembaga.

- `BOTJAH_rakitan.step`: untuk CAD, satuan mm, tiap bagian bernama dan dikelompokkan. Permukaan disederhanakan maks 0,1 mm menjadi bidang datar, dan ESP32 serta mic memakai bentuk selubung. Cocok untuk melihat susunan dan mengukur, bukan untuk mencetak atau mengubah fitur.
- `BOTJAH_rakitan.glb`: berwarna dan halus, untuk 3D Viewer Windows atau Blender.

Untuk mencetak tetap pakai `STL_kucing`. Model ESP32 berasal dari github.com/mrtnvgr/KiCad_ESP32-C3-SuperMini, yang tidak mencantumkan lisensi.
