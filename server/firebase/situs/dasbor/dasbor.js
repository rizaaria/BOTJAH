// Dasbor pengelola BOTJAH: hanya membaca koleksi `users`. Yang menentukan siapa boleh melihat adalah firestore.rules, bukan halaman ini.
const $ = (i) => document.getElementById(i), HARI = 864e5, PER_HALAMAN = 100, MAKS = 10000;
const lokal = globalThis.location?.hostname === '127.0.0.1'; // emulator
let proyek = '', orang = [], tampil = PER_HALAMAN, urut = ['aktif', -1];

/** Isi dokumen Firestore menjadi satu baris. Waktu aktif memakai jam server, karena jam HP bisa salah. */
export function baris(d) {
  const f = d.fields ?? {}, s = (k) => f[k]?.stringValue ?? '', n = (k) => Number(f[k]?.integerValue ?? 0), aktif = Date.parse(d.updateTime) || 0;
  return { nama: s('nama'), email: s('email'), versi: s('versi'), level: n('level'), alat: s('alat'), fw: s('fw'), aktif, daftar: Date.parse(d.createTime) || 0, temu: Math.min(n('alat_terakhir'), aktif) };
}

/** "1.10.0" lebih baru dari "1.9.3". */
export function banding(a, b) {
  const x = a.split('.').map(Number), y = b.split('.').map(Number);
  for (let i = 0; i < Math.max(x.length, y.length); i++) if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) - (y[i] || 0);
  return 0;
}

/** Alat dihitung per kode: dua akun bisa memakai alat yang sama. */
export function ringkas(o, kini) {
  const dalam = (h) => (t) => kini - t < h * HARI, alat = new Map();
  for (const u of o) if (u.alat && !(alat.get(u.alat)?.temu > u.temu)) alat.set(u.alat, u);
  const hitung = (l) => [...l.reduce((m, v) => m.set(v, (m.get(v) ?? 0) + 1), new Map())].sort((a, b) => banding(b[0], a[0]));
  const minggu = Array.from({ length: 12 }, (_, i) => {
    const akhir = kini - (11 - i) * 7 * HARI, awal = akhir - 7 * HARI;
    return { awal, akhir, n: o.filter((u) => u.daftar > awal && u.daftar <= akhir).length };
  });
  return {
    semua: o.length, baru: o.filter((u) => dalam(7)(u.daftar)).length, hari: o.filter((u) => dalam(1)(u.aktif)).length, pekan: o.filter((u) => dalam(7)(u.aktif)).length,
    alat: alat.size, alatPekan: [...alat.values()].filter((u) => dalam(7)(u.temu)).length,
    versi: hitung(o.filter((u) => u.versi).map((u) => u.versi)), fw: hitung([...alat.values()].filter((u) => u.fw).map((u) => u.fw)), minggu,
  };
}

