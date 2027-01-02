import { Botjah3D } from '/botjah3d.js';
const SERVER = 'https://botjah-ai.botjah.workers.dev', $ = (i) => document.getElementById(i), diam = matchMedia('(prefers-reduced-motion: reduce)');
const simpan = { ambil(k) { try { return localStorage.getItem(k); } catch { return null; } }, isi(k, v) { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch { /* mode privat */ } } };
const kirim = (path, method, isi) => fetch(SERVER + path, { method, headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(isi), keepalive: true });

// ── Wajah ──
const layar = document.createElement('canvas'), K = 2;
layar.width = layar.height = 256 * K;
const g = layar.getContext('2d'), gambar = {};
for (const [n, f] of Object.entries({ senang: '02_senang', girang: '03_girang', pusing: '07_pusing', tidur: '10_tidur', sayang: '11_sayang', kedip: '15_kedip', lapar: '18_lapar', minum: '19_minum' })) {
  const i = (gambar[n] = new Image());
  i.src = `/aset/${f}.svg`;
}
const P = { hidung: new Path2D('M111 134Q120 129 129 134Q130 140 120 146Q110 140 111 134Z'), mulut: new Path2D('M90 149Q96 164 105 160Q118 156 120 147Q122 156 135 160Q144 164 150 149') };
let kunciMuka = '';
/** true bila gambarnya berubah. Santai digambar sendiri supaya bisa berkedip dan melirik. */
function wajah(mood, buka, lx, ly) {
  const k = mood === 'santai' ? `${buka.toFixed(1)},${lx.toFixed(0)},${ly.toFixed(0)}` : mood + !!gambar[mood].complete;
  if (k === kunciMuka) return false;
  kunciMuka = k;
  g.setTransform(1, 0, 0, 1, 0, 0);
  g.fillStyle = '#000';
  g.fillRect(0, 0, layar.width, layar.height);
  g.scale(layar.width / 240, layar.width / 240);
  if (mood !== 'santai') {
    if (gambar[mood].complete && gambar[mood].naturalWidth) g.drawImage(gambar[mood], 0, 0, 240, 240);
    return true;
  }
  g.translate(0, 7);
  g.lineCap = g.lineJoin = 'round';
  const oval = (x, y, a, b, w) => { g.beginPath(); g.ellipse(x, y, a, b, 0, 0, 7); g.fillStyle = w; g.fill(); };
  g.strokeStyle = '#fff';
  g.lineWidth = 2.6;
  for (const s of [-1, 1]) for (const [y0, y1, a, b] of [[148, 142, 72, 101], [158, 159, 73, 102], [168, 176, 70, 95]]) { g.beginPath(); g.moveTo(120 + s * a, y0); g.lineTo(120 + s * b, y1); g.stroke(); }
  for (const x of [70, 170]) {
    g.save();
    g.translate(0, 102);
    g.scale(1, Math.max(0.06, buka));
    g.translate(0, -102);
    g.save();
    g.beginPath();
    g.ellipse(x, 102, 33, 35, 0, 0, 7);
    g.clip();
    oval(x, 102, 33, 35, '#ffdd1c');
    oval(x + lx, 102 + ly, 27, 30, '#4a4a50');
    oval(x + lx, 103 + ly, 23, 26.5, '#060608');
    oval(x + lx - 8, 91 + ly, 8.5, 9.5, '#fff');
    oval(x + lx + 9, 113 + ly, 4, 4.4, '#fff');
    g.restore();
    g.beginPath();
    g.ellipse(x, 102, 33, 35, 0, 0, 7);
    g.lineWidth = 3.5;
    g.stroke();
    g.restore();
  }
  g.globalAlpha = 0.75;
  oval(58, 148, 14, 7.5, '#ff8fb0');
  oval(182, 148, 14, 7.5, '#ff8fb0');
  g.globalAlpha = 1;
  g.fillStyle = '#ff4f7b';
  g.fill(P.hidung);
  g.lineWidth = 4;
  g.stroke(P.mulut);
  return true;
}

// ── Gerak dan reaksi ──
const kanvas = $('botjah');
let b3, jalan = false, terakhir = 0, mood = 'santai', sampai = 0, diamSejak = performance.now(), lompat = 0, laju = 0, geser = null, goyang = 0, lirik = [0, 0], mata = [0, 0];
const ucapan = {
  elus: ['Hehe, geli!', 'Lagi, lagi!', 'Aku sayang kamu', 'Purr purr purr'], telinga: ['Aw, telingaku!', 'Itu telinga, bukan tombol', 'Hihi'], makan: ['Nyam nyam, enak!', 'Ikannya buat aku semua?'],
  minum: ['Segarnya! Kamu sudah minum?', 'Glek glek glek'], goyang: ['Aduh, pusing...', 'Dunia berputar!'], bangun: ['Hoaam, aku ketiduran'], dandan: ['Cocok nggak?', 'Aku suka ini!', 'Cakep, kan?'],
};
const acak = (l) => l[Math.floor(Math.random() * l.length)];
function bilang(t) { $('ucap').textContent = t; }
function jadi(m, ms) { mood = m; sampai = performance.now() + ms; bangunkan(); }

