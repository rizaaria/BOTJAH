"""Kabel dan lakban tembaga 3D sesuai code/WIRING.md -> _rakit/kucing/kabel.json dan lakban_*.stl, dipakai buat_penampil.py.
  python kabel.py
Tiap kabel dicarikan jalan terpendek lewat ruang kosong antar komponen (petak 0,7 mm), jadi sekaligus memeriksa kabelnya muat.
Letak pad ESP32, INMP441, PAM8403, saklar, dan TP4056 dari model 3D. Nama pad bisa berbeda di modul lain: ikuti tulisan di papan."""
import os,json,heapq,numpy as np
from PIL import Image,ImageDraw,ImageChops
from scipy import ndimage as nd
import gen_kucing as G, komponen_asli as K
from gen import box,mesh,union
RA=G.RA; H=.7; RK=.42      # petak, jari-jari kabel (AWG 30 berlapis +-0,8 mm)
MERAH,HITAM,ORANYE=(.86,.12,.12),(.1,.1,.11),(.98,.5,.08)
KUNING,HIJAU,BIRU,UNGU,PUTIH,TOSKA,ABU,COKLAT=(.95,.78,.1),(.15,.62,.25),(.15,.4,.9),(.58,.25,.8),(.93,.93,.92),(.05,.65,.68),(.55,.57,.6),(.5,.29,.12)
esp={n:(-22.86+2.54*i,-4.4,z) for z,b in((7.91,'5V GND 3V3 4 3 2 1 0'),(-7.91,'5 6 7 8 9 10 20 21')) for i,n in enumerate(b.split())}
lcd={n:(i*2.54-7.62,K.YP+1.6,K.LZ-24.9) for i,n in enumerate('RST CS DC SDA SCL GND VCC'.split())}
mic={n:(x,-4.6,z) for x,b in((-3.81,('L/R','WS','SCK')),(3.81,('SD','VDD','GND'))) for n,z in zip(b,(19.14,16.6,14.06))}
pam={'VCC':(-9.45,5.2,2.51),'GND':(-9.45,5.2,-.05),'L-IN':(-9.45,5.2,-7.77),'L+':(9.45,5.2,2.49),'L-':(9.45,5.2,-.07)}
tp={'IN+':(14,-4.9,-17.4),'IN-':(-.1,-4.9,-17.4),'OUT+':(14,-4.9,7.2),'OUT-':(-.1,-4.9,7.2),'B+':(10.15,-4.9,7.2),'B-':(3.7,-4.9,7.2)}
ttp=lambda c:{n:(c-5+5*k,4.5,5.8) for k,n in enumerate(('GND','OUT','VCC'))}
L,R=ttp(-7.8),ttp(7.8); sw={'1':(-.11,10.45,-14.2),'2':(2.77,10.45,-14.2)}
T=G.TK['telinga_kanan']; slot=np.array(T(box(-.05,.05,-4.3,-4.2,-2.6,-2.5)).bounding_box()).reshape(2,3).mean(0)
# (jalur, dari, titik, ke, titik, warna, komponen kecil di tengah jalan, bagian asal, bagian tujuan)
J=[('daya','ESP32 5V',esp['5V'],'TP4056 IN+',tp['IN+'],MERAH,'','esp32c3','tp4056'),
 ('daya','ESP32 GND',esp['GND'],'TP4056 IN-',tp['IN-'],HITAM,'','esp32c3','tp4056'),
 ('daya','Baterai +',(19.4,-2.6,6),'TP4056 B+',tp['B+'],MERAH,'','baterai','tp4056'),
 ('daya','Baterai -',(19.4,-2.6,-6),'TP4056 B-',tp['B-'],HITAM,'','baterai','tp4056'),
 ('daya','TP4056 OUT+',tp['OUT+'],'Saklar',sw['1'],MERAH,'','tp4056','saklar'),
 ('daya','TP4056 OUT-',tp['OUT-'],'PAM8403 GND',pam['GND'],HITAM,'','tp4056','pam'),
 ('daya','Saklar',sw['2'],'PAM8403 VCC',pam['VCC'],MERAH,'','saklar','pam'),
 ('daya','PAM8403 VCC',pam['VCC'],'ESP32 5V',esp['5V'],ORANYE,'dioda 1N5819, garis ke arah ESP32','pam','esp32c3'),
 ('daya','PAM8403 VCC',pam['VCC'],'ESP32 GPIO0',esp['0'],COKLAT,'100k (satu lagi 100k + 100nF dari GPIO0 ke GND)','pam','esp32c3'),
 ('layar','ESP32 3V3',esp['3V3'],'LCD VCC',lcd['VCC'],MERAH,'','esp32c3','lcd'),
 ('layar','ESP32 GND',esp['GND'],'LCD GND',lcd['GND'],HITAM,'','esp32c3','lcd'),
 ('layar','LCD GND',lcd['GND'],'LCD CS',lcd['CS'],HITAM,'','lcd','lcd'),
 ('layar','ESP32 GPIO6',esp['6'],'LCD SCL',lcd['SCL'],KUNING,'','esp32c3','lcd'),
 ('layar','ESP32 GPIO7',esp['7'],'LCD SDA',lcd['SDA'],HIJAU,'','esp32c3','lcd'),
 ('layar','ESP32 GPIO2',esp['2'],'LCD DC',lcd['DC'],BIRU,'','esp32c3','lcd'),
 ('layar','ESP32 GPIO21',esp['21'],'LCD RST',lcd['RST'],PUTIH,'','esp32c3','lcd'),
 ('mic','ESP32 3V3',esp['3V3'],'INMP441 VDD',mic['VDD'],MERAH,'','esp32c3','mic'),
 ('mic','ESP32 GND',esp['GND'],'INMP441 GND',mic['GND'],HITAM,'','esp32c3','mic'),
 ('mic','INMP441 GND',mic['GND'],'INMP441 L/R',mic['L/R'],HITAM,'','mic','mic'),
 ('mic','ESP32 GPIO8',esp['8'],'INMP441 SCK',mic['SCK'],KUNING,'','esp32c3','mic'),
 ('mic','ESP32 GPIO9',esp['9'],'INMP441 WS',mic['WS'],BIRU,'','esp32c3','mic'),
 ('mic','ESP32 GPIO20',esp['20'],'INMP441 SD',mic['SD'],HIJAU,'','esp32c3','mic'),
 ('telinga','Lakban telinga kiri',(-slot[0],slot[1],slot[2]),'TTP223 kiri, bidang sentuh',(-7.8,5.5,12.4),HIJAU,'','depan','ttpL'),
 ('telinga','Lakban telinga kanan',tuple(slot),'TTP223 kanan, bidang sentuh',(7.8,5.5,12.4),HIJAU,'','depan','ttpR'),
 ('telinga','TTP223 kiri OUT',L['OUT'],'ESP32 GPIO1',esp['1'],TOSKA,'','ttpL','esp32c3'),
 ('telinga','TTP223 kanan OUT',R['OUT'],'ESP32 GPIO3',esp['3'],UNGU,'','ttpR','esp32c3'),
 ('telinga','ESP32 3V3',esp['3V3'],'TTP223 kiri VCC',L['VCC'],MERAH,'','esp32c3','ttpL'),
 ('telinga','TTP223 kiri VCC',L['VCC'],'TTP223 kanan VCC',R['VCC'],MERAH,'','ttpL','ttpR'),
 ('telinga','PAM8403 GND',pam['GND'],'TTP223 kiri GND',L['GND'],HITAM,'','pam','ttpL'),
 ('telinga','TTP223 kiri GND',L['GND'],'TTP223 kanan GND',R['GND'],HITAM,'','ttpL','ttpR'),
 ('speaker','ESP32 GPIO5',esp['5'],'PAM8403 L-IN',pam['L-IN'],BIRU,'saringan: 10k lalu 1uF; 1k dan 22nF ke GND','esp32c3','pam'),
 ('speaker','PAM8403 L+',pam['L+'],'Speaker +',(4,20.6,6.6),MERAH,'','pam','speaker'),
 ('speaker','PAM8403 L-',pam['L-'],'Speaker -',(-4,20.6,6.6),HITAM,'','pam','speaker'),
 ('getar','ESP32 GPIO4',esp['4'],'SW-18010P',(18.9,-6.2,12.2),ABU,'','esp32c3','getar'),
 ('getar','SW-18010P',(18.9,-6.2,-3.8),'TP4056 IN-',tp['IN-'],HITAM,'','getar','tp4056')]
