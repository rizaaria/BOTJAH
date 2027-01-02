# Firebase BOTJAH

Dipakai untuk login Google, cadangan akun (Firestore), dan notifikasi (Cloud Messaging). Semuanya di paket Spark yang gratis.

## Memasang aturan Firestore (wajib, sekali)

Tanpa ini aplikasi tidak bisa menyimpan apa pun.

1. Buka [console.firebase.google.com](https://console.firebase.google.com), pilih proyeknya, lalu Firestore Database > Rules.
2. Hapus isinya, tempel seluruh isi [`firestore.rules`](firestore.rules), lalu Publish.

Aturannya: tiap orang hanya bisa membuka datanya sendiri.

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
- Firestore > `users`: nama, versi aplikasi, level, dan terakhir dipakai (`terakhir`, milidetik).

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
