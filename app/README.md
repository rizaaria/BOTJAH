# Aplikasi BOTJAH

- Pasang di HP Android 7.0 ke atas (32-bit atau 64-bit): `build/app/outputs/flutter-apk/app-release.apk`.
- Tes: `flutter test`. Lewat server sungguhan: `flutter test test/teman_langsung.dart`. Foto semua layar: `flutter test --update-goldens test/alat/foto_layar.dart`. Bangun ulang: `flutter build apk --release --target-platform android-arm,android-arm64 --split-debug-info=build/simbol`.

## Supaya tetap ringan

- Wajah (`cat_face.dart`) memakai timer 8-30 gambar per detik, bukan ticker 60-120. Jangan kembalikan ke `AnimationController..repeat()`: satu ticker saja membuat seluruh layar digambar terus.
- Badan 3D dan motif latar disimpan sebagai gambar jadi selama diam (`still_paint.dart`). Titik 3D yang sama digabung saat dimuat.
- `Performa.light` (animasi hemat) menyala dari awal di semua HP. "Animasi halus" di Pengaturan mematikannya. Dijaga oleh `test/ringan_test.dart`.

## Widget dan latar foto (Android)

- Widget (`Beranda.kt`, `res/layout/beranda.xml`): aplikasi hanya mengirim nama, level, dan kapan terakhir makan dan minum. Lapar dan hausnya dihitung di Kotlin dengan rumus yang sama dengan `Progress.need`, jadi tetap benar saat aplikasi ditutup. Android menyegarkannya tiap 30 menit. Mukanya dibuat ulang dengan `flutter test --update-goldens test/alat/gambar_widget.dart`.
- Latar foto (`Foto.kt`, `foto_latar.dart`): pemilih foto milik Android, tanpa izin galeri. Salinannya paling besar 1280 piksel, hanya di HP itu, dan dihapus saat keluar akun.

## Logo

Semua ukuran ikon dibuat dari satu gambar di `doc/logo/buat_logo.mjs`. Ubah di sana, lalu `node doc/logo/buat_logo.mjs <folder puppeteer-core>`. `doc/logo/logo-512.png` untuk Play Store.

## Misi (`lib/services/progress.dart`)

- 5 misi harian, satu dari tiap kelompok, dari 34 misi. Tidak mengulang misi kemarin, dan menyesuaikan (punya teman, punya pasangan, BOTJAH virtual).
- 3 misi mingguan dari 11, mulai Senin. Satu misi harian bisa ditukar per hari. Bonus 25 XP bila kelimanya selesai.
- XP menaikkan level (10) dan membuka latar. Ada runtutan hari dan 16 lencana. Menambah misi: tambah baris di `questPool`.

## Teman dan pasangan (`lib/services/social.dart`)

- Tambah teman: kode 8 huruf, berlaku 24 jam, permintaan harus diterima. Email tidak dibagikan ke teman.
- Isi kiriman dienkripsi dari HP ke HP (X25519, AES-GCM). Yang belum sampai dikirim ulang sampai 7 hari.
- Server penghubung: `Social.brokerUrl`, sekarang broker MQTT umum untuk uji coba. **Ganti dengan server sendiri sebelum dijual.**
- Pasangan: pertanyaan berganti tiap pukul 00.00 WIB dan sama untuk berdua, 120 pertanyaan (`questions.dart`, tambah hanya di akhir). Jawaban bisa disusulkan sampai 7 hari, 60 jawaban terakhir disimpan. Tanggal jadian dan jumlah minum hanya dibagikan ke pasangan.
- Identitas dicadangkan di akun, jadi teman kembali saat masuk di HP baru. Identitas yang sama tidak boleh aktif di dua HP: HP lama otomatis keluar.

Menghapus teman yang sedang luring dicatat 90 hari (`_gone`): begitu dia muncul, kabarnya dikirim lagi supaya kamu juga hilang dari daftarnya.

