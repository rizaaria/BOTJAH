// Menyalin bentuk 3D, wajah, font, dan logo dari sumbernya ke situs/aset. Jalan otomatis sebelum `firebase deploy`.
import { cpSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const sini = fileURLToPath(new URL('.', import.meta.url)), akar = sini + '../../', ke = sini + 'situs/aset/';
rmSync(ke, { recursive: true, force: true });
mkdirSync(ke, { recursive: true });
const salin = (dari, n = dari.split('/').at(-1)) => cpSync(akar + dari, ke + n);
for (const f of readdirSync(akar + 'app/assets/mesh')) salin('app/assets/mesh/' + f);
for (const n of ['02_senang', '03_girang', '07_pusing', '10_tidur', '11_sayang', '15_kedip', '18_lapar', '19_minum']) salin(`Ekspresi/lcd_kucing/svg/${n}.svg`);
for (const w of [500, 700, 900]) salin(`app/assets/fonts/Nunito-${w}.ttf`);
salin('doc/logo/logo.svg');
console.log('situs/aset siap:', readdirSync(ke).length, 'berkas');