const tgl = (t) => (t ? new Date(t).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' }) : '-');
export function lalu(t, kini = Date.now()) {
  if (!t) return '-';
  const m = Math.max(0, Math.floor((kini - t) / 6e4));
  return m < 1 ? 'baru saja' : m < 60 ? `${m} menit lalu` : m < 1440 ? `${Math.floor(m / 60)} jam lalu` : m < 43200 ? `${Math.floor(m / 1440)} hari lalu` : tgl(t);
}

/** Angka dan pembagian peminat dari jawaban GET /minat. */
export function ringkasMinat({ orang, hari }, kini) {
  const sejak = new Date(kini + 252e5 - 6 * HARI).toISOString().slice(0, 10), pekan = Object.entries(hari).filter(([h]) => h >= sejak).map((h) => h[1]);
  const jumlah = (k) => pekan.reduce((a, d) => a + d[k], 0), urutan = ['<150', '150-250', '250-400', '>400', ''];
  const bagi = (f) => [...orang.reduce((m, o) => m.set(f(o), (m.get(f(o)) ?? 0) + 1), new Map())];
  return {
    buka: jumlah('buka'), unduh: jumlah('unduh'), baru: orang.filter((o) => kini - o.t < 7 * HARI).length,
    harga: bagi((o) => o.harga).sort((a, b) => urutan.indexOf(a[0]) - urutan.indexOf(b[0])).map(([h, n]) => [HARGA[h] ?? 'Tidak diisi', n]),
    telinga: bagi((o) => o.gaya.match(/telinga (\S+?)(,|$)/)?.[1] ?? 'lainnya').sort((a, b) => b[1] - a[1]),
  };
}
const HARGA = { '<150': 'Di bawah Rp150 ribu', '150-250': 'Rp150-250 ribu', '250-400': 'Rp250-400 ribu', '>400': 'Di atas Rp400 ribu' };

/** Aman dibuka di Excel: isi yang mirip rumus diberi tanda petik. */
export const csv = (baris) => '\ufeff' + baris.map((b) => b.map((v) => `"${String(v).replace(/^[=+\-@\t]/, "'$&").replaceAll('"', '""')}"`).join(',')).join('\r\n');

// Nama dan email ditulis orang lain: selalu sebagai teks, tidak pernah sebagai HTML.
function el(tag, teks, ...anak) {
  const e = document.createElement(tag);
  if (teks != null) e.textContent = teks;
  e.append(...anak);
  return e;
}

const KOLOM = [['nama', 'Nama'], ['aktif', 'Terakhir aktif'], ['daftar', 'Daftar'], ['versi', 'Aplikasi'], ['level', 'Level'], ['alat', 'Kode alat'], ['fw', 'Firmware'], ['temu', 'Alat tersambung']];

function tabel() {
  const q = $('cari').value.trim().toLowerCase(), p = $('pilih').value, kini = Date.now(), [k, arah] = urut;
  const cocok = { aktif: (u) => kini - u.aktif < 7 * HARI, diam: (u) => kini - u.aktif >= 30 * HARI, alat: (u) => u.alat, tanpa: (u) => !u.alat }[p] ?? (() => true);
  const l = orang.filter((u) => cocok(u) && (!q || `${u.nama}\n${u.email}\n${u.alat}`.toLowerCase().includes(q)));
  l.sort((a, b) => arah * (k === 'versi' || k === 'fw' ? banding(a[k], b[k]) : typeof a[k] === 'number' ? a[k] - b[k] : a[k].localeCompare(b[k], 'id')));
  document.querySelector('#kosong').previousElementSibling.querySelector('thead tr').replaceChildren(...KOLOM.map(([id, n]) => {
    const b = el('button', n + (id === k ? (arah > 0 ? ' ↑' : ' ↓') : '')), th = el('th', null, b);
    b.type = 'button';
    th.ariaSort = id === k ? (arah > 0 ? 'ascending' : 'descending') : 'none';
    b.onclick = () => { urut = [id, id === k ? -arah : id === 'nama' || id === 'alat' ? 1 : -1]; tabel(); document.querySelectorAll('th button')[KOLOM.findIndex((c) => c[0] === id)].focus(); };
    return th;
  }));
  document.querySelector('#kosong').previousElementSibling.querySelector('tbody').replaceChildren(...l.slice(0, tampil).map((u) => el('tr', null,
    el('td', null, el('b', u.nama || '(tanpa nama)'), el('small', u.email)), ...[lalu(u.aktif, kini), tgl(u.daftar), u.versi || '-', u.level || '-', u.alat || '-', u.fw || '-', u.alat ? lalu(u.temu, kini) : '-'].map((v) => el('td', v)))));
  $('jumlah').textContent = l.length === orang.length ? `${l.length} orang` : `${l.length} dari ${orang.length} orang`;
  $('kosong').hidden = l.length > 0;
  $('lagi').hidden = l.length <= tampil;
}

function batang(wadah, data, kosong) {
  const maks = Math.max(...data.map((d) => d[1])), semua = data.reduce((a, d) => a + d[1], 0);
  if (!data.length) return wadah.replaceChildren(el('small', kosong));
  const lain = data.slice(5).reduce((a, d) => a + d[1], 0), b = el('div');
  b.className = 'batang';
  for (const [n, v] of [...data.slice(0, 5), ...(lain ? [['lainnya', lain]] : [])]) {
    const i = el('i');
    i.style.width = `${Math.max(2, (v / Math.max(maks, lain)) * 100)}%`;
    b.append(el('span', n), i, el('small', `${v} (${Math.round((v / semua) * 100)}%)`));
  }
  wadah.replaceChildren(b);
}

function gambar() {
  const r = ringkas(orang, Date.now()), maks = Math.max(1, ...r.minggu.map((m) => m.n));
  const kotak = [['Pengguna', r.semua, `${r.baru} baru minggu ini`], ['Aktif 7 hari', r.pekan, `${r.hari} dalam 24 jam terakhir`], ['Alat terdaftar', r.alat, `${r.alatPekan} tersambung 7 hari terakhir`],
    ['Versi terbaru dipakai', r.versi[0]?.[0] ?? '-', r.versi.length ? `oleh ${r.versi[0][1]} dari ${r.semua} orang` : 'belum ada data']];
  $('angka').replaceChildren(...kotak.map(([n, v, k]) => el('div', null, el('span', n), el('b', v), el('small', k))));
  $('mingguan').replaceChildren(...r.minggu.map((m, i) => {
    const t = el('i'), d = el('div', null, el('em', m.n || ''), t, el('small', i % 2 ? new Date(m.akhir).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }) : ''));
    t.style.height = `${(m.n / maks) * 110}px`;
    d.tabIndex = 0;
    d.ariaLabel = `${tgl(m.awal + HARI)} sampai ${tgl(m.akhir)}: ${m.n} orang`;
    d.onpointerenter = d.onfocus = () => {
      const k = d.getBoundingClientRect(), x = $('tip');
      x.textContent = d.ariaLabel;
      x.hidden = false;
      x.style.left = `${Math.max(8, Math.min(innerWidth - x.offsetWidth - 8, k.left + k.width / 2 - x.offsetWidth / 2))}px`;
      x.style.top = `${k.top - 8}px`;
    };
    d.onpointerleave = d.onblur = () => { $('tip').hidden = true; };
    return d;
  }));
  batang($('versi'), r.versi, 'Belum ada data.');
  batang($('firmware'), r.fw, 'Belum ada alat. Tercatat sejak aplikasi 1.9.3.');
  tabel();
}