def lakban():
    """per telinga: bidang di balik pink; lalu jalur lewat celah, turun di klip, dan lakban kedua di slot badan"""
    o={}
    for j,(e,pk) in G.buat_telinga().items():
        m=(pk-pk.translate([0,-.14,0])).decompose(); m=union([c for c in m if c.volume()>.2]); o[f'telinga_{j}']=m
        assert m.volume()>3,(j,m.volume())
    o['klip']=T(box(-1.5,1.5,-4.05,-1.8,3.9,4.0)+box(-1.5,1.5,-1.9,-1.8,-3.3,4.0)); o['slot']=T(box(-1.5,1.5,-2.0,-1.91,-2.6,.4)+box(-1.5,1.5,-4.4,-1.91,-2.6,-2.45))
    return o
def raster(ms,g):
    """petak yang kena benda padat, dari irisan mendatar"""
    V=np.zeros([len(q) for q in g],bool); nx,ny=len(g[0]),len(g[1])
    for m in ms:
        b=m.bounding_box()
        for k in np.where((g[2]>=b[2]-H/2)&(g[2]<=b[5]+H/2))[0]:
            im=Image.new('1',(nx,ny))
            for p in m.slice(float(np.clip(g[2][k],b[2]+.01,b[5]-.01))).to_polygons():
                t=Image.new('1',(nx,ny)); ImageDraw.Draw(t).polygon([((x-g[0][0])/H,(y-g[1][0])/H) for x,y in p],fill=1,outline=1); im=ImageChops.logical_xor(im,t)
            V[:,:,k]|=np.array(im).T
    return V