## Minum dan makan (`lib/services/water.dart`)

Catatan minum untuk pengguna, target 8 gelas. Tiap gelas dicatat, BOTJAH ikut minum. Pengingatnya mati sampai dinyalakan dari kartu di Beranda, paling banyak 8 jam per hari, dan berhenti setelah target tercapai. Jadwalnya disimpan di dua tempat: alarm Android (`Pengingat.kt`) dan BOTJAH sendiri (`DailyReminder` di firmware), jadi tetap jalan saat aplikasi ditutup atau HP jauh. Notifikasi HP bisa telat beberapa menit saat HP tidur.

Makan bekerja sama, target 3 kali. Bar lapar habis dalam 6 jam dan bar haus 3 jam, hanya dihitung pukul 06-22 (`Progress.need`). Di bawah 25% BOTJAH ikut berwajah lapar atau haus, juga di alat (firmware 4.7, lewat `...4004` isi `08` dan karakteristik alarm isi `11` dan `12`).

## Rekap bulanan (`lib/screens/recap_screen.dart`)

Ringkasan tiap hari disimpan di HP dan akun selama 400 hari (`catatan_harian`): perasaan, minum, makan, dan lainnya.

## Bahasa (`lib/lang.dart`)

Setiap tulisan ditulis `tr('Indonesia', 'English')`. Misi dan lencana berbahasa Inggris ada di `progress_en.dart` menurut id. `coupleQuestionsEn` harus sama urutannya dengan versi Indonesia. Pilihan bahasa juga dikirim ke alat.

## Jaringan (`lib/services/net.dart`)

AI disambungkan lewat jalur biasa dulu. Bila gagal atau lebih dari 2,5 detik, alamatnya ditanyakan lewat DNS terenkripsi (1.1.1.1 dan 8.8.8.8). Uji sungguhan: `flutter test test/jaringan_langsung.dart`.

## Notifikasi (Android)

`lib/services/notif.dart`, `Otak.kt`. Tiga jalur:

- Firebase (`Dorong.kt`, `pusher.dart`, perantara `server/ai` bagian `/kirim`): pengirim menunggu tanda terima 2,5 detik; bila tidak ada, HP teman dibangunkan. Isinya kiriman yang sama dan sudah terenkripsi, jadi notifikasinya dibuat oleh aplikasi penerima. Kiriman besar (suara) hanya membangunkan, isinya diambil dari perantara MQTT. Kedua HP perlu 1.9.0.
- Cadangan (`CekService.kt`): dicek kira-kira tiap 15 menit, tanpa notifikasi tetap. Saat HP tidur Android bisa menundanya lebih lama. BOTJAH lewat Bluetooth tidak dijaga saat aplikasi ditutup.
- "Jaga BOTJAH tetap terhubung" (`JagaService.kt`, pilihan): aplikasi dijaga tetap hidup, kiriman langsung masuk. Android mewajibkan satu notifikasi tetap selama menyala.

Kiriman berbunyi dan masuk bilah notifikasi, tetapi tidak melayang di atas layar. Pengingat makan dan minum memakai alarm HP (`Pengingat.kt`), jadi tidak bergantung pada keduanya.

## Akun (`account.dart`, `sync.dart`)

Kebijakan privasi tampil di aplikasi dari `assets/teks/PRIVASI.md`, salinan `PRIVASI.md`: ubah keduanya. Login Google wajib, sekali saja. `android/app/google-services.json` tidak masuk git; tanpa berkas itu, dan di browser, aplikasi berjalan tanpa login. Login dan Firestore memakai REST, bukan pustaka Firebase, supaya APK tetap kecil.

- Tersimpan di `users/{uid}` dan `users/{uid}/data/*`: satu dokumen untuk profil, kemajuan, catatan, teman, tiap obrolan AI (`c_`), dan pesan tiap teman (`p_`). Hanya yang berubah yang ditulis, tiap 5 menit dan saat aplikasi ditutup. Setelan baru yang harus ikut pindah HP: tambahkan kuncinya di `Sync._profile`.
- Keluar, pindah HP, dan hapus akun menutup semua layanan lalu membangunnya lagi (`start` di `main.dart`).
- Uji ke emulator Firebase: [`server/firebase`](../server/firebase).