function hati(n = 1) {
  if (diam.matches) return;
  const k = kanvas.getBoundingClientRect();
  for (let i = 0; i < n; i++) {
    const h = document.createElement('i');
    h.className = 'hati';
    h.style.left = `${k.left + k.width / 2 + (Math.random() - 0.5) * 160}px`;
    h.style.top = `${k.top + k.height * (0.15 + Math.random() * 0.25)}px`;
    h.style.animationDelay = `${i * 90}ms`;
    document.body.append(h);
    setTimeout(() => h.remove(), 1400 + i * 90);
  }
}

let suara;
/** Nada pendek saat disentuh. Dibuat setelah ada sentuhan, sesuai aturan browser. */
function bunyi(nada) {
  try {
    suara ??= new (window.AudioContext || window.webkitAudioContext)();
    nada.forEach(([dari, ke, kapan], i) => {
      const t = suara.currentTime + kapan, o = suara.createOscillator(), v = suara.createGain();
      o.type = 'sine';
      o.frequency.setValueAtTime(dari, t);
      o.frequency.exponentialRampToValueAtTime(ke, t + 0.12);
      v.gain.setValueAtTime(0.0001, t);
      v.gain.exponentialRampToValueAtTime(0.06, t + 0.02);
      v.gain.exponentialRampToValueAtTime(0.0001, t + 0.16);
      o.connect(v).connect(suara.destination);
      o.start(t);
      o.stop(t + 0.18);
    });
  } catch { /* tanpa suara */ }
}

const aksi = {
  elus() { jadi(acak(['sayang', 'senang', 'girang']), 2200); lompat = 1; hati(4); bunyi([[520, 780, 0], [660, 980, 0.13]]); },
  telinga() { jadi('kedip', 1600); lompat = 0.5; bunyi([[900, 1300, 0]]); },
  makan() { jadi('girang', 2400); lompat = 1; bunyi([[420, 380, 0], [420, 380, 0.18], [420, 380, 0.36]]); },
  minum() { jadi('minum', 2600); bunyi([[300, 420, 0], [320, 450, 0.2], [340, 480, 0.4]]); },
  goyang() { jadi('pusing', 2800); laju = diam.matches ? 0 : 11; bunyi([[900, 300, 0]]); },
};
function lakukan(a) {
  const tidur = mood === 'tidur';
  diamSejak = performance.now();
  aksi[a]();
  bilang(acak(ucapan[tidur ? 'bangun' : a]));
}

function bangunkan() {
  if (jalan || !b3 || !terlihat || document.hidden) return;
  jalan = true;
  terakhir = performance.now();
  requestAnimationFrame(bingkai);
}
let terlihat = true;
function bingkai(t) {
  if (!terlihat || document.hidden) { jalan = false; return; }
  requestAnimationFrame(bingkai);
  const dt = Math.min(0.05, (t - terakhir) / 1000);
  if (dt < 0.015) return;
  terakhir = t;
  if (t > sampai && mood !== 'santai' && mood !== 'tidur') { mood = 'santai'; diamSejak = t; }
  if (mood === 'santai' && t - diamSejak > 25000) { mood = 'tidur'; bilang('Zzz... ketuk untuk membangunkan'); }
  if (!geser) {
    b3.yaw += laju * dt;
    laju *= Math.exp(-2.6 * dt);
    if (Math.abs(laju) < 0.6) {
      const depan = Math.round(b3.yaw / (2 * Math.PI)) * 2 * Math.PI;
      if (t - diamSejak > 2500 || mood !== 'santai') b3.yaw += (depan - b3.yaw) * (1 - Math.exp(-2.5 * dt));
      b3.pitch += (0.1 - b3.pitch) * (1 - Math.exp(-2.5 * dt));
    }
  }
  lompat = Math.max(0, lompat - dt * 2.2);
  b3.lentur = diam.matches ? 1 : 1 + Math.sin(lompat * Math.PI * 3) * 0.07 * lompat + Math.sin(t / 900) * 0.006;
  for (const i of [0, 1]) mata[i] += (lirik[i] - mata[i]) * (1 - Math.exp(-9 * dt));
  const d = (t / 1000) % 4, buka = diam.matches ? 1 : Math.min(1, Math.abs(d - 3.5) / 0.1);
  b3.gambar(wajah(mood, buka, mata[0], mata[1]));
}

