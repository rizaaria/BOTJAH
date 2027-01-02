# Perantara AI BOTJAH

Supaya pengguna bisa langsung mengobrol tanpa membuat kunci sendiri. Kunci Groq disimpan di Cloudflare, bukan di aplikasi: isi APK bisa dibongkar siapa pun.

## Memasang (sekali saja, gratis)

Butuh akun [Cloudflare](https://dash.cloudflare.com/sign-up) dan Node.js.

```
cd server/ai
npx wrangler login
npx wrangler deploy
npx wrangler secret put GROQ_KEY
```

1. `deploy` menampilkan alamat seperti `https://botjah-ai.NAMA.workers.dev`.
2. `secret put` meminta kunci. Tempel di sana saja, jangan di berkas mana pun.
3. Buka alamatnya di browser. Harus tampil `{"botjah":"ai","siap":true}`.
4. Isi alamat itu di `"ai"` pada `pembaruan/katalog.json`, lalu push. Aplikasi 1.5.0 ke atas memakainya sendiri paling lambat 12 jam, atau langsung lewat Pengaturan > Cek pembaruan. Mengosongkannya mematikan AI bersama.

## Batas

| | |
|---|---|
| Per alamat internet | 8 per menit, 40 per hari |
| Semua pengguna | 400 per hari di sini, tapi jatah Groq biasanya habis lebih dulu |

Jatah Groq berlaku untuk satu akun, bukan per pengguna. Angka akunmu ada di console.groq.com, Settings > Limits. Bila model 120B habis, yang dipakai 20B. Pengguna satu Wi-Fi atau satu operator bisa berbagi alamat internet yang sama.

Isi chat tidak disimpan atau dicatat. Yang dihitung hanya sidik alamat internet, dihapus saat hari berganti. Model, panjang jawaban, dan aturan BOTJAH ditentukan di sini, jadi alamat ini tidak bisa dipakai sebagai AI serbaguna.

Alamat `/minat` dan `/lihat` melayani halaman web: pendaftaran peminat alat (4 per menit dan 10 per hari tiap alamat internet) dan hitungan pengunjung tanpa identitas. Penjelasannya di [`server/firebase`](../firebase).

Tes: `node uji.mjs` (tanpa internet dan tanpa kunci).
