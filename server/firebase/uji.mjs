// Hitungan dasbor: node uji.mjs
import assert from 'node:assert/strict';
import { baris, banding, ringkas, lalu, ringkasMinat, csv } from './situs/dasbor/dasbor.js';
const H = 864e5, kini = Date.parse('2027-01-20T10:00:00Z'), iso = (h) => new Date(kini - h * H).toISOString();
const d = (h, aktif, f = {}) => baris({ createTime: iso(h), updateTime: iso(aktif), fields: Object.fromEntries(Object.entries(f).map(([k, v]) => [k, typeof v === 'number' ? { integerValue: String(v) } : { stringValue: v }])) });
const o = [
  d(1, 0.1, { nama: 'A', versi: '1.9.3', alat: 'AAAA-BBBB-CCCC', fw: '4.9', alat_terakhir: kini - 0.1 * H }),
  d(10, 3, { nama: 'B', versi: '1.10.0', alat: 'AAAA-BBBB-CCCC', fw: '4.8', alat_terakhir: kini - 9 * H }), // alat yang sama, catatan lebih lama
  d(200, 40, { nama: 'C', versi: '1.9.3', alat: 'DDDD-EEEE-FFFF', fw: '4.9', alat_terakhir: kini + 99 * H }), // jam HP ngawur
  d(6, 6), // versi lama tanpa isian baru
];
assert.equal(o[2].temu, o[2].aktif);
const r = ringkas(o, kini);
assert.deepEqual([r.semua, r.baru, r.hari, r.pekan, r.alat, r.alatPekan], [4, 2, 1, 3, 2, 1]);
assert.deepEqual(r.versi, [['1.10.0', 1], ['1.9.3', 2]]);
assert.deepEqual(r.fw, [['4.9', 2]]);
assert.deepEqual([r.minggu.length, r.minggu.at(-1).n, r.minggu.at(-2).n, r.minggu.reduce((a, m) => a + m.n, 0)], [12, 2, 1, 3]);
assert.ok(banding('1.10.0', '1.9.3') > 0 && banding('4.9', '4.9') === 0 && banding('', '1') < 0);
assert.deepEqual([0, 5, 90, 3000].map((m) => lalu(kini - m * 6e4, kini)), ['baru saja', '5 menit lalu', '1 jam lalu', '2 hari lalu']);
assert.equal(ringkas([], kini).semua, 0);
const m = ringkasMinat({ orang: [{ t: kini - H, harga: '>400', gaya: 'warna krem, telinga kelinci, tanpa ekor' }, { t: kini - 9 * H, harga: '', gaya: 'warna abu, telinga kelinci' }, { t: kini, harga: '<150', gaya: '' }], hari: { '2027-01-20': { buka: 5, unduh: 1 }, '2027-01-14': { buka: 2, unduh: 0 }, '2027-01-13': { buka: 99, unduh: 9 } } }, kini);
assert.deepEqual([m.buka, m.unduh, m.baru, m.harga, m.telinga], [7, 1, 2, [['Di bawah Rp150 ribu', 1], ['Di atas Rp400 ribu', 1], ['Tidak diisi', 1]], [['kelinci', 2], ['lainnya', 1]]]);
assert.equal(csv([['=1+1', '+628', 'a"b']]), '\ufeff"\'=1+1","\'+628","a""b"');
console.log('dasbor: lulus');
