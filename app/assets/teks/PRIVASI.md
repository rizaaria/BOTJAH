# Kebijakan privasi BOTJAH

Berlaku sejak 2 Januari 2027, untuk aplikasi BOTJAH versi 1.12.0 ke atas dan halaman web BOTJAH. [English below](#botjah-privacy-policy).

## Yang disimpan di akunmu

Kamu masuk dengan Google. Kata sandi Google-mu tidak pernah kami terima.

| Data | Untuk apa |
|---|---|
| Nama, email, tanggal daftar, terakhir dipakai, versi aplikasi, level | mengenali akunmu |
| Kode alat BOTJAH-mu, versi firmware-nya, dan kapan terakhir tersambung | mengetahui jumlah alat yang dipakai dan membantu bila ada masalah |
| Nama dan dandanan BOTJAH, alarm, pengingat makan dan minum | kembali saat ganti HP |
| Level, misi, dan catatan harian (perasaan, minum, makan) | misi dan rekap bulanan |
| Obrolan dengan AI | riwayat obrolan |
| Daftar teman dan pasangan, pesan, jawaban pertanyaan pasangan, dan kunci identitasmu | teman dan pesan tidak hilang saat ganti HP |

Semuanya disimpan di Google Firebase. Pengguna lain tidak bisa membukanya. **Pengelola BOTJAH secara teknis bisa membuka data ini**, karena cadangannya tidak dikunci dengan kata sandi milikmu. Halaman pengelola hanya menampilkan dua baris pertama tabel di atas, bukan obrolan atau pesanmu. Jangan menulis kata sandi atau data yang sangat rahasia di obrolan.

## Yang tidak disimpan di akun

Pesan suara, rekaman dari BOTJAH, sandi Wi-Fi, kunci AI milikmu sendiri, dan foto latar. Foto latar hanya ada di HP-mu. Aplikasi hanya menerima foto yang kamu pilih, bukan seluruh galeri, dan data lokasinya dibuang.

## Yang lewat layanan lain

- **AI:** tulisan dan rekaman yang kamu kirim ke AI diproses oleh Groq (Amerika Serikat), lewat perantara di Cloudflare. Perantara kami tidak menyimpan isinya.
- **Suara BOTJAH:** dibuat oleh mesin suara di HP-mu. Bila kamu memilih pengisi suara yang butuh internet, kalimatnya dikirim ke penyedia mesin itu, biasanya Google.
- **Kiriman ke teman:** dienkripsi dari HP-mu sampai HP temanmu. Server penghubung (EMQX), Cloudflare, dan Firebase Cloud Messaging hanya membawa isi yang sudah terkunci.
- **Notifikasi:** bila dinyalakan, HP-mu mendapat alamat notifikasi dari Google. Alamat ini dibagikan ke teman-temanmu supaya kiriman mereka bisa membangunkan HP-mu, dan tersimpan di data mereka. Mematikan notifikasi mencabutnya.
- **Pembaruan:** aplikasi mengecek versi baru di GitHub.

## Halaman web

Bermain dengan BOTJAH di halaman web tidak perlu login. Kami hanya menghitung berapa kali halaman dibuka dan tombol unduh diklik, tanpa mencatat siapa.

Kalau kamu mendaftar untuk alatnya, yang disimpan: nomor WhatsApp atau email, nama panggilan bila diisi, harga yang kamu pilih, bentuk BOTJAH pilihanmu, dan waktunya. Data ini disimpan di Cloudflare, hanya bisa dibuka pengelola, dan hanya dipakai untuk mengabari soal alat BOTJAH. Batalkan lewat tombol di halaman yang sama, dari browser yang kamu pakai mendaftar, dan datanya langsung dihapus. Salinan pemulihan milik Cloudflare ikut hilang paling lama 30 hari kemudian.

Kami tidak memasang iklan, tidak memakai pelacak, dan tidak menjual data.

## Menghapus data

- **Hapus akun:** Pengaturan > akunmu > Hapus akun. Semua isi akun dihapus saat itu juga dan tidak bisa dikembalikan. Pesan yang sudah sampai di HP teman tetap ada pada mereka.
- **Keluar:** hanya menghapus data dari HP itu.

Ada pertanyaan? Tulis di [halaman Issues](https://github.com/rizaaria/BOTJAH/issues). Halaman itu terbuka untuk umum, jadi jangan menulis data pribadi di sana.

---

# BOTJAH privacy policy

Effective January 2, 2027, for BOTJAH app version 1.12.0 and later and the BOTJAH web page.

## What is saved to your account

You sign in with Google. We never receive your Google password.

| Data | Why |
|---|---|
| Name, email, sign-up date, last use, app version, level | to recognize your account |
| Your BOTJAH's device code, its firmware version, and when it last connected | to know how many devices are in use and to help with problems |
| BOTJAH's name and outfit, alarms, food and water reminders | to return on a new phone |
| Level, missions, and daily records (mood, water, food) | missions and monthly recap |
| Chats with the AI | chat history |
| Friends and partner, messages, couple question answers, and your identity key | so friends and messages survive a new phone |

Everything is stored in Google Firebase. Other users cannot open it. **The BOTJAH operator is technically able to open this data**, because the backup is not locked with a password of yours. The operator page only shows the first two rows of the table above, not your chats or messages. Do not write passwords or highly sensitive data in chats.

## What is not saved to your account

Voice messages, recordings from BOTJAH, Wi-Fi passwords, your own AI key, and your backdrop photo. The photo stays on your phone. The app only receives the photo you choose, not your whole gallery, and its location data is removed.

## What passes through other services

- **AI:** text and recordings you send to the AI are processed by Groq (United States) through a relay on Cloudflare. Our relay does not store the content.
- **BOTJAH's voice:** made by the voice engine on your phone. If you choose a speaker that needs internet, the sentences are sent to that engine's provider, usually Google.
- **Messages to friends:** encrypted from your phone to your friend's phone. The relay server (EMQX), Cloudflare, and Firebase Cloud Messaging only carry locked content.
- **Notifications:** when on, your phone gets a notification address from Google. It is shared with your friends so their messages can wake your phone, and it is kept in their data. Turning notifications off withdraws it.
- **Updates:** the app checks GitHub for new versions.

## The web page

Playing with BOTJAH on the web page needs no sign-in. We only count how often the page is opened and the download button is clicked, without recording who.

If you sign up for the device, we store: your WhatsApp number or email, your nickname if given, the price you picked, the look of your BOTJAH, and the time. It is stored at Cloudflare, can only be opened by the operator, and is only used to tell you about the BOTJAH device. Cancel with the button on the same page, in the browser you signed up with, and the data is deleted right away. Cloudflare's recovery copies disappear within 30 days after that.

No ads, no trackers, and we do not sell data.

## Deleting your data

- **Delete account:** Settings > your account > Delete account. Everything in the account is deleted immediately and cannot be restored. Messages that already reached a friend's phone stay with them.
- **Sign out:** only removes data from that phone.

Questions? Write on the [Issues page](https://github.com/rizaaria/BOTJAH/issues). It is public, so do not post personal data there.
