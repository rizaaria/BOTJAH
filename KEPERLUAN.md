# BOTJAH: yang masih diperlukan sampai siap dipakai penuh

Diperiksa 31/12/2026. Harga bisa berubah, cek lagi sebelum bayar.

## 1. Sekarang, untuk satu alat pertama

| Keperluan | Biaya | Catatan |
|---|---|---|
| Komponen dan cetak 3D | +- Rp 335.600 + ongkir | rincian di `DAFTAR_BELANJA.md` |
| Solder, timah, multimeter | bila belum punya | multimeter wajib untuk mengecek jalur baterai |
| HP Android 64-bit, 2 buah | - | untuk mencoba fitur teman dan pasangan |
| Kunci Groq | gratis | dibuat sendiri tiap pengguna, ada batas pemakaian harian |

Yang perlu diuji di alat asli: kait telinga dan ekor, sentuh lewat lakban tembaga, suara mic dan speaker, lama baterai, panas saat mengisi, dan Bluetooth menyambung sendiri.

## 2. Server penghubung

Sekarang memakai server umum EMQX untuk uji coba: gratis, tetapi tanpa jaminan dan bisa berhenti kapan saja. Isi kiriman tetap terenkripsi.

| Pilihan | Biaya | Cukup untuk |
|---|---|---|
| Server umum (sekarang) | Rp 0 | uji coba sendiri |
| EMQX Serverless, paket gratis | Rp 0, batas belanja bisa dikunci 0 | 1 juta menit sambungan per bulan, kira-kira 20 HP yang selalu tersambung |
| VPS 1 GB + Mosquitto | mulai +- Rp 40.000-50.000 per bulan, ditambah domain | tahap jualan awal |

Saran: saat mulai dipakai beberapa orang, pindah dulu ke paket gratis EMQX Serverless. VPS dibeli setelah ada penjualan. Di aplikasi, alamatnya ada di `Social.brokerUrl`; login per pengguna perlu ditambahkan saat pindah.

## 3. Notifikasi

Sudah berjalan di Android tanpa server, dengan menjaga aplikasi tetap hidup. Kelemahannya: ada ikon tetap di bilah notifikasi, sedikit menambah pemakaian baterai, dan sebagian merek HP mematikannya bila "Mulai otomatis" tidak diizinkan. Versi yang lebih andal memakai Firebase Cloud Messaging; Firebase-nya gratis, tetapi butuh server dari bagian 2 untuk memicunya.

## 4. Sebelum aplikasi disebar

| Keperluan | Biaya | Catatan |
|---|---|---|
| Kunci tanda tangan aplikasi | gratis | sekarang masih kunci percobaan. Simpan baik-baik: hilang berarti aplikasi tidak bisa diperbarui |
| Akun Google Play | US$25 sekali bayar | akun pribadi baru wajib uji tertutup dengan minimal 12 penguji selama 14 hari berturut-turut |
| Kebijakan privasi | gratis (halaman web) | wajib untuk Play Store, karena ada Bluetooth, suara, dan pesan |
| Penjelasan layanan latar belakang | gratis | diminta Play Store untuk izin "tetap terhubung" |
| iPhone | Mac dan akun Apple Developer (tahunan) | belum dikerjakan; notifikasinya perlu Firebase |

## 5. Sebelum alatnya dijual

| Keperluan | Catatan |
|---|---|
| Sertifikat alat telekomunikasi (Komdigi, dulu SDPPI/Postel) | perangkat Bluetooth termasuk yang wajib. Biayanya belum dipastikan; tanyakan tarif terbaru di pelayanansdppi.postel.go.id |
| Keamanan Bluetooth | sekarang siapa pun di dekat alat bisa menyambung. Perlu kode pairing |
| Pembaruan firmware dari aplikasi | sekarang hanya lewat kabel USB |
| Baterai | pakai sel berproteksi, uji isi ulang dan panas, sertakan petunjuk |
| Lisensi | cek lisensi model 3D pihak lain bila file desain ikut dijual |

## Urutan yang disarankan

1. Rakit satu alat dan uji bersama HP.
2. Perbaiki hasil uji, tambah kode pairing.
3. Pindah ke EMQX Serverless gratis, coba dengan 5-10 orang.
4. Kunci tanda tangan, Play Store, dan uji 12 penguji.
5. Sertifikasi dan VPS setelah ada kepastian pembeli.

Sumber: [syarat penguji Google Play](https://support.google.com/googleplay/android-developer/answer/14151465), [harga EMQX](https://docs.emqx.com/en/cloud/latest/price/pricing.html), [VPS DomaiNesia](https://www.whtop.com/id/plans/domainesia.com/148838), [VPS IDCloudHost](https://www.whtop.com/id/plans/idcloudhost.com/148727), [standar pelayanan sertifikasi](https://pelayanansdppi.postel.go.id/assets/pdf2/26%20-%2012082024%20-%20NON%20PARAF%20-%20SK%20STANDAR%20PELAYANAN%20SAPT%202025.pdf).
