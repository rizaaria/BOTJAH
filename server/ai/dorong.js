// POST /kirim: membangunkan HP teman lewat Firebase Cloud Messaging. Isi kiriman sudah terenkripsi dari HP ke HP.
// Hanya untuk pengguna yang login: token Firebase-nya diperiksa di sini. Tidak ada yang disimpan atau dicatat.
const JWK = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const RSA = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
const bytes = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const b64 = (b) => btoa(typeof b === 'string' ? b : String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const json = (s) => JSON.parse(new TextDecoder().decode(bytes(s)));

let keys = { at: 0, list: [] }, access = { until: 0, token: '', who: '' };
export const reset = () => { keys = { at: 0, list: [] }; access = { until: 0, token: '', who: '' }; };

async function publicKey(kid, now) {
  const old = now - keys.at > 36e5;
  // Kunci baru dari Google dicari lagi, tapi paling sering sekali semenit
  if (old || (!keys.list.some((k) => k.kid === kid) && now - keys.at > 6e4)) {
    const r = await fetch(JWK);
    if (!r.ok) throw new Error('jwk');
    keys = { at: now, list: (await r.json()).keys };
  }
  return keys.list.find((k) => k.kid === kid);
}

/** uid pemilik token, atau null. */
export async function verify(token, project, now = Date.now()) {
  try {
    const [h, p, s, lebih] = token.split('.'), head = json(h), c = json(p), t = now / 1000;
    if (lebih !== undefined || head.alg !== 'RS256' || c.aud !== project || c.iss !== 'https://securetoken.google.com/' + project) return null;
    if (!(c.exp > t) || !(c.iat <= t + 60) || !(c.auth_time <= t + 60) || typeof c.sub !== 'string' || !c.sub) return null;
    const jwk = await publicKey(head.kid, now);
    if (!jwk) return null;
    const key = await crypto.subtle.importKey('jwk', jwk, RSA, false, ['verify']);
    return (await crypto.subtle.verify(RSA, key, bytes(s), new TextEncoder().encode(h + '.' + p))) ? c.sub : null;
  } catch (e) {
    if (e.message === 'jwk') throw e;
    return null;
  }
}

async function accessToken(sa, now) {
  if (access.who === sa.client_email && now < access.until) return access.token;
  const t = Math.floor(now / 1000), body = b64(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) + '.' + b64(JSON.stringify({
    iss: sa.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud: 'https://oauth2.googleapis.com/token', iat: t, exp: t + 3600 }));
  const key = await crypto.subtle.importKey('pkcs8', bytes(sa.private_key.replace(/-----[^-]+-----|\s/g, '')), RSA, false, ['sign']);
  const jwt = body + '.' + b64(await crypto.subtle.sign(RSA, key, new TextEncoder().encode(body)));
  const r = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }) });
  if (!r.ok) throw new Error('google');
  const j = await r.json();
  access = { who: sa.client_email, token: j.access_token, until: now + (j.expires_in - 300) * 1000 };
  return access.token;
}

/** Status jawaban: 200, 400, 401, 410 (HP tujuan sudah tidak terdaftar), 413, 429, 502. */
export async function dorong(req, env, take) {
  const sa = JSON.parse(env.FIREBASE_KUNCI), now = Date.now();
  const uid = await verify((req.headers.get('authorization') ?? '').replace(/^Bearer /, ''), sa.project_id, now);
  if (!uid) return 401;
  const text = await req.text();
  if (text.length > 5000) return 413;
  let b;
  try { b = JSON.parse(text); } catch { return 400; }
  if (typeof b?.ke !== 'string' || !/^[\w:-]{20,500}$/.test(b.ke) || typeof b.d !== 'string' || !/^[A-Za-z0-9+/]{0,3600}={0,2}$/.test(b.d)) return 400;
  if (!(await take(uid))) return 429;
  const r = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + (await accessToken(sa, now)), 'Content-Type': 'application/json' },
    body: JSON.stringify({ message: { token: b.ke, data: { d: b.d }, android: { priority: 'HIGH', ttl: '604800s' } } }),
  });
  if (r.ok) return 200;
  const e = await r.text();
  if (r.status === 404 || e.includes('UNREGISTERED') || e.includes('SENDER_ID_MISMATCH')) return 410;
  if (r.status === 401) access.until = 0;
  return r.status === 429 ? 429 : r.status === 400 ? 400 : 502;
}
