"""lihat_kucing_3d.html dari _rakit/kucing. python buat_penampil.py <three-bundle.js>
Kabel dan lakban dari kabel.py. Bundle hanya perlu dibuat ulang bila _model_asli/penampil_sumber.js diubah: npm i three esbuild; npx esbuild penampil_sumber.js --bundle --minify --outfile=penampil.js"""
import os,sys,json,base64,shutil,trimesh,numpy as np
D=os.path.dirname(os.path.abspath(__file__)); J=D+'/_model_asli/penampil.js'
if len(sys.argv)>1: shutil.copy(sys.argv[1],J)
sys.path.insert(0,os.path.join(D,'..','..','Ekspresi','lcd_kucing')); import gen_ekspresi as E, komponen_asli as K
f=D+'/_rakit/kucing/'; W=json.load(open(f+'warna.json')); B=lambda a:base64.b64encode(a.tobytes()).decode(); P=[]
def add(n,**k):
    m=trimesh.load(f+n+'.stl'); mx=k.pop('mx',1); id_=k.pop('id',n)
    if mx<0: m.vertices[:,0]*=-1; m.faces=m.faces[:,::-1]
    P.append(dict(n=id_,v=B(m.vertices.astype('<f4').round(3)),i=B(m.faces.astype('<u4')),**k))
import gen_kucing as GK
for b in GK.BADAN: add('depan_'+b,c=(1,1,1),t='badan',b=b,e=-40); add('belakang_'+b,c=(1,1,1),t='badan',b=b,e=46)
for j in GK.SETS:
    for s,n in((-1,'kiri'),(1,'kanan')):
        for x,t,k in(('','badan',18),('_pink','pink',26)): add(f'telinga_{j}_{n}{x}',c=(1,1,1),t=t,j=[j],ev=(s*k*.45,-40-(8 if x else 0),k*.89))
for j in('kucing','beruang','kelinci'): add('ekor_'+j,c=(1,1,1),t='badan',j=list(GK.KUCING) if j=='kucing' else [j],ev=(0,66,-16))
for n,v in(('telinga_kiri',(-5,-40,10)),('telinga_kanan',(5,-40,10)),('ekor',(0,55,-8))): add('klip_'+n,c=(.35,.75,.72),t='klip',ev=v)
for a in('depan','belakang'):
    for n in('kiri','kanan'):
      for b in GK.BADAN: add(f'alas_{a}_{n}_{b}',c=(1,1,1),t='pink',b=b,ev=(0,-40 if a=='depan' else 46,-12))
G=dict(lcd=-22,esp32c3=-6,tp4056=-6,mic=-6,getar=-6,baterai=8,pam=20,ttpL=20,ttpR=20,saklar=28,speaker=28); L=[K.WARNA['logam'],K.WARNA['emas']]
for n,c in W.items(): lg=tuple(c) in L; add(n,c=c,e=G[n.split('_')[1]],m=.85 if lg else 0,r=.3 if lg else .12 if n=='k_lcd_2' else .5)
TB=(.80,.42,.16); cu=dict(c=TB,m=.75,r=.32,cu=1)
for j in GK.SETS:
    for s,n in((-1,'kiri'),(1,'kanan')): add(f'lakban_telinga_{j}',mx=s,id=f'cu_{j}_{n}',j=[j],ev=(s*18*.45,-40,18*.89),**cu)
