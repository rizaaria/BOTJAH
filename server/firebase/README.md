# Firebase BOTJAH

Dipakai untuk login Google, cadangan akun (Firestore), notifikasi (Cloud Messaging), dan dasbor pengelola (Hosting). Semuanya di paket Spark yang gratis.

## Memasang aturan Firestore (wajib, sekali)

Tanpa ini aplikasi tidak bisa menyimpan apa pun.

1. Buka [console.firebase.google.com](https://console.firebase.google.com), pilih proyeknya, lalu Firestore Database > Rules.
2. Hapus isinya, tempel seluruh isi [`firestore.rules`](firestore.rules), lalu Publish.

Aturannya: tiap orang hanya bisa membuka datanya sendiri. Pengelola bisa membaca daftar akun, tetapi tidak isi cadangannya.

**Setiap kali aturannya berubah, pasang dulu aturan baru, baru rilis aplikasinya.** Kalau terbalik, pencadangan di aplikasi baru ditolak.

## Memasang dasbor pengelola (sekali)

1. Di Firebase: Project settings > General > Your apps > ikon **</>** (Web). Beri nama `Dasbor`, lalu Register app. Kode yang ditampilkan tidak perlu disalin.
2. Di PowerShell, dengan `ID-PROYEK` diganti Project ID-mu:

```
cd server/firebase
npx firebase-tools@14 login
npx firebase-tools@14 deploy --project ID-PROYEK --only "firestore:rules,hosting"
```

   Ini sekaligus memasang aturan Firestore terbaru.

3. Buka `https://ID-PROYEK.firebaseapp.com`, lalu masuk. Halaman akan menolak dan menampilkan UID-mu. Salin.
4. Di Firebase: Firestore Database > Start collection. Collection ID `admin`, Document ID = UID tadi, isi satu field `aktif` = `true`, lalu Save.
5. Muat ulang dasbornya.

Mencabut akses: hapus dokumennya dari koleksi `admin`. Koleksi itu hanya bisa diubah dari Console, jadi aktifkan verifikasi dua langkah di akun Google-mu. Setelah mengubah folder `dasbor`, jalankan lagi perintah `deploy`.

Yang perlu diketahui:
- "Terakhir aktif" dicatat paling sering sekali tiap jam, jadi bukan status online seketika.
- Kode alat dan firmware tercatat sejak aplikasi 1.9.3, sesudah alatnya dipasangkan. Kalau alatnya dilepas atau akunnya dihapus, catatannya ikut hilang.
- Setiap kali dimuat, dasbor membaca satu dokumen per pengguna dari jatah 50.000 per hari.

## Memasang notifikasi (sekali)

1. Di Firebase: Project settings > Service accounts > Generate new private key. Simpan berkasnya **di luar folder proyek ini**. Isinya kunci rahasia: jangan dikirim ke chat atau GitHub.
2. Di PowerShell:

```
cd server/ai
npx wrangler deploy
Get-Content "C:\lokasi\berkas-kunci.json" -Raw | npx wrangler secret put FIREBASE_KUNCI
```

3. Buka alamat perantaranya di browser. Harus tampil `"notifikasi":true`.
4. Hapus berkas kuncinya dari laptop. Kalau perlu lagi, buat yang baru.

## Melihat pengguna

- Authentication > Users: email, tanggal daftar, dan terakhir masuk.
- Dasbor pengelola di atas, atau Firestore > `users`.

## Batas gratis Firestore

1 GiB data, 50.000 baca dan 20.000 tulis per hari. Aplikasi hanya menulis yang berubah, paling sering tiap 5 menit, dan saat ditutup. Bila jatah habis, pencadangan berhenti sementara dan dicoba lagi; tidak ada tagihan selama memakai Spark.

## Menguji

Butuh Java dan Node.js. Aturan dan login diuji ke emulator resmi, tanpa menyentuh data sungguhan:

```
cd server/firebase
npx firebase-tools@14 emulators:start --project demo-botjah
cd ../../app
flutter test test/akun_langsung.dart
```

Hitungan dasbor: `node uji.mjs`.