## BOTJAH lewat internet (`lib/services/net_link.dart`, firmware 4.8)

Wi-Fi didaftarkan dari Pengaturan > Wi-Fi BOTJAH, dikirim lewat Bluetooth, paling banyak 3, hanya 2,4 GHz. Daftar Wi-Fi dan pembaruan firmware selalu lewat Bluetooth.

Sejak firmware 4.9 hanya satu radio yang menyala. Bawaannya Wi-Fi bila ada yang terdaftar. Bila Wi-Fi tidak ditemukan (kira-kira 20 detik), sandinya salah, atau tidak ada internet, alat bertanya sekali di layarnya: ketuk kedua telinga bersamaan = pindah ke Bluetooth, ketuk satu = nanti. Bisa juga dari menu Koneksi di alat atau halaman Wi-Fi di aplikasi. Alat mulai ulang saat pindah, dan pilihannya diingat sampai diganti.

- Kunci AES-256 dibuat alat dan hanya bisa dibaca HP yang sudah memasukkan kode pairing. Perantara umum hanya melihat byte acak. Kiriman yang direkam lalu diputar ulang ditolak (nomor sesi dan nomor urut).
- HP tetap jadi otaknya: pesan teman dan jawaban AI sampai ke alat lewat aplikasi.
- "Lupakan HP" di alat menghapus Wi-Fi dan mengganti kuncinya. Sandi Wi-Fi disimpan di memori alat tanpa enkripsi.
- Uji lewat perantara sungguhan: `flutter test test/internet_langsung.dart`.

## Suara dan obrolan dari alat (`speech.dart`, `talk.dart`)

Jawaban AI diubah jadi suara oleh text-to-speech HP (`Suara.kt`; semua mesin suara yang terpasang dicoba, bila tidak ada yang bisa bahasa Indonesia pemasangannya dibuka dari aplikasi), lalu dikirim ke speaker alat sebagai 8 kHz 8-bit; HP memutar versi jernihnya (`VoiceClip.clear`). Supaya lucu tanpa terdengar seperti robot, mesin suara membaca lebih pelan dengan nada asli, lalu hasilnya diputar lebih cepat (`VoiceStyle`). Yang dibicarakan lewat telinga kanan dijawab dan masuk riwayat walau halaman chat tertutup. Bila obrolan terakhir lebih dari 30 menit lalu, dibuat obrolan baru.

Suara teman tidak langsung dibunyikan (`BotjahLink.voiceArrived`, firmware 5.0). Aplikasi mengirim `00` + nama lewat `...4007`, alat menampilkan tawaran 60 detik, dan suaranya baru dikirim sesudah telinga kanan diketuk (`14`). Saat alat senyap hanya muncul pemberitahuan. Sesudahnya masih bisa diputar dari obrolan teman, di HP atau di alat.

## Janji dua telinga (`vow_sheet.dart`, firmware 4.8)

Mengajak atau menerima pasangan dengan menahan kedua telinga BOTJAH 3 detik. Karakteristik `...4004`: `09` + langkah (0 mengajak, 1 diajak, 2 batal) + nama, `0A` + nama saat resmi. Tanpa alat, telinganya ditahan di layar HP.

## Bentuk alat

Warna, telinga, dan ekor bawaan ada di `code/include/config.h` (`DEFAULT_COLOR`, `DEFAULT_EARS`, `DEFAULT_TAIL`). Aplikasi membacanya saat tersambung (`...400b`, 4 byte: versi 1, warna, telinga, ekor). Mencoba bentuk lain di Dandani hanya mengubah aplikasi, kecuali ditekan "Simpan ke BOTJAH".

