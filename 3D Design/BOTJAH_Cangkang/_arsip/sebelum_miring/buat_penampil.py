"""lihat_kucing_3d.html dari _rakit/kucing. python buat_penampil.py <three-bundle.js>  (bundle dibuat sekali; disimpan di _model_asli/penampil.js)"""
import os,sys,json,base64,shutil,trimesh,numpy as np
D=os.path.dirname(os.path.abspath(__file__)); J=D+'/_model_asli/penampil.js'
if len(sys.argv)>1: shutil.copy(sys.argv[1],J)
sys.path.insert(0,os.path.join(D,'..','..','Ekspresi','lcd_kucing')); import gen_ekspresi as E, komponen_asli as K
f=D+'/_rakit/kucing/'; W=json.load(open(f+'warna.json')); B=lambda a:base64.b64encode(a.tobytes()).decode(); P=[]
def add(n,**k):
    m=trimesh.load(f+n+'.stl'); P.append(dict(n=n,v=B(m.vertices.astype('<f4').round(3)),i=B(m.faces.astype('<u4')),**k))
import gen_kucing as GK
add('depan',c=(1,1,1),t='badan',e=-40); add('belakang',c=(1,1,1),t='badan',e=46)
for j in GK.SETS:
    for s,n in((-1,'kiri'),(1,'kanan')):
        for x,t,k in(('','badan',18),('_pink','pink',26)): add(f'telinga_{j}_{n}{x}',c=(1,1,1),t=t,j=j,ev=(s*k*.45,-40-(8 if x else 0),k*.89))
add('ekor',c=(1,1,1),t='badan',ev=(14,64,-6))
for n,v in(('telinga_kiri',(-5,-40,10)),('telinga_kanan',(5,-40,10)),('ekor',(8,55,-3))): add('klip_'+n,c=(.35,.75,.72),t='klip',ev=v)
for a in('depan','belakang'):
    for n in('kiri','kanan'): add(f'alas_{a}_{n}',c=(1,1,1),t='pink',ev=(0,-40 if a=='depan' else 46,-12))
G=dict(lcd=-22,esp32c3=-6,tp4056=-6,mic=-6,getar=-6,baterai=8,pam=20,ttpL=20,ttpR=20,saklar=28,speaker=28); L=[K.WARNA['logam'],K.WARNA['emas']]
for n,c in W.items(): lg=tuple(c) in L; add(n,c=c,e=G[n.split('_')[1]],m=.85 if lg else 0,r=.3 if lg else .12 if n=='k_lcd_2' else .5)
WR={'Krem':dict(klip=(.35,.75,.72),badan=(.99,.93,.82),pink=(.97,.62,.66)),'Oren':dict(klip=(.35,.75,.72),badan=(.97,.66,.34),pink=(1,.84,.78)),'Abu':dict(klip=(.35,.75,.72),badan=(.66,.70,.76),pink=(.97,.70,.75)),'Hitam':dict(klip=(.35,.75,.72),badan=(.16,.16,.18),pink=(.96,.50,.58)),'Putih':dict(klip=(.35,.75,.72),badan=(.98,.98,.97),pink=(1,.72,.77))}
TEL={'klasik':'Kucing klasik','mungil':'Kucing mungil','lancip':'Kucing lancip','beruang':'Beruang','kelinci':'Kelinci'}
dt=dict(tel=TEL,alas=-32.7,lz=K.LZ,yKaca=K.YP-1.88,eLcd=G['lcd'],bagian=P,warna=WR,eks=[dict(n=n,s=E.svg(b,960)) for b,n in E.EX.values()])
open(D+'/lihat_kucing_3d.html','w',encoding='utf8').write('''<!DOCTYPE html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>BOTJAH 3D</title>
<style>body{margin:0;overflow:hidden;font:600 14px system-ui,sans-serif;color:#5a4636}canvas{display:block}#ui{position:fixed;left:12px;bottom:12px;display:flex;flex-wrap:wrap;gap:10px 16px;background:#fffc;padding:10px 14px;border-radius:14px;max-width:calc(100vw - 52px)}label{display:flex;gap:8px;align-items:center}select{font:inherit;color:inherit;border:1px solid #d9c6b0;border-radius:8px;padding:4px 6px;background:#fff}</style>
<div id="ui"><label>Warna<select id="warna"></select></label><label>Telinga<select id="tel"></select></label><label>Ekspresi<select id="eks"></select></label><label>Buka<input id="buka" type="range" min="0" max="100"></label><label><input id="badan" type="checkbox" checked>Cangkang</label></div>
<script>window.DATA='''+json.dumps(dt)+'</script><script>'+open(J,encoding='utf8').read().replace('</script','<\\/script')+'</script></html>')
print(os.path.getsize(D+'/lihat_kucing_3d.html')//1024,'KB',len(P))
