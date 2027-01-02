// Perantara AI BOTJAH di Cloudflare Workers (gratis). Kunci Groq hanya ada di sini, tidak pernah di aplikasi.
// Cara memasang: README.md. Isi chat tidak disimpan atau dicatat.
import { DurableObject } from 'cloudflare:workers';
import prompt from './prompt.js';
import { dorong } from './dorong.js';
import { minat } from './minat.js';
export { Minat } from './minat.js';

const GROQ = 'https://api.groq.com/openai/v1';
const MODELS = ['openai/gpt-oss-120b', 'openai/gpt-oss-20b']; // yang kedua dipakai bila jatah yang pertama habis
const MAX_MESSAGES = 11, MAX_CHARS = 2000, MAX_TOKENS = 700, MAX_AUDIO = 600_000;
const PER_MINUTE = 8, PER_DAY = 40; // per alamat internet
const PER_DAY_ALL = 400; // semua pengguna
const PUSH = { minute: 40, day: 600, all: 20_000 }; // notifikasi, per akun dan semua akun

const ENGLISH = 'The user has set the app to English. Always reply in casual, warm English.'; // sama dengan di aplikasi

const reply = (body, status = 200) => Response.json(body, { status });
const fail = (status) => reply({ error: status }, status);
const done = (status) => (status === 200 ? reply({ ok: true }) : fail(status));

/** Penghitung jatah. Yang disimpan hanya sidik alamat hari ini, dihapus saat hari berganti. */
export class Quota extends DurableObject {
  async take(who, now = Date.now(), { minute: perMinute, day: perDay, all: perAll } = { minute: PER_MINUTE, day: PER_DAY, all: PER_DAY_ALL }) {
    const s = this.ctx.storage, day = Math.floor(now / 864e5), minute = Math.floor(now / 6e4);
    if ((await s.get('day')) !== day) {
      await s.deleteAll();
      await s.put('day', day);
    }
    const all = (await s.get('all')) ?? 0, u = (await s.get('u' + who)) ?? { n: 0, m: 0, k: 0 };
    if (u.m !== minute) { u.m = minute; u.k = 0; }
    if (all >= perAll || u.n >= perDay || u.k >= perMinute) return false;
    u.n++; u.k++;
    await s.put({ all: all + 1, ['u' + who]: u });
    return true;
  }
}

/** Hanya giliran pengguna dan jawaban; aturan dan modelnya ditentukan di sini. null = permintaan salah. */
export function clean(body) {
  const m = body?.messages;
  if (!Array.isArray(m) || !m.length || m.length > MAX_MESSAGES) return null;
  for (const x of m) {
    if (!['user', 'assistant'].includes(x?.role) || typeof x.content !== 'string' || !x.content) return null;
  }
  if (m.at(-1).role !== 'user') return null;
  return m.map((x) => ({ role: x.role, content: x.content.slice(0, MAX_CHARS) }));
}

async function chat(req, auth) {
  const text = await req.text();
  if (text.length > 60_000) return fail(413);
  let messages, english = false;
  try {
    const body = JSON.parse(text);
    messages = clean(body);
    english = body.lang === 'en';
  } catch { messages = null; }
  if (!messages) return fail(400);
  let status = 502;
  for (const model of MODELS) {
    const r = await fetch(GROQ + '/chat/completions', {
      method: 'POST',
      headers: { ...auth, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        model, messages: [{ role: 'system', content: english ? prompt + '\n' + ENGLISH : prompt }, ...messages],
        temperature: 0.7, max_completion_tokens: MAX_TOKENS, reasoning_effort: 'low', include_reasoning: false,
      }),
    });
    if (r.ok) return reply({ choices: [{ message: { role: 'assistant', content: (await r.json()).choices?.[0]?.message?.content ?? '' } }] });
    status = r.status;
    if (status !== 429 && status < 500) break;
  }
  return fail(status === 429 ? 429 : 502); // isi kesalahan Groq tidak diteruskan
}

async function hear(req, auth) {
  const size = Number(req.headers.get('content-length'));
  if (!(size > 0 && size <= MAX_AUDIO)) return fail(413); // tanpa ukuran juga ditolak
  let file, form;
  try { form = await req.formData(); file = form.get('file'); } catch { /* bukan formulir */ }
  if (!file || typeof file === 'string' || file.size > MAX_AUDIO) return fail(400);
  const body = new FormData();
  body.set('file', file, 'suara.wav');
  body.set('model', 'whisper-large-v3-turbo');
  body.set('language', form.get('language') === 'en' ? 'en' : 'id');
  body.set('response_format', 'json');
  const r = await fetch(GROQ + '/audio/transcriptions', { method: 'POST', headers: auth, body });
  return r.ok ? reply({ text: (await r.json()).text ?? '' }) : fail(r.status === 429 ? 429 : 502);
}

/** Sidik harian, supaya alamat internet atau akun tidak tersimpan. */
const sidik = async (s) => [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(Math.floor(Date.now() / 864e5) + s)))].slice(0, 10).map((b) => b.toString(16).padStart(2, '0')).join('');

export default {
  async fetch(req, env) {
    const path = new URL(req.url).pathname, run = { '/chat/completions': chat, '/audio/transcriptions': hear }[path];
    if (path === '/' && req.method === 'GET') return reply({ botjah: 'ai', siap: !!env.GROQ_KEY, notifikasi: !!env.FIREBASE_KUNCI, minat: !!(env.FIREBASE_KUNCI && env.MINAT) });
    if (path === '/kirim') {
      if (req.method !== 'POST') return fail(405);
      if (!env.FIREBASE_KUNCI) return fail(503);
      try {
        return done(await dorong(req, env, async (uid) => env.QUOTA.get(env.QUOTA.idFromName('dorong')).take(await sidik(uid), Date.now(), PUSH)));
      } catch {
        return fail(502);
      }
    }
    if (path === '/minat' || path === '/lihat') {
      if (!env.FIREBASE_KUNCI || !env.MINAT) return fail(503);
      try {
        return await minat(req, env, path, async (batas, nama) => env.QUOTA.get(env.QUOTA.idFromName(nama)).take(await sidik(req.headers.get('cf-connecting-ip') ?? ''), Date.now(), batas));
      } catch {
        return fail(502);
      }
    }
    if (!run) return fail(404);
    if (req.method !== 'POST') return fail(405);
    if (!env.GROQ_KEY) return fail(503);
    const id = await sidik(req.headers.get('cf-connecting-ip') ?? '');
    if (!(await env.QUOTA.get(env.QUOTA.idFromName('jatah')).take(id))) return fail(429);
    try {
      return await run(req, { Authorization: 'Bearer ' + env.GROQ_KEY });
    } catch {
      return fail(502);
    }
  },
};