for s in(-1,1): add('lakban_klip',mx=s,id=f'cu_klip{s}',ev=(s*5,-40,10),**cu); add('lakban_slot',mx=s,id=f'cu_slot{s}',e=-40,**cu)
GO=lambda g:[0,-40 if g=='depan' else G[g],0]; KB=[{**k,'ga':GO(k['ga']),'gb':GO(k['gb'])} for k in json.load(open(f+'kabel.json'))]
WR={'Krem':dict(klip=(.35,.75,.72),badan=(.99,.93,.82),pink=(.97,.62,.66)),'Oren':dict(klip=(.35,.75,.72),badan=(.97,.66,.34),pink=(1,.84,.78)),'Abu':dict(klip=(.35,.75,.72),badan=(.66,.70,.76),pink=(.97,.70,.75)),'Hitam':dict(klip=(.35,.75,.72),badan=(.16,.16,.18),pink=(.96,.50,.58)),'Putih':dict(klip=(.35,.75,.72),badan=(.98,.98,.97),pink=(1,.72,.77))}
TEL={'klasik':'Kucing klasik','mungil':'Kucing mungil','lancip':'Kucing lancip','beruang':'Beruang','kelinci':'Kelinci'}
dt=dict(tel=TEL,badan={b:dict(n={'tegak':'Layar tegak','miring':'Layar mendongak'}[b],m=v[0]) for b,v in GK.BADAN.items()},alas=-32.7,lz=K.LZ,yKaca=K.YP-1.88,eLcd=G['lcd'],bagian=P,kabel=KB,warna=WR,eks=[dict(n=n,s=E.svg(b,960)) for b,n in E.EX.values()])
open(D+'/lihat_kucing_3d.html','w',encoding='utf8').write('''<!DOCTYPE html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>BOTJAH 3D</title>
<style>body{margin:0;overflow:hidden;font:600 14px system-ui,sans-serif;color:#5a4636}canvas{display:block}#ui{position:fixed;left:12px;bottom:12px;display:flex;flex-wrap:wrap;gap:10px 16px;background:#fffc;padding:10px 14px;border-radius:14px;max-width:calc(100vw - 52px)}label{display:flex;gap:8px;align-items:center}select{font:inherit;color:inherit;border:1px solid #d9c6b0;border-radius:8px;padding:4px 6px;background:#fff}#daftar{position:fixed;right:12px;top:12px;width:330px;max-width:calc(100vw - 48px);max-height:min(62vh,640px);overflow:auto;background:#fffd;padding:12px 14px;border-radius:14px;font-weight:500;font-size:13px}#daftar b{font-size:15px}small{display:block;color:#7d6a5a;font-size:12px}#isi{margin:8px 0}#isi button,#isi p{all:unset;box-sizing:border-box;display:flex;gap:9px;align-items:center;width:100%;padding:6px;border-radius:8px;cursor:pointer}#isi p{cursor:default}#isi button:hover,#isi button:focus-visible{background:#f3e6d6}#isi .on{background:#ffe2b0}#isi i{flex:none;width:13px;height:13px;border-radius:50%;border:1px solid #0003}#isi span{flex:1}#isi em{font-style:normal;color:#7d6a5a;white-space:nowrap}@media(max-width:700px){#daftar{max-height:34vh;font-size:12px}}</style>
<div id="ui"><label>Warna<select id="warna"></select></label><label>Badan<select id="bdn"></select></label><label>Karakter<select id="tel"></select></label><label>Ekspresi<select id="eks"></select></label><label>Buka<input id="buka" type="range" min="0" max="100"></label><label>Cangkang<select id="badan"><option value="utuh">Utuh<option value="tembus">Tembus pandang<option value="hilang">Disembunyikan</select></label><label>Kabel<select id="kabel"><option value="">Tidak tampil<option value="semua">Semua<option value="daya">Daya dan baterai<option value="layar">Layar<option value="telinga">Telinga + lakban<option value="mic">Mic<option value="speaker">Speaker<option value="getar">Sensor getar</select></label></div><div id="daftar"><b>Kabel</b> <small>klik untuk menyorot, panjang sudah dilebihkan 15 mm</small><div id="isi"></div><small>Nama pad mengikuti model. Kalau tulisan di papanmu berbeda urutan, ikuti tulisannya.</small></div>
<script>window.DATA='''+json.dumps(dt)+'</script><script>'+open(J,encoding='utf8').read().replace('</script','<\\/script')+'</script></html>')
print(os.path.getsize(D+'/lihat_kucing_3d.html')//1024,'KB',len(P))