const PERANTARA = 'https://botjah-ai.botjah.workers.dev/minat';
let peminat = { orang: [], hari: {} };

async function minat(user, method = 'GET', isi) {
  const r = await fetch(PERANTARA, { method, headers: { Authorization: 'Bearer ' + (await user.getIdToken()), 'Content-Type': 'application/json' }, body: isi && JSON.stringify(isi) });
  if (!r.ok && !(method === 'DELETE' && r.status === 404)) throw new Error(r.status === 404 || r.status === 503 ? 'Perantara di Cloudflare belum diperbarui. Jalankan "npx wrangler deploy" di folder server/ai.' : `Perantara menjawab ${r.status}.`);
  return r.json();
}

async function muatMinat(user) {
  try {
    peminat = await minat(user);
    if (firebase.auth().currentUser === user) gambarMinat(user);
  } catch (e) {
    $('isiminat').hidden = $('csv').hidden = true;
    $('kabarminat').textContent = e instanceof TypeError ? 'Data peminat tidak bisa dibuka. Periksa internet, atau perbarui perantara di Cloudflare.' : e.message;
  }
}

function gambarMinat(user) {
  const r = ringkasMinat(peminat, Date.now()), l = [...peminat.orang].sort((a, b) => b.t - a.t);
  $('kabarminat').textContent = `${l.length} orang mendaftar, ${r.baru} minggu ini. Dalam 7 hari: halaman dibuka ${r.buka} kali, tombol unduh diklik ${r.unduh} kali.`;
  $('isiminat').hidden = $('csv').hidden = !l.length;
  batang($('hargaminat'), r.harga, '');
  batang($('telingaminat'), r.telinga, '');
  document.querySelector('#isiminat tbody').replaceChildren(...l.map((o) => {
    const b = el('button', 'Hapus');
    b.type = 'button';
    b.className = 'tipis';
    b.onclick = async () => {
      if (!confirm(`Hapus ${o.kontak} dari daftar peminat?`)) return;
      b.disabled = true;
      try {
        await minat(user, 'DELETE', { id: o.id });
        peminat.orang = peminat.orang.filter((x) => x.id !== o.id);
        gambarMinat(user);
      } catch (e) {
        b.disabled = false;
        $('kabarminat').textContent = 'Belum terhapus. ' + e.message;
      }
    };
    return el('tr', null, el('td', null, el('b', o.kontak), el('small', o.nama)), el('td', tgl(o.t)), el('td', HARGA[o.harga] ?? '-'), el('td', o.gaya || '-'), el('td', null, b));
  }));
}

