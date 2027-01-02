// Pendaftaran peminat dan hitungan pengunjung dari halaman web.
// POST /minat daftar, DELETE /minat batal (kunci dari browser pendaftar, atau pengelola), GET /minat khusus pengelola, POST /lihat hitungan tanpa identitas.
import { DurableObject } from 'cloudflare:workers';
import { verify } from './dorong.js';

const MAKS = 5000, HARI = 864e5;
export const HARGA = ['<150', '150-250', '250-400', '>400'];
export const BATAS = { minute: 4, day: 10, all: 1000 }, BATAS_LIHAT = { minute: 10, day: 40, all: 20_000 };
const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');
const sidik = async (s) => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
const rapi = (s, n) => (typeof s === 'string' ? s.replace(/[\p{C}\p{Zl}\p{Zp}]/gu, '').trim().slice(0, n) : '');

/** Email huruf kecil, atau nomor WhatsApp berawalan kode negara. null = bukan keduanya. */
export function kontak(s) {
  const t = rapi(s, 120);
  if (t.includes('@')) return /^[^\s@<>"',;:()[\]\\]+@[^\s@<>"',;:()[\]\\]+\.[a-z]{2,}$/i.test(t) ? t.toLowerCase() : null;
  if (!/^\+?[\d\s().-]+$/.test(t)) return null;
  const d = t.replace(/\D/g, '').replace(/^0/, '62');
  return d.length >= 10 && d.length <= 15 ? '+' + d : null;
}

export class Minat extends DurableObject {
  async daftar(d, kini = Date.now()) {
    const s = this.ctx.storage, id = 'm' + (await sidik(d.kontak)).slice(0, 24), kunci = hex(crypto.getRandomValues(new Uint8Array(16))), k = await sidik(kunci);
    if (await s.get(id)) return kunci; // sudah terdaftar: isi lama tidak ditimpa, dan pengirim tidak diberi tahu
    const n = (await s.get('jumlah')) ?? 0;
    if (n >= MAKS) return null;
    await s.put({ [id]: { ...d, t: kini, k }, jumlah: n + 1 });
    return kunci;
  }

  async #hapus(id) {
    const s = this.ctx.storage;
    if (!(await s.delete(id))) return false;
    await s.put('jumlah', Math.max(0, ((await s.get('jumlah')) ?? 1) - 1));
    return true;
  }

  /** Dari browser pendaftar: kontaknya dan kuncinya harus cocok. */
  async batal(k, kunci) {
    const id = 'm' + (await sidik(k)).slice(0, 24), d = await this.ctx.storage.get(id);
    return !!d && d.k === (await sidik(kunci)) && this.#hapus(id);
  }

  buang(id) { return this.#hapus('m' + id); }

  async lihat(apa, kini = Date.now()) {
    const s = this.ctx.storage, hari = 'h' + new Date(kini + 252e5).toISOString().slice(0, 10), d = (await s.get(hari)) ?? { buka: 0, unduh: 0 }; // hari menurut WIB
    d[apa]++;
    await s.put(hari, d);
  }

  async semua() {
    const s = this.ctx.storage, orang = [...(await s.list({ prefix: 'm' }))].map(([id, { k, ...d }]) => ({ id: id.slice(1), ...d }));
    return { orang, hari: Object.fromEntries([...(await s.list({ prefix: 'h', reverse: true, limit: 90 }))].map(([h, d]) => [h.slice(1), d])) };
  }
}

/** uid bila token milik pengelola: dokumen admin/{uid} harus ada, dibaca memakai tokennya sendiri. */
async function pengelola(req, proyek) {
  const token = (req.headers.get('authorization') ?? '').replace(/^Bearer /, ''), uid = token && (await verify(token, proyek));
  if (!uid) return null;
  const r = await fetch(`https://firestore.googleapis.com/v1/projects/${proyek}/databases/(default)/documents/admin/${encodeURIComponent(uid)}`, { headers: { Authorization: 'Bearer ' + token } });
  return r.ok ? uid : null;
}

/** take(batas, nama): jatah per alamat internet. */
export async function minat(req, env, path, take) {
  const proyek = JSON.parse(env.FIREBASE_KUNCI).project_id, asal = req.headers.get('origin');
  if (![`https://${proyek}.web.app`, `https://${proyek}.firebaseapp.com`].includes(asal)) return new Response(null, { status: 403 });
  const jawab = (status, isi = {}) => Response.json(isi, { status, headers: { 'Access-Control-Allow-Origin': asal, Vary: 'Origin', 'Cache-Control': 'no-store' } });
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: { 'Access-Control-Allow-Origin': asal, 'Access-Control-Allow-Methods': 'GET, POST, DELETE', 'Access-Control-Allow-Headers': 'authorization, content-type', 'Access-Control-Max-Age': '86400', Vary: 'Origin' } });
  const db = env.MINAT.get(env.MINAT.idFromName('minat')), admin = req.headers.has('authorization');
  if (admin && !(await pengelola(req, proyek))) return jawab(401);
  if (path === '/minat' && req.method === 'GET') return admin ? jawab(200, await db.semua()) : jawab(401);
  if (req.method !== 'POST' && !(path === '/minat' && req.method === 'DELETE')) return jawab(405);

  const teks = await req.text();
  if (teks.length > 2000) return jawab(413);
  let b;
  try { b = JSON.parse(teks); } catch { b = null; }
  if (typeof b !== 'object' || !b) return jawab(400);
  if (path === '/lihat') {
    if (b.apa !== 'buka' && b.apa !== 'unduh') return jawab(400);
    if (await take(BATAS_LIHAT, 'lihat')) await db.lihat(b.apa);
    return jawab(200);
  }
  if (admin) return req.method === 'DELETE' && /^[0-9a-f]{24}$/.test(b.id) ? jawab((await db.buang(b.id)) ? 200 : 404) : jawab(400);
  const k = kontak(b.kontak);
  if (!k) return jawab(400, { salah: 'kontak' });
  if (!(await take(BATAS, 'minat'))) return jawab(429);
  if (req.method === 'DELETE') return jawab(typeof b.kunci === 'string' && (await db.batal(k, b.kunci)) ? 200 : 404);
  const kunci = await db.daftar({ kontak: k, nama: rapi(b.nama, 40), harga: HARGA.includes(b.harga) ? b.harga : '', gaya: rapi(b.gaya, 80) });
  return kunci ? jawab(200, { kunci, kontak: k }) : jawab(507);
}