def rute():
    P,_=G.bangun('tegak'); PM,_=G.bangun('miring'); g=[np.arange(-28,28.1,H)]*3; X=np.meshgrid(*g,indexing='ij'); r=np.sqrt(sum(q*q for q in X))
    komp=[K.selubung(v,k) for k,v in K.muat().items()]; padat=raster(komp+list(P.values())+list(PM.values())+[G.TK[k](G.klip()) for k in('telinga_kanan','telinga_kiri')],g)|(r>G.R-G.W-.3)|(X[1]<G.YM+G.W+.2)
    jauh=nd.distance_transform_edt(~padat)*H; bebas=jauh>=.55      # sumbu kabel minimal +-0,5 mm dari permukaan
    lab,n=nd.label(bebas,np.ones((3,3,3))); besar=lab==np.argmax(np.bincount(lab.ravel())[1:])+1; print('ruang kabel (cm3):',round(besar.sum()*H**3/1000,1),'| ruang terpisah:',n)
    pakai=np.zeros(padat.shape,np.float32); N=[(a,b,c,np.sqrt(a*a+b*b+c*c)) for a in(-1,0,1) for b in(-1,0,1) for c in(-1,0,1) if a or b or c]; idx=np.argwhere(besar); pos=idx*H-28; out=[]
    def dekat(p,arah): # petak bebas terdekat dari pad
        d=np.linalg.norm(pos-np.array(p),axis=1); i=d.argmin(); return tuple(idx[i]),float(d[i])
    for (jl,a,pa,b,pb,w,ket,ga,gb) in J:
        (s,ds),(e,de)=dekat(pa,0),dekat(pb,0); D={s:0.}; A={}; Q=[(0.,s)]; E=np.array(e)
        while Q:
            f,u=heapq.heappop(Q)
            if u==e: break
            for da,db,dc,l in N:
                v=(u[0]+da,u[1]+db,u[2]+dc)
                if not besar[v]: continue
                q=D[u]+l*(1+3.*pakai[v]+.5*max(0,1.6-jauh[v]))
                if q<D.get(v,1e9): D[v]=q; A[v]=u; heapq.heappush(Q,(q+np.sqrt(((E-v)**2).sum()),v))
        else: raise SystemExit(f'KABEL BUNTU {a} -> {b}')
        p=[e]
        while p[-1]!=s: p.append(A[p[-1]])
        p=p[::-1]; m=np.zeros(padat.shape,bool); m[tuple(np.array(p).T)]=1; pakai+=nd.gaussian_filter(m.astype(np.float32),.8)*4
        q=np.array(p)*H-28.; q=np.vstack([pa,q,pb]).astype(float); u=q.copy()
        for _ in range(12): # haluskan selama tetap bebas
            c=u.copy(); c[1:-1]=(u[:-2]+2*u[1:-1]+u[2:])/4; k=np.clip(np.round((c+28)/H).astype(int),0,len(g[0])-1); ok=jauh[tuple(k.T)]>=.5; ok[[0,-1]]=0; u[ok]=c[ok]
        pj=np.linalg.norm(np.diff(u,axis=0),axis=1).sum(); t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(u,axis=0),axis=1))]; n=max(5,int(pj/1.6)); u=np.c_[tuple(np.interp(np.linspace(0,pj,n),t,u[:,i]) for i in range(3))]
        k=np.clip(np.round((u+28)/H).astype(int),0,len(g[0])-1); tm=((jauh[tuple(k.T)]<.35)&(np.minimum(np.linalg.norm(u-u[0],axis=1),np.linalg.norm(u-u[-1],axis=1))>4)).sum()   # dekat pad memang menempel
        out.append(dict(j=jl,a=a,b=b,w=w,k=ket,ga=ga,gb=gb,mm=round(float(pj)),p=u.round(2).tolist())); print(f'{jl:8}{a:24}{b:30}{pj:5.0f} mm  pad {ds:.1f}/{de:.1f}{"  MENEMBUS "+str(tm) if tm else ""}')
    v=sum(o['mm'] for o in out)*np.pi*RK**2/1000; print(len(out),'kabel, total',sum(o['mm'] for o in out),'mm, isi',round(v,2),'cm3'); return out
if __name__=='__main__':
    for n,m in lakban().items(): mesh(m).export(f'{RA}/lakban_{n}.stl')
    json.dump(rute(),open(RA+'/kabel.json','w'))
