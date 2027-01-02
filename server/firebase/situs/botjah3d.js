// BOTJAH 3D dengan WebGL. Bentuk dan pencahayaannya sama dengan app/lib/widgets/botjah_3d.dart.
const JARAK = 260, ZC = 5, TINGGI = 88, LCD = { y: -13.3, z: 4, r: 16.2 };
export const WARNA = { krem: ['#FFF3D6', '#F7A3AD'], oren: ['#FBAE5C', '#FFDCCB'], abu: ['#B4BECC', '#F7B6C2'], hitam: ['#3B3A44', '#F08496'], putih: ['#FDFCFA', '#FFBBC7'] };
export const AKSESORI = { pita: ['#F04C6A'], bunga: ['#BEA0FF', '#FFCD50'], topi: ['#6C8CFF', '#FFD65C'], rok: ['#F47C9B'], mahkota: ['#F7C542'] };
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255);

const VS = `attribute vec3 p,n;attribute float w;uniform vec4 r;uniform float f,q;uniform vec3 s;varying vec3 vn;varying float vw;
vec3 putar(vec3 v){float y=v.x*r.y+v.y*r.x;return vec3(v.x*r.x-v.y*r.y,y*r.z-v.z*r.w,y*r.w+v.z*r.z);}
void main(){vec3 a=p*.01;a.x*=s.x;a.z=(a.z+32.6)*s.y-32.6;a.xy*=s.z;vec3 c=putar(a-vec3(0,0,${ZC}.));vec3 m=n;m.x*=s.x;vn=putar(m);vw=w;
float d=${JARAK}.+c.y;gl_Position=vec4(c.x*f,c.z*f*q,(c.y/90.)*d,d);}`;
const FS = `precision mediump float;varying vec3 vn;varying float vw;uniform vec3 k[6];
void main(){vec3 n=normalize(vn);float l=.5+.5*dot(n,vec3(-.42,-.62,.66)),a=clamp(.5+.55*l*l+.06*n.z,0.,1.06),h=dot(n,vec3(-.2,-.88,.42)),g=h>.9?(h-.9)*(h-.9)*7.45:0.,t=(1.-a)*.102;
int i=int(vw+.5);vec3 c=i==0?k[0]:i==1?k[1]:i==2?k[2]:i==3?k[3]:i==4?k[4]:k[5];gl_FragColor=vec4(c*a+g+vec3(0.,-t*.2,t),1.);}`;
const VL = `attribute vec2 p;uniform vec4 r;uniform float f,q;uniform vec3 s;varying vec2 u;
void main(){u=p*.5+.5;vec3 a=vec3(p.x*${LCD.r},${LCD.y},${LCD.z}.+p.y*${LCD.r});a.z=(a.z+32.6)*s.y-32.6;a.xy*=s.z;a.z-=${ZC}.;float y=a.x*r.y+a.y*r.x;vec3 c=vec3(a.x*r.x-a.y*r.y,y*r.z-a.z*r.w,y*r.w+a.z*r.z);
float d=${JARAK}.+c.y;gl_Position=vec4(c.x*f,c.z*f*q,(c.y/90.)*d-.02*d,d);}`;
const FL = `precision mediump float;varying vec2 u;uniform sampler2D t;void main(){vec2 d=u-.5;if(dot(d,d)>.25)discard;gl_FragColor=vec4(texture2D(t,vec2(u.x,1.-u.y)).rgb,1.);}`;