kanvas.onpointerdown = (e) => { geser = { x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY, t: performance.now(), arah: 0 }; laju = goyang = 0; kanvas.setPointerCapture(e.pointerId); };
kanvas.onpointermove = (e) => {
  if (!geser) return;
  const dx = e.clientX - geser.x, kini = performance.now();
  b3.yaw += dx * 0.011;
  if (e.pointerType === 'mouse') b3.pitch = Math.max(-0.25, Math.min(0.9, b3.pitch + (e.clientY - geser.y) * 0.006));
  if (Math.abs(dx) > 5 && Math.sign(dx) !== geser.arah) { geser.arah = Math.sign(dx); goyang++; }
  laju = (dx * 0.011) / Math.max(0.008, (kini - geser.t) / 1000) * 0.6;
  Object.assign(geser, { x: e.clientX, y: e.clientY, t: kini });
  diamSejak = kini;
  if (goyang > 6) { goyang = 0; lakukan('goyang'); }
};
kanvas.onpointerup = (e) => {
  const a = geser;
  geser = null;
  laju = Math.max(-9, Math.min(9, laju));
  if (!a || Math.hypot(e.clientX - a.x0, e.clientY - a.y0) > 8) return;
  laju = 0;
  const k = kanvas.getBoundingClientRect(), x = e.clientX - k.left, y = e.clientY - k.top, dekat = Math.min(k.width, k.height) * 0.13;
  lakukan([-1, 1].some((s) => { const [ex, ey] = b3.telinga(s); return Math.hypot(ex - x, ey - y) < dekat; }) ? 'telinga' : 'elus');
};
kanvas.onpointercancel = () => { geser = null; };
addEventListener('pointermove', (e) => {
  const k = kanvas.getBoundingClientRect();
  lirik = [Math.max(-6, Math.min(6, (e.clientX - k.left - k.width / 2) / 60)), Math.max(-5, Math.min(5, (e.clientY - k.top - k.height / 2) / 70))];
}, { passive: true });
document.querySelectorAll('[data-aksi]').forEach((t) => (t.onclick = () => lakukan(t.dataset.aksi)));

// ── Dandanan ──
const PILIH = {
  warna: ['Warna badan', { krem: 'Krem', oren: 'Oren', abu: 'Abu', hitam: 'Hitam', putih: 'Putih' }],
  telinga: ['Telinga', { klasik: 'Kucing', mungil: 'Mungil', lancip: 'Lancip', beruang: 'Beruang', kelinci: 'Kelinci' }],
  ekor: ['Ekor', { kucing: 'Kucing', beruang: 'Beruang', kelinci: 'Kelinci', '': 'Tanpa ekor' }],
  aksesori: ['Aksesori', { pita: 'Pita', bunga: 'Bunga', topi: 'Topi pesta', mahkota: 'Mahkota', rok: 'Rok' }],
};
const gaya = { warna: 'krem', telinga: 'klasik', ekor: 'kucing', kepala: 'pita', baju: '' };
try { const l = JSON.parse(simpan.ambil('gaya') ?? '{}'); for (const k of Object.keys(gaya)) if (Object.hasOwn({ ...PILIH.aksesori[1], ...PILIH[k]?.[1], '': 1 }, l[k])) gaya[k] = l[k]; } catch { /* simpanan rusak */ }
const sebut = () => [`warna ${gaya.warna}`, `telinga ${PILIH.telinga[1][gaya.telinga].toLowerCase()}`, gaya.baju ? 'rok' : gaya.ekor ? `ekor ${gaya.ekor}` : 'tanpa ekor', PILIH.aksesori[1][gaya.kepala]?.toLowerCase()].filter(Boolean).join(', ');
const dipilih = (jenis, n) => (jenis !== 'aksesori' ? gaya[jenis] === n && !(jenis === 'ekor' && gaya.baju) : n === 'rok' ? gaya.baju === n : gaya.kepala === n);
function segar() {
  document.querySelectorAll('#pilihan button').forEach((t) => (t.ariaPressed = dipilih(t.dataset.jenis, t.dataset.n)));
  $('pilihanku').textContent = `BOTJAH pilihanmu: ${sebut()}.`;
}
for (const [jenis, [judul, isi]] of Object.entries(PILIH)) {
  const f = document.createElement('fieldset'), l = document.createElement('legend'), d = document.createElement('div');
  l.textContent = judul;
  d.className = 'deret';
  for (const [n, t] of Object.entries(isi)) {
    const b = document.createElement('button');
    b.type = 'button';
    Object.assign(b.dataset, { jenis, n });
    if (jenis === 'warna' || jenis === 'aksesori') { const i = document.createElement('i'); i.className = 'i-' + n; b.append(i); }
    b.append(t);
    b.onclick = async () => {
      if (jenis === 'aksesori') { const k = n === 'rok' ? 'baju' : 'kepala'; gaya[k] = gaya[k] === n ? '' : n; } else gaya[jenis] = n;
      if (jenis === 'ekor') gaya.baju = ''; // rok memakai lubang ekor
      segar();
      simpan.isi('gaya', JSON.stringify(gaya));
      try { await b3?.pakai(gaya); } catch { return bilang('Bentuknya gagal dimuat. Periksa internetmu, lalu coba lagi.'); }
      jadi('senang', 1600);
      lompat = 0.6;
      bilang(acak(ucapan.dandan));
    };
    d.append(b);
  }
  f.append(l, d);
  $('pilihan').append(f);
}
segar();