## Pesan di layar alat (`lcd_text.dart`)

Paling panjang 600 huruf, dikirim per 150 lewat `...4003`: `[panjang judul][judul][pesan]`, lalu sambungannya `[255][pesan]` (firmware 4.9; firmware lama hanya menampilkan 150 huruf pertama). Dua baris per halaman, berganti tiap 2,5 detik. Ketuk telinga kanan = halaman berikutnya, telinga kiri = tutup.

## Kode alat

Dibaca dari `...400c` (9 byte: versi 1, MAC 6 byte, versi firmware mayor dan minor) lewat `DeviceInfo`.

## Wajah saat chat AI

Firmware 4.6, lewat karakteristik pasangan `...4004`: `05` berpikir, `06` + detik = bicara, `07` gagal. Firmware lama mengabaikannya.

## Kode pairing

Firmware 4.5 ke atas meminta kode. `BleService` membaca `...400c` dulu; bila alat meminta kode, kotak bawaan Android dibuka, dan baru sesudah itu aplikasi mengirim jam dan mendengarkan alat. Bila dibatalkan, aplikasi tidak bertanya lagi sampai "Masukkan kode" di Pengaturan ditekan. Bila alat sudah melupakan HP ini, kunci lama di HP dihapus pada kegagalan kedua. Alurnya diuji di `test/pairing_test.dart` memakai alat tiruan.

## Pembaruan (`lib/services/updates.dart`)

Katalog dicek paling sering tiap 12 jam dan disimpan untuk dipakai offline. Firmware dikirim oleh `ota_sender.dart` per blok 4 KB lewat `...400d` (perintah dan jawaban) dan `...400e` (isi). Aturannya ada di `code/src/system/OtaManager.h`.

## Merilis APK

1. Naikkan `version` di `pubspec.yaml` (angka sesudah `+` wajib naik), `appVersion` di `lib/services/updates.dart`, dan `aplikasi.versi` di `../pembaruan/katalog.json`. `flutter test` gagal bila ketiganya berbeda.
2. Bangun APK release dan unggah sebagai `BOTJAH.apk` ke GitHub Release (jangan dicentang pre-release).
3. Baru sesudah itu push `katalog.json`, supaya kabar versi baru tidak mendahului berkasnya.

Kunci tanda tangan ada di `android/botjah-rilis.jks` dan `android/key.properties`, tidak masuk git. Cadangkan keduanya: tanpa kunci yang sama, versi baru tidak bisa menimpa versi lama.

## AI

Pengaturan > AI. Pilihan: AI BOTJAH (perantara bersama, tanpa kunci, lihat [`../server/ai`](../server/ai)), Groq dengan kunci sendiri, laptop (Ollama/llama.cpp), atau jawaban bawaan. AI BOTJAH muncul dan dipakai dari awal bila `"ai"` di katalog berisi alamatnya.
Kunci tidak pernah ditulis di kode. Di Android disimpan terenkripsi, di browser hanya di memori.
Menguji model laptop: `flutter test test/ai_langsung.dart --dart-define=MODEL=gemma4:e2b`.

Riwayat obrolan (`ai_chat.dart`) disimpan di HP saja, sampai 50 obrolan dan 100 pesan per obrolan. Saat dilanjutkan, 10 pesan terakhir dikirim ke AI sebagai ingatan. Pesan kesalahan tidak disimpan.

## Kiriman dari alat (Bluetooth)

| Karakteristik | Isi |
|---|---|
| quick action `...4008` | `00` peluk, `01` cubit, `02` mood ring, `10` mulai rekam, `11` + 3 byte jumlah data = selesai, `12` berhenti bicara, `13` kedua telinga ditahan, `14` putar suara teman |
| audio `...4006` | PCM 8-bit, 8 kHz, mono, 160 byte per paket |

Diterima hanya saat aplikasi terbuka dan terhubung. Suara disimpan di memori saja dan hilang saat aplikasi ditutup.
