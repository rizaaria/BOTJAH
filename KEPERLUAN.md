# BOTJAH: yang masih diperlukan sampai siap dipakai penuh

Diperiksa 31/12/2026. Harga bisa berubah, cek lagi sebelum bayar.

## 1. Sekarang, untuk satu alat pertama

| Keperluan | Biaya | Catatan |
|---|---|---|
| Komponen dan cetak 3D | +- Rp 335.600 + ongkir | rincian di `DAFTAR_BELANJA.md`, cara merakit di [`PANDUAN_MERAKIT.md`](PANDUAN_MERAKIT.md) |
| Solder, timah, multimeter | bila belum punya | multimeter wajib untuk mengecek jalur baterai |
| HP Android 64-bit, 2 buah | - | untuk mencoba fitur teman dan pasangan |
| Kunci Groq | gratis | sudah dipasang di perantara AI, jatahnya dibagi semua pengguna |

Yang perlu diuji di alat asli: kait telinga dan ekor, sentuh lewat lakban tembaga, suara mic dan speaker, lama baterai, panas saat mengisi, dan Bluetooth menyambung sendiri.

## 2. Server penghubung

Sekarang memakai server umum EMQX untuk uji coba: gratis, tetapi tanpa jaminan dan bisa berhenti kapan saja. Isi kiriman tetap terenkripsi. Sejak firmware 4.8, BOTJAH yang memakai Wi-Fi juga lewat server ini, jadi bila servernya mati alat kembali memakai Bluetooth.

| Pilihan | Biaya | Cukup untuk |
|---|---|---|
| Server umum (sekarang) | Rp 0 | uji coba sendiri |
| EMQX Serverless, paket gratis | Rp 0, batas belanja bisa dikunci 0 | 1 juta menit sambungan per bulan, kira-kira 20 HP yang selalu tersambung |
| VPS 1 GB + Mosquitto | mulai +- Rp 40.000-50.000 per bulan, ditambah domain | tahap jualan awal |

Saran: saat mulai dipakai beberapa orang, pindah dulu ke paket gratis EMQX Serverless. VPS dibeli setelah ada penjualan. Di aplikasi, alamatnya ada di `Social.brokerUrl`; login per pengguna perlu ditambahkan saat pindah.

## 3. Notifikasi

**Sudah** sejak aplikasi 1.9.0: kiriman teman masuk seketika lewat Firebase Cloud Messaging tanpa notifikasi tetap, gratis. Pengirimnya perantara Cloudflare yang sama dengan AI. Cara memasang: [`server/firebase`](server/firebase).

## 4. Sebelum aplikasi disebar

| Keperluan | Biaya | Catatan |
|---|---|---|
| Kunci tanda tangan aplikasi | gratis | sudah dibuat, tersimpan di laptop. Cadangkan: hilang berarti aplikasi tidak bisa diperbarui |
| Akun Google Play | US$25 sekali bayar | akun pribadi baru wajib uji tertutup dengan minimal 12 penguji selama 14 hari berturut-turut |
| Kebijakan privasi | gratis | **sudah**: [`PRIVASI.md`](PRIVASI.md). Perlu ditinjau lagi dan diberi alamat kontak sebelum masuk Play Store |
| Penjelasan layanan latar belakang | gratis | diminta Play Store untuk izin "tetap terhubung" |
| iPhone | Mac dan akun Apple Developer (tahunan) | belum dikerjakan; notifikasinya perlu Firebase |

## 5. Sebelum alatnya dijual

| Keperluan | Catatan |
|---|---|
| Sertifikat alat telekomunikasi (Komdigi, dulu SDPPI/Postel) | perangkat Bluetooth termasuk yang wajib. Biayanya belum dipastikan; tanyakan tarif terbaru di pelayanansdppi.postel.go.id |
| Keamanan Bluetooth | **sudah** ada kode pairing 6 angka (firmware 4.5), belum diuji di alat asli |
| Pembaruan firmware dari aplikasi | **sudah** lewat Bluetooth, baru diuji di emulator |
| Baterai | pakai sel berproteksi, uji isi ulang dan panas, sertakan petunjuk |
| Lisensi | cek lisensi model 3D pihak lain bila file desain ikut dijual |

## 6. Dashboard admin

Semuanya **sudah dibuat** kecuali pembayaran, dan gratis. Dasbornya ada di Firebase Hosting; cara memasang: [`server/firebase`](server/firebase). Katalog dan firmware: [`pembaruan/README.md`](pembaruan/README.md).