function unduhCsv() {
  const a = el('a');
  a.href = URL.createObjectURL(new Blob([csv([['Kontak', 'Nama', 'Mendaftar', 'Harga', 'Pilihan'], ...peminat.orang.map((o) => [o.kontak, o.nama, new Date(o.t).toISOString().slice(0, 10), HARGA[o.harga] ?? '', o.gaya])])], { type: 'text/csv' }));
  a.download = 'peminat-botjah.csv';
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

class Ditolak extends Error {}

async function ambil(user) {
  const akar = `${lokal ? 'http://127.0.0.1:8087' : 'https://firestore.googleapis.com'}/v1/projects/${proyek}/databases/(default)/documents/users`, hasil = [];
  let hal = '';
  do {
    const r = await fetch(`${akar}?pageSize=300${hal && '&pageToken=' + encodeURIComponent(hal)}`, { headers: { Authorization: 'Bearer ' + (await user.getIdToken()) } });
    if (r.status === 403) throw new Ditolak();
    if (!r.ok) throw new Error(r.status === 429 ? 'Jatah baca gratis hari ini habis. Coba lagi besok.' : `Firestore menjawab ${r.status}.`);
    const j = await r.json();
    hasil.push(...(j.documents ?? []).map(baris));
    hal = j.nextPageToken ?? '';
  } while (hal && hasil.length < MAKS);
  return hasil;
}

function pintu(kabar, { masuk = false, lain = false, uid = '' } = {}) {
  $('isi').hidden = true;
  $('pintu').hidden = false;
  $('kabar').textContent = kabar;
  $('masuk').hidden = !masuk;
  $('lain').hidden = !lain;
  $('uid').hidden = !uid;
  $('uid').firstElementChild.textContent = uid;
}

async function muat(user) {
  $('segar').disabled = true;
  try {
    orang = await ambil(user);
    if (firebase.auth().currentUser !== user) return;
    $('pintu').hidden = true;
    $('isi').hidden = false;
    $('galat').hidden = true;
    $('waktu').textContent = `${user.email} · dimuat ${new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' })}${orang.length >= MAKS ? ` · hanya ${MAKS} pengguna pertama` : ''}`;
    gambar();
    muatMinat(user);
  } catch (e) {
    if (e instanceof Ditolak) {
      orang = [];
      pintu('Akun ini belum terdaftar sebagai pengelola. Kalau ini akunmu, buat dokumen dengan UID di bawah di koleksi "admin" lewat Firebase Console, lalu muat ulang halaman.', { lain: true, uid: user.uid });
    } else {
      const k = e instanceof TypeError ? 'Tidak bisa terhubung. Periksa internet, lalu muat ulang.' : e.message;
      if ($('isi').hidden) pintu(k, { lain: true });
      $('galat').textContent = k;
      $('galat').hidden = false;
    }
  } finally {
    $('segar').disabled = false;
  }
}

async function mulai() {
  if (location.hostname.endsWith('.web.app')) return location.replace(location.href.replace('.web.app', '.firebaseapp.com')); // login Google butuh alamat ini
  const c = await fetch('/__/firebase/init.json').then((r) => r.json());
  if (!c.apiKey) return pintu('Aplikasi web belum didaftarkan di Firebase. Lihat server/firebase/README.md.');
  proyek = c.projectId;
  firebase.initializeApp(c);
  const a = firebase.auth();
  if (lokal) a.useEmulator('http://127.0.0.1:9099', { disableWarnings: true });
  await a.setPersistence(firebase.auth.Auth.Persistence.SESSION); // keluar sendiri saat tab ditutup
  a.onAuthStateChanged((u) => (u ? muat(u) : ((orang = []), (peminat = { orang: [], hari: {} }), document.querySelector('#isiminat tbody').replaceChildren(), ($('isiminat').hidden = true), pintu('Khusus pengelola.', { masuk: true }))));
  const login = async () => {
    const g = new firebase.auth.GoogleAuthProvider();
    g.setCustomParameters({ prompt: 'select_account' });
    try {
      await a.signInWithPopup(g);
    } catch (e) {
      if (['auth/popup-closed-by-user', 'auth/cancelled-popup-request'].includes(e.code)) return;
      $('kabar').textContent = e.code === 'auth/popup-blocked' ? 'Browser memblokir jendela login. Izinkan pop-up untuk halaman ini, lalu coba lagi.' : `Login gagal (${e.code ?? e.message}).`;
    }
  };
  $('masuk').onclick = login;
  $('lain').onclick = async () => { await a.signOut(); await login(); };
  $('keluar').onclick = () => a.signOut();
  $('segar').onclick = () => a.currentUser && muat(a.currentUser);
  $('salin').onclick = async () => { await navigator.clipboard.writeText($('uid').firstElementChild.textContent); $('salin').textContent = 'Tersalin'; };
  const ulang = () => { tampil = PER_HALAMAN; tabel(); };
  $('csv').onclick = unduhCsv;
  $('cari').oninput = ulang;
  $('pilih').onchange = ulang;
  $('lagi').onclick = () => { tampil += PER_HALAMAN; tabel(); };
}

if (typeof document !== 'undefined') mulai().catch(() => pintu('Halaman belum bisa dimuat. Periksa internet, lalu muat ulang.'));