export class Botjah3D {
  constructor(kanvas, layar) {
    const gl = this.gl = kanvas.getContext('webgl', { alpha: true, antialias: true, premultipliedAlpha: true });
    if (!gl) throw new Error('webgl');
    this.kanvas = kanvas;
    this.layar = layar; // kanvas 2D wajahnya
    this.yaw = 0;
    this.pitch = 0.1;
    this.lentur = 1; // 1 = biasa, kurang = gepeng
    this.bagian = {};
    this.gaya = { warna: 'krem', telinga: 'klasik', ekor: 'kucing', kepala: '', baju: '' };
    const buat = (v, f) => {
      const p = gl.createProgram();
      for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) {
        const h = gl.createShader(t);
        gl.shaderSource(h, s);
        gl.compileShader(h);
        if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(h));
        gl.attachShader(p, h);
      }
      gl.linkProgram(p);
      return { p, u: (n) => gl.getUniformLocation(p, n), a: (n) => gl.getAttribLocation(p, n) };
    };
    this.badan = buat(VS, FS);
    this.muka = buat(VL, FL);
    this.kotak = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, this.kotak);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    this.tekstur = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, this.tekstur);
    for (const [k, v] of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    gl.enable(gl.DEPTH_TEST);
  }

  ambil(n) {
    return (this.bagian[n] ??= fetch(`/aset/${n}.bin`).then(async (r) => {
      if (!r.ok) throw new Error(n);
      const b = await r.arrayBuffer(), d = new DataView(b), t = d.getUint32(4, true), o = new DataView(new ArrayBuffer(t * 36)), gl = this.gl;
      for (let c = 0; c < t * 3; c++) {
        for (let k = 0; k < 3; k++) {
          o.setInt16(c * 12 + k * 2, d.getInt16(8 + (c * 3 + k) * 2, true), true);
          o.setInt8(c * 12 + 6 + k, d.getInt8(8 + t * 18 + c * 3 + k));
        }
        o.setUint8(c * 12 + 9, d.getUint8(8 + t * 27 + ((c / 3) | 0)));
      }
      const buf = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      gl.bufferData(gl.ARRAY_BUFFER, o.buffer, gl.STATIC_DRAW);
      return { buf, n: t * 3 };
    }).catch((e) => { delete this.bagian[n]; throw e; }));
  }

  /** Mengganti dandanan setelah semua bentuknya siap, supaya tidak ada bagian yang hilang sebentar. */
  async pakai(gaya) {
    const g = { ...this.gaya, ...gaya }, tiket = (this.tiket = (this.tiket ?? 0) + 1);
    const per = (a) => (a === 'pita' || a === 'bunga' ? `aks_${a}_${g.telinga}` : 'aks_' + a);
    const nama = ['badan', 'telinga_' + g.telinga, g.baju ? per(g.baju) : g.ekor ? 'ekor_' + g.ekor : '', g.kepala ? per(g.kepala) : ''].filter(Boolean);
    this.gaya = g;
    const b = await Promise.all(nama.map((n) => this.ambil(n)));
    if (tiket !== this.tiket) return;
    this.daftar = [...b.map((x) => [x, 1]), [b[1], -1]];
    const kep = AKSESORI[g.kepala], baj = AKSESORI[g.baju], rim = '#1A1820';
    this.warna = new Float32Array([...WARNA[g.warna], rim, kep?.[0] ?? rim, kep?.at(-1) ?? rim, baj?.[0] ?? rim].flatMap(rgb));
  }

  telinga(sisi) {
    const [x, y, z] = [sisi * 18.5, -7, (this.gaya.telinga === 'kelinci' ? 36 : 29) - ZC], c = Math.cos(this.yaw), s = Math.sin(this.yaw), cp = Math.cos(this.pitch), sp = Math.sin(this.pitch);
    const y1 = x * s + y * c, k = this.ukur / (JARAK + y1 * cp - z * sp);
    return [this.lebar / 2 + (x * c - y * s) * k, this.tengah - (y1 * sp + z * cp) * k];
  }

  gambar(mukaBaru) {
    const gl = this.gl, k = this.kanvas, dpr = Math.min(devicePixelRatio || 1, 2), L = k.clientWidth, T = k.clientHeight;
    if (!this.daftar || !L) return;
    if (k.width !== Math.round(L * dpr) || k.height !== Math.round(T * dpr)) { k.width = Math.round(L * dpr); k.height = Math.round(T * dpr); }
    gl.viewport(0, 0, k.width, k.height);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    const sisi = Math.min(L, T), tinggi = this.gaya.telinga === 'kelinci' || this.gaya.kepala === 'topi' ? 104 : TINGGI; // telinga panjang dan topi tidak terpotong
    this.lebar = L;
    this.tengah = T / 2;
    this.ukur = (sisi / tinggi) * JARAK;
    const r = [Math.cos(this.yaw), Math.sin(this.yaw), Math.cos(this.pitch), Math.sin(this.pitch)], lentur = [this.lentur, 1 / Math.sqrt(this.lentur)];
    const umum = (p, cermin) => {
      gl.uniform4fv(p.u('r'), r);
      gl.uniform3f(p.u('s'), cermin, ...lentur);
      gl.uniform1f(p.u('f'), (2 * this.ukur) / L);
      gl.uniform1f(p.u('q'), L / T); // tetap bulat di kanvas yang tidak persegi
    };
    gl.useProgram(this.badan.p);
    gl.uniform3fv(this.badan.u('k'), this.warna);
    const [ap, an, aw] = ['p', 'n', 'w'].map(this.badan.a);
    for (const [m, cermin] of this.daftar) {
      umum(this.badan, cermin);
      gl.bindBuffer(gl.ARRAY_BUFFER, m.buf);
      for (const a of [ap, an, aw]) gl.enableVertexAttribArray(a);
      gl.vertexAttribPointer(ap, 3, gl.SHORT, false, 12, 0);
      gl.vertexAttribPointer(an, 3, gl.BYTE, true, 12, 6);
      gl.vertexAttribPointer(aw, 1, gl.UNSIGNED_BYTE, false, 12, 9);
      gl.drawArrays(gl.TRIANGLES, 0, m.n);
    }
    gl.disableVertexAttribArray(an);
    gl.disableVertexAttribArray(aw);
    gl.useProgram(this.muka.p);
    umum(this.muka, 1);
    gl.bindTexture(gl.TEXTURE_2D, this.tekstur);
    if (mukaBaru || !this.terisi) { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, this.layar); this.terisi = true; }
    const a = this.muka.a('p');
    gl.bindBuffer(gl.ARRAY_BUFFER, this.kotak);
    gl.enableVertexAttribArray(a);
    gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }
}