| Fitur | Cara | Butuh server? |
|---|---|---|
| Tambah latar belakang | **sudah**: `pembaruan/katalog.json`, dibaca aplikasi | tidak |
| Pemberitahuan aplikasi versi baru | **sudah**: nomor versi di katalog yang sama, APK di GitHub Release | tidak |
| Update firmware (OTA) | **sudah**, baru diuji di emulator: berkas di `pembaruan/`, dikirim aplikasi lewat Bluetooth | tidak |
| Daftar pengguna | **sudah**: dasbor, dengan pencarian dan saringan | Firebase |
| Jumlah alat yang tersebar | **sudah** sejak 1.9.3: kode MAC dan versi firmware dicatat di akun pemiliknya. Alat yang belum dipasangkan tidak terhitung | Firebase |
| Alat yang online | **sudah sebagian**: kapan terakhir tersambung, paling teliti per jam. Status seketika perlu server penghubung sendiri | Firebase |
| Pembayaran fitur lanjutan | lihat di bawah | ya |
| Login admin dan catatan perubahan | **sudah**: hanya akun di koleksi `admin`, dan dasbornya hanya membaca. Aktifkan verifikasi dua langkah di akun Google-nya | Firebase |

**Server:** Firebase paket Spark yang sudah dipakai sekarang. Server umum EMQX tidak boleh dipakai untuk dashboard, karena siapa pun bisa membaca dan memalsukan datanya.

**Pembayaran:**
- Aplikasi dari Play Store: fitur digital pada dasarnya wajib lewat pembayaran Google Play. Menurut Google, sebagian besar pengembang membayar potongan 15% atau kurang. Aturan untuk Indonesia sedang berubah karena putusan KPPU, jadi cek lagi saat mendaftar.
- Aplikasi dari luar Play Store: bisa memakai QRIS lewat payment gateway. Tarif Midtrans dilaporkan sekitar 0,7% per transaksi; pastikan di situs resminya.
- Status "sudah bayar" harus diputuskan server, bukan aplikasi.

**Keamanan:**
- Firmware OTA sudah ditandatangani, diperiksa alat, dan kembali ke versi lama bila gagal menyala. Sejak firmware 4.5, hanya HP yang memasukkan kode di layar alat yang bisa mengirim perintah, mendengar mic, atau memperbarui firmware.
- `code/kunci-firmware.pem` adalah kunci tanda tangannya. Cadangkan di luar laptop dan jangan dibagikan.
- MAC bisa dilihat orang di sekitar dan bisa ditiru. Untuk membuktikan kepemilikan perlu kode aktivasi rahasia di tiap alat.
- Pengguna harus diberi tahu dan menyetujui data yang dikirim. Isi pesan, suara, dan lokasi tidak perlu dikirim ke dashboard.

## Urutan yang disarankan

1. Rakit satu alat dan uji bersama HP.
2. Perbaiki hasil uji, terutama kode pairing di beberapa merek HP.
3. Coba update firmware lewat Bluetooth di alat asli (bagian 6).
4. Pindah ke EMQX Serverless gratis, coba dengan 5-10 orang.
5. Pantau jumlah alat dan yang aktif lewat dasbor.
6. Play Store dan uji 12 penguji.
7. Pembayaran, sertifikasi, dan VPS setelah ada kepastian pembeli.

Sumber: [syarat penguji Google Play](https://support.google.com/googleplay/android-developer/answer/14151465), [harga EMQX](https://docs.emqx.com/en/cloud/latest/price/pricing.html), [VPS DomaiNesia](https://www.whtop.com/id/plans/domainesia.com/148838), [biaya Google Play](https://support.google.com/googleplay/android-developer/answer/12570971?hl=en), [putusan KPPU](https://techcrunch.com/2025/01/22/google-hit-with-12-6m-fine-in-indonesia-for-monopolistic-practices-in-payment-system), [tarif Midtrans](https://docs.midtrans.com/docs/pricing), [VPS IDCloudHost](https://www.whtop.com/id/plans/idcloudhost.com/148727), [standar pelayanan sertifikasi](https://pelayanansdppi.postel.go.id/assets/pdf2/26%20-%2012082024%20-%20NON%20PARAF%20-%20SK%20STANDAR%20PELAYANAN%20SAPT%202025.pdf).