// ── Peminat ──
const pesan = { 400: 'Nomor atau emailnya belum benar. Contoh: 0812 3456 7890 atau nama@email.com.', 429: 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.' };
function terdaftar(d) {
  $('formulir').hidden = !!d;
  $('beres').hidden = !d;
  $('kontakku').textContent = d?.kontak ?? '';
}
let daftar = null;
try { daftar = JSON.parse(simpan.ambil('minat')); } catch { /* simpanan rusak */ }
terdaftar(daftar);
function salah(t) {
  $('salah').textContent = t;
  $('salah').hidden = !t;
  $('kontak').ariaInvalid = t ? 'true' : 'false';
  if (t) $('kontak').focus();
}
$('kontak').oninput = () => salah('');
$('formulir').onsubmit = async (e) => {
  e.preventDefault();
  const f = new FormData(e.target), t = e.submitter ?? e.target.querySelector('[type=submit]');
  if (!f.get('kontak').trim()) return salah('Isi dulu nomor WhatsApp atau emailmu.');
  t.disabled = true;
  try {
    const r = await kirim('/minat', 'POST', { kontak: f.get('kontak'), nama: f.get('nama'), harga: f.get('harga') ?? '', gaya: sebut() });
    if (!r.ok) return salah(pesan[r.status] ?? 'Pendaftaran sedang tidak bisa diproses. Coba lagi nanti.');
    daftar = await r.json();
    simpan.isi('minat', JSON.stringify(daftar));
    e.target.reset();
    $('kabarbatal').textContent = '';
    terdaftar(daftar);
    $('beres').focus();
  } catch {
    salah('Tidak bisa terhubung. Periksa internetmu, lalu coba lagi.');
  } finally {
    t.disabled = false;
  }
};
$('batal').onclick = async () => {
  $('batal').disabled = true;
  try {
    const r = await kirim('/minat', 'DELETE', daftar);
    if (!r.ok && r.status !== 404) throw new Error();
    if (r.status === 404) return void ($('kabarbatal').textContent = 'Data ini didaftarkan dari browser lain atau sudah dihapus. Batalkan dari browser yang dipakai mendaftar.');
    simpan.isi('minat', null);
    terdaftar((daftar = null));
    salah('');
  } catch {
    $('kabarbatal').textContent = 'Belum berhasil dibatalkan. Periksa internetmu, lalu coba lagi.';
  } finally {
    $('batal').disabled = false;
  }
};

// ── Hitungan tanpa identitas ──
const hitung = (apa) => kirim('/lihat', 'POST', { apa }).catch(() => {});
$('apk').addEventListener('click', () => hitung('unduh'));
try { if (!sessionStorage.getItem('buka')) { sessionStorage.setItem('buka', '1'); hitung('buka'); } } catch { hitung('buka'); }

// ── Mulai ──
function tanpa3D() {
  b3 = null;
  terlihat = false;
  kanvas.hidden = true;
  $('diam').hidden = false;
  $('aksi').hidden = true;
  bilang('Versi 3D tidak bisa dibuka di browser ini');
}
try {
  b3 = new Botjah3D(kanvas, layar);
  wajah('santai', 1, 0, 0);
  kanvas.addEventListener('webglcontextlost', tanpa3D, { once: true });
  // Kanvasnya satu: ikut pindah ke bagian dandanan saat bagian itu yang terlihat
  const tampak = new Map();
  const pengamat = new IntersectionObserver((l) => {
    for (const x of l) tampak.set(x.target, x.isIntersecting ? x.intersectionRatio : 0);
    const [r, c] = [tampak.get($('rumah')) ?? 0, tampak.get($('cermin')) ?? 0], tujuan = c > r ? $('cermin') : r ? $('rumah') : null;
    if (tujuan && kanvas.parentElement !== tujuan && !geser) tujuan.append(kanvas);
    terlihat = !!b3 && !!tujuan;
    bangunkan();
  }, { threshold: [0, 0.2, 0.4, 0.6, 0.8, 1] });
  pengamat.observe($('rumah'));
  pengamat.observe($('cermin'));
  document.addEventListener('visibilitychange', bangunkan);
  await b3.pakai(gaya);
  bangunkan();
} catch (e) {
  console.error(e);
  tanpa3D();
}
