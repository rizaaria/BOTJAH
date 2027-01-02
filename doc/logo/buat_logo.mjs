// Logo BOTJAH: semua ukuran ikon dibuat dari gambar ini.
//   node buat_logo.mjs <folder puppeteer-core> [folder uji]     dengan [folder uji] hanya membuat perbandingan
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { dirname, join } from 'path'; import { fileURLToPath } from 'url';
const P = createRequire(join(process.argv[2], 'x.js'))('puppeteer-core'), D = dirname(fileURLToPath(import.meta.url)), A = join(D, '../../app');

const mata = (x, k) => `<g transform="translate(${x} 230) scale(1.1)"><ellipse rx="33" ry="37" fill="${k.mata}"/><ellipse rx="25" ry="31" fill="#120D26"/><ellipse cx="-8" cy="-12" rx="10" ry="11" fill="#fff"/><circle cx="9" cy="13" r="5" fill="#fff"/></g>`;
const telinga = (k) => `<path d="M108 218 L121 112 Q124 92 141 103 L214 148 Z" fill="${k.badan}" stroke="${k.badan}" stroke-width="14" stroke-linejoin="round"/><path d="M128 170 L137 131 Q139 121 147 126 L180 147 Z" fill="${k.dalam}" stroke="${k.dalam}" stroke-width="8" stroke-linejoin="round"/>`;
// Kanvas 432 = 108dp. Yang pasti terlihat: lingkaran berjari 132 di tengah.
export const kucing = (k) => `<g transform="translate(216 216) scale(${k.skala ?? .84}) translate(-216 -222)">
  ${telinga(k)}<g transform="translate(432 0) scale(-1 1)">${telinga(k)}</g>
  <ellipse cx="216" cy="242" rx="124" ry="112" fill="${k.badan}"/>
  ${k.layar ? `<ellipse cx="216" cy="242" rx="102" ry="92" fill="${k.layar}"/>` : ''}
  ${mata(168, k)}${mata(264, k)}
  <ellipse cx="139" cy="279" rx="14" ry="8" fill="${k.pipi}"/><ellipse cx="293" cy="279" rx="14" ry="8" fill="${k.pipi}"/>
  <path d="M205 272 Q216 266 227 272 Q228 280 216 287 Q204 280 205 272Z" fill="#FF6E9C"/>
  <path d="M190 290 Q192 306 204 304 Q215 302 216 290 Q217 302 228 304 Q240 306 242 290" fill="none" stroke="${k.garis}" stroke-width="6" stroke-linecap="round"/></g>`;
const svg = (isi, latar = '', n = 432, v = '0 0 432 432') => `<svg xmlns="http://www.w3.org/2000/svg" width="${n}" height="${n}" viewBox="${v}">${latar}${isi}</svg>`;
const V = {
  kuning: { bg: ['#FFE066', '#FFC928'], badan: '#2A2150', dalam: '#FF8FB4', layar: '#0D0919', mata: '#FFD829', pipi: '#FF8FB4', garis: '#fff' },
  ungu: { bg: ['#6C5CE0', '#4636B4'], badan: '#FFF6E6', dalam: '#FF9DBD', layar: '#1A1236', mata: '#FFD829', pipi: '#FF8FB4', garis: '#fff' },
  merah_muda: { bg: ['#FFC4DA', '#FF94B8'], badan: '#2A2150', dalam: '#FF8FB4', layar: '#0D0919', mata: '#FFD829', pipi: '#FF8FB4', garis: '#fff' },
};
const latar = (k) => `<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop stop-color="${k.bg[0]}"/><stop offset="1" stop-color="${k.bg[1]}"/></linearGradient></defs><rect width="432" height="432" fill="url(#g)"/>`;

const b = await P.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true }), p = await b.newPage();
async function foto(html, w, h, f) { await p.setViewport({ width: w, height: h }); await p.setContent(`<style>body{margin:0;background:transparent}svg{display:block}</style>${html}`); 
  // Digambar 8x lalu dikecilkan, supaya tepinya halus
  await p.setViewport({ width: w, height: h, deviceScaleFactor: 8 });
  const besar = await p.screenshot({ omitBackground: true, encoding: 'base64' });
  const kecil = await p.evaluate(async (d, w, h) => {
    let s = new Image(); s.src = 'data:image/png;base64,' + d; await s.decode();
    for (let k = 4; k >= 1; k /= 2) { const c = document.createElement('canvas'); c.width = w * k; c.height = h * k; const x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(s, 0, 0, c.width, c.height); s = c; }
    return s.toDataURL('image/png').split(',')[1];
  }, besar, w, h);
  writeFileSync(f, Buffer.from(kecil, 'base64'));
}

if (process.argv[3]) {
  const tampak = (k, n, r) => `<div style="width:${n}px;height:${n}px;border-radius:${r};overflow:hidden">${svg(kucing(k), latar(k), n, '72 72 288 288').replaceAll('"g"', `"g${n}${k.badan.slice(1)}${k.bg[0].slice(1)}"`).replaceAll('#g)', `#g${n}${k.badan.slice(1)}${k.bg[0].slice(1)})`)}</div>`;
  const baris = (bg) => Object.values(V).map((k) => `<div style="display:flex;gap:22px;align-items:center;padding:14px 20px;background:${bg}">${tampak(k, 190, '50%')}${tampak(k, 190, '26%')}${tampak(k, 72, '50%')}${tampak(k, 48, '26%')}${tampak(k, 32, '50%')}</div>`).join('');
  mkdirSync(process.argv[3], { recursive: true });
  await foto(`<div style="display:flex">${['#EEF0F6', '#14161C'].map((c) => `<div>${baris(c)}</div>`).join('')}</div>`, 1320, 660, join(process.argv[3], 'banding.png'));
} else {
  const k = V.kuning, R = join(A, 'android/app/src/main/res');
  for (const [n, x] of [['mdpi', 1], ['hdpi', 1.5], ['xhdpi', 2], ['xxhdpi', 3], ['xxxhdpi', 4]]) {
    await foto(svg(kucing(k), '', 108 * x), 108 * x, 108 * x, join(R, `mipmap-${n}/ic_launcher_depan.png`));
    await foto(`<div style="width:${48 * x}px;height:${48 * x}px;border-radius:50%;overflow:hidden">${svg(kucing(k), latar(k), 48 * x, '72 72 288 288')}</div>`, 48 * x, 48 * x, join(R, `mipmap-${n}/ic_launcher.png`)); // Android 7
  }
  const penuh = svg(kucing(k), latar(k), 512, '72 72 288 288'), bulat = (n) => `<div style="width:${n}px;height:${n}px;border-radius:50%;overflow:hidden">${svg(kucing(k), latar(k), n, '72 72 288 288')}</div>`;
  writeFileSync(join(D, 'logo.svg'), svg(kucing(k), latar(k), 512, '72 72 288 288') + '\n');
  await foto(penuh, 512, 512, join(D, 'logo-512.png')); // Play Store
  for (const n of [192, 512]) { await foto(bulat(n), n, n, join(A, `web/icons/Icon-${n}.png`)); await foto(svg(kucing(k), latar(k), n), n, n, join(A, `web/icons/Icon-maskable-${n}.png`)); }
  await foto(bulat(32), 32, 32, join(A, 'web/favicon.png'));
}
await b.close();
