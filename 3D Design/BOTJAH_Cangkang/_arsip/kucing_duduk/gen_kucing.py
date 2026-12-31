"""BOTJAH KUCING BOLA - badan bola, LCD bulat GC9A01 1,28". Satuan mm.
  pip install numpy scipy trimesh manifold3d scikit-image ;  python gen_kucing.py
x = lebar, y = depan(-) ke belakang(+), z = tinggi, pusat bola di 0. Ukuran komponen: komponen_asli.py"""
import os, sys, json, numpy as np, trimesh
from manifold3d import Mesh
from skimage.measure import marching_cubes
import komponen_asli as KA
from gen import M, CS, Q, box, cz, cy, ell, slab_y, union, mesh, grille
OUT=os.path.dirname(os.path.abspath(__file__)); DST=os.path.join(OUT,'STL_kucing'); RA=os.path.join(OUT,'_rakit','kucing')
H=float(os.environ.get('GRID',.45))    # resolusi kulit luar
R=27.8; W=1.7; CLR=.15; YM=-14.9       # radius bola, tebal dinding, kelonggaran, bidang muka depan
LZ=KA.LZ; YP=KA.YP; RV=17.0            # pusat layar, muka PCB LCD, radius jendela (area aktif 16,2)
ALAS=-29.4                             # bidang lantai
# ---------- fungsi jarak (SDF) ----------
G=[np.arange(a,e,H) for a,e in((-33,33),(-23,31),(-34,46))]
X,Y,Z=np.meshgrid(*G,indexing='ij',sparse=True)
L=lambda *a:np.sqrt(sum(q*q for q in a))
def smin(a,c,k): h=np.maximum(k-abs(a-c),0)/k; return np.minimum(a,c)-h*h*k/4
def badan(o=0):  # bola dengan muka depan rata, o = offset ke dalam
    a=L(X,Y,Z)-R; b=YM-Y; k=5.; h=np.maximum(k-abs(a-b),0)/k; return np.maximum(a,b)+h*h*k/4+o
def kapsul(p,q,ra,rb):
    p,q=np.array(p,float),np.array(q,float); d=q-p; P=(X-p[0],Y-p[1],Z-p[2]); t=np.clip(sum(P[i]*d[i] for i in range(3))/(d@d),0,1)
    return L(*(P[i]-t*d[i] for i in range(3)))-(ra+(rb-ra)*t)
def elip(c,r):
    P=[(q-c[i]) for i,q in enumerate((X,Y,Z))]; k0=L(*(P[i]/r[i] for i in range(3))); k1=L(*(P[i]/r[i]**2 for i in range(3)))
    return k0*(k0-1)/np.maximum(k1,1e-6)
TH,TILT,EY=37,22,1.0      # telinga: posisi, kemiringan (derajat), pusat y
EP=np.array([R*np.sin(np.radians(TH)),R*np.cos(np.radians(TH))])
SEG=[(-7.2,-4),(7.2,-4),(.9,9.6)]    # segitiga telinga (koordinat lokal u,v), dibulatkan radius RE
RE=3.6
def lokal(s):
    a=np.radians(TILT); x=s*X-EP[0]; z=Z-EP[1]; return x*np.cos(a)-z*np.sin(a), x*np.sin(a)+z*np.cos(a)
def segitiga(u,v,P):
    d=1e9; sg=-1e9
    for i in range(3):
        a,e=np.array(P[i]),np.array(P[(i+1)%3]); g=e-a; t=np.clip(((u-a[0])*g[0]+(v-a[1])*g[1])/(g@g),0,1)
        d=np.minimum(d,L(u-a[0]-t*g[0],v-a[1]-t*g[1])); sg=np.maximum(sg,((u-a[0])*g[1]-(v-a[1])*g[0])/np.hypot(*g))
    return np.where(sg>0,d,-d)
def telinga(s,o=0):
    u,v=lokal(s); d=segitiga(u,v,SEG); w=abs(Y-EY)-1.6
    return L(np.maximum(d,0),np.maximum(w,0))+np.minimum(np.maximum(d,w),0)-RE+o
KAKI=(13.6,-12.2,-22.8)   # telapak depan
def solid(f):
    f=np.broadcast_to(f,[len(g) for g in G]); v,t,_,_=marching_cubes(f.astype(np.float32),0,spacing=(H,)*3,gradient_direction='ascent')
    v=v+[g[0] for g in G]; m=M(Mesh(v.astype(np.float32),t.astype(np.uint32)))
    assert m.status().name=='NoError',m.status(); return m if m.volume()>0 else M(Mesh(v.astype(np.float32),t[:,::-1].astype(np.uint32)))
def kulit():
    f=badan()
    for s in(-1,1): f=smin(f,telinga(s),5)
    for s in(-1,1):
        f=smin(f,elip((s*KAKI[0],KAKI[1],KAKI[2]),(7.8,8.2,7.6)),2)     # telapak depan
        f=smin(f,elip((s*12.5,10,-24),(6.5,7,6)),4)                     # kaki belakang
    ring=L(L(X,Z-(R+2.4))-4.1,Y-6.5)-1.7
    return smin(f,ring,2.5)
def rongga():
    f=badan(W)
    for s in(-1,1): f=np.minimum(f,np.maximum(telinga(s,1.7),EY-RE+.9-Y))  # telinga berongga: tempat foil sentuh
    return f
def muter(m,s): # koordinat lokal telinga -> dunia
    return m.rotate([0,TILT,0]).translate([EP[0],0,EP[1]]) if s>0 else m.rotate([0,TILT,0]).translate([EP[0],0,EP[1]]).mirror([1,0,0])
def tri2(o): return CS.hull(CS.circle(1.6,Q).translate([-4.3,1.2])+CS.circle(1.6,Q).translate([4.2,1.2])+CS.circle(1.2,Q).translate([.8,8.6])).offset(o,quality=Q)
YE=EY-1.6-RE               # muka depan telinga
def bantalan(o): # satu telapak: 1 bantalan besar + 3 jari, (x,z)
    B=[CS.circle(1,Q).scale([3.1+o,2.35+o]).translate([0,-1.7])]
    for a,r in((-38,1.15),(0,1.25),(38,1.15)): B.append(CS.circle(1,Q).scale([r+o,r*1.2+o]).translate([4.3*np.sin(np.radians(a)),-1.5+4.3*np.cos(np.radians(a))]))
    return B
YK=KAKI[1]-8.2                 # ujung depan telapak
def belang(o): # dilihat dari atas (x,y)
    return union([CS.hull(CS.circle(r+o,Q).translate([x,y0])+CS.circle(r*.7+o,Q).translate([x*.8,y1])).extrude(30).translate([0,0,12]) for x,y0,y1,r in((-5,-9.5,-4.4,1.15),(0,-10.5,-4,1.3),(5,-9.5,-4.4,1.15))])
def aksen(o,dy):
    """warna kedua: isi telinga, bantalan kaki, belang dahi. o>0 = kantong, 0 = sisipan"""
    A={}
    for s,n in((-1,'kiri'),(1,'kanan')):
        A['telinga_'+n]=muter(slab_y(tri2(o),YE-3,4.1),s)
        A['kaki_'+n]=union([slab_y(c.translate([s*KAKI[0],KAKI[2]+.4]),YK-3,3+1.75+(.1 if dy else 0)) for c in bantalan(o)])
    A['belang']=belang(o)-solid(badan(.8 if dy else .7))
    return A
def bangun():
    luar=solid(kulit()).simplify(.01).trim_by_plane([0,0,1],ALAS); dalam=solid(rongga()).simplify(.01)
    tebal=solid(kulit()-.35).simplify(.01); tipis=solid(kulit()+1.1).simplify(.01)
    AK={k:m*tebal for k,m in aksen(0,0).items()}                          # sisipan menonjol 0,35 mm
    cut=[*aksen(CLR,1).values()]
    cut.append(cy(RV+1.7,1.02,0,YM-.01,LZ,RV)+cy(RV,8,0,YM-2,LZ))             # jendela, bibir tipis
    cut.append(slab_y((CS.circle(19.3,96)+CS.square([23.6,12.2]).translate([-11.8,-27.1])).translate([0,LZ]),YP-.2,10)*tipis+cy(18.1,3,0,YP-2.05,LZ))
    for z in(9.0,-9.3): # lubang colokan USB-C: charge (atas), program (bawah)
        cut.append(M.hull(union([M.cylinder(20,2.2,2.2,Q).rotate([0,-90,0]).translate([-17.3,-6.4+dy,z+dz]) for dy in(-1.4,1.4) for dz in(-4.1,4.1)])))
    cut.append(box(-3.6,3.6,9.5,11.4,-30,-20)+box(-5.6,5.6,7.8,13.2,-32,-25.0)) # saklar di bawah
    cut.append(grille('y',0,0,18,14))
    cut.append(M.cylinder(16,.8,.8,Q).rotate([0,90,0]).translate([18,-4.4,-7.6]))   # lubang mic, sisi kanan
    cuts=union(cut); padat=luar-dalam-cuts
    TL=2.4; YS=0.0
    def cincin(o,y0,y1): return M.cylinder(y1-y0,R-o,R-o,144).rotate([-90,0,0]).translate([0,y0,0])
    lidah=(cincin(.8+CLR,YS-TL,YS+1.2)-cincin(W+.05,YS-TL-1,YS+2))*solid(badan(.8+CLR)); alur=cincin(.8,YS-TL-.3,YS+.01)
    for s in(-1,1): lidah=lidah-muter(box(-9.5,9.5,-6,6,-12,9),s)
    lidah=lidah-cuts
    ben=[(np.cos(q),np.sin(q),q) for q in np.radians([90,-8,188,-48,228])]
    def benjol(r,ry,rz,o): return union([ell(r,ry,rz,0,0,0).rotate([0,90-np.degrees(q),0]).translate([c*(R-o),YS-1.3,t*(R-o)]) for c,t,q in ben])
    bump=benjol(1.5,.65,.35,.8+CLR); bumpc=benjol(1.8,.85,.5,.8)
    zb=-R; yb=-3.0; bagian=solid(badan(W+.2)); isi=solid(badan(W-.3))
    kunci=box(-9.5,9.5,-6.2,.5,zb,-21.6)*bagian+box(-9.5,9.5,0,5,zb,-21.6)*isi
    pil=union([cz(.85,12,s*5.5,yb,zb-1) for s in(-1,1)]); kep=union([cz(1.2,14,s*5.5,yb,zb-8)+cz(2.2,8,s*5.5,yb,zb-7.4) for s in(-1,1)])
    dudukan=((cy(11.4,9,0,20.4,0)-cy(10.3,20,0,10,0))+(box(-5.8,5.8,7.3,13.6,zb,-19.2)-box(-4.5,4.5,8.3,12.6,-22.6,-10)))*isi-cuts
    rusuk=(box(12.3,30,-8.5,-4,15.9,17.7)+box(7.7,30,-8.5,-4,-18.3,-16.2))*isi   # menahan dorongan colokan USB
    P={'depan':padat.trim_by_plane([0,-1,0],-YS)-alur-bumpc-kep+(rusuk-cuts),
       'belakang':padat.trim_by_plane([0,1,0],YS)+lidah+bump+(kunci-pil)+dudukan}
    def bersih(m): # buang serpihan < 0,5 mm3
        d=m.decompose(); return union([c for c in d if c.volume()>.5]) if len(d)>1 else m
    return {k:bersih(m) for k,m in P.items()},AK
def wajah():
    """contoh tampilan LCD, hanya untuk gambar"""
    def lap(cs,i): return slab_y(cs.translate([0,LZ]),YP-1.9-.06*i,.06)
    c=lambda r,x,z,sx=1,sz=1:CS.circle(1,96).scale([r*sx,r*sz]).translate([x,z])
    def garis(p,w): return CS.batch_boolean([CS.hull(CS.circle(w,16).translate(p[i])+CS.circle(w,16).translate(p[i+1])) for i in range(len(p)-1)],__import__('manifold3d').OpType.Add)
    F={}; put=ku=ab=hi=CS(); 
    for s in(-1,1):
        x,z=s*7.3,1.9; put+=c(4.75,x,z,1,1.08); ku+=c(4.4,x,z,1,1.08); ab+=c(3.75,x,z,1,1.1); hi+=c(3.25,x,z-.1,1,1.12)
    F['f_putih']=lap(put,1); F['f_kuning']=lap(ku,2); F['f_abu']=lap(ab,3); F['f_hitam']=lap(hi,4)
    F['f_kilau']=lap(sum((c(1.35,s*7.3-1.6,3.9,1,1.15)+c(.65,s*7.3+.9,.3) for s in(-1,1)),CS()),5)
    F['f_hidung']=lap(CS.hull(c(.7,-1.1,-3.3)+c(.7,1.1,-3.3)+c(.55,0,-4.5)),1)
    m=CS()
    for s in(-1,1):
        t=np.radians(np.linspace(180,350,14)); m+=garis([(s*2.0+ s*0+2.0*np.cos(q)*1,-5.6+1.9*np.sin(q)) for q in (t if s>0 else np.radians(np.linspace(190,360,14)))],.24)
        for z0,z1 in((-3.2,-2.2),(-4.7,-4.8),(-6.2,-7.3)): m+=garis([(s*9.6,z0),(s*14.2,z1)],.15)
    m+=garis([(0,-4.6),(0,-5.7)],.24)
    F['f_garis']=lap(m,1); F['f_pipi']=lap(sum((c(1.5,s*10.2,-3.9,1.15,.62) for s in(-1,1)),CS()),0)
    return F
def orient(m,rx,ry=0):
    m=m.rotate([rx,0,0]).rotate([0,ry,0]); q=m.bounding_box(); return m.translate([-(q[0]+q[3])/2,-(q[1]+q[4])/2,-q[2]])
if __name__=='__main__':
    for d in(DST,RA): os.makedirs(d,exist_ok=True)
    P,AK=bangun(); KP=KA.muat(); K={k:KA.selubung(v,k) for k,v in KP.items()}; rep=[]
    for n,m in{**P,**AK}.items():
        p=[c for c in m.decompose() if c.volume()>.3]; mau=4 if 'kaki' in n else 3 if n=='belang' else 1
        if len(p)!=mau: rep.append(f'{n}: {len(p)} bagian (harus {mau}) {[round(c.volume(),1) for c in p]}')
    S=list({**P,**AK,**{'k_'+k:v for k,v in K.items()}}.items())
    for i,(n,m) in enumerate(S):
        for n2,m2 in S[:i]:
            v=m*m2
            if v.volume()>.05: rep.append(f'TABRAKAN {n} x {n2} {v.volume():.2f} mm3 di {[round(q,1) for q in v.bounding_box()]}')
    mesh(orient(P['depan'],-90)).export(DST+'/depan.stl'); mesh(orient(P['belakang'],90)).export(DST+'/belakang.stl')
    for n,m in AK.items(): mesh(orient(m,0 if n=='belang' else -90)).export(f'{DST}/aksen_{n}.stl')
    for n,m in{**P,**{'a_'+k:v for k,v in AK.items()},**wajah()}.items(): mesh(m).export(f'{RA}/{n}.stl')
    warna={}
    for k,v in KP.items():
        for i,(w,m) in enumerate(v): n=f'k_{k}_{i}'; (mesh(m) if isinstance(m,M) else m).export(f'{RA}/{n}.stl'); warna[n]=KA.WARNA[w]
    json.dump(warna,open(RA+'/warna.json','w'))
    for fn in os.listdir(DST):
        q=trimesh.load(f'{DST}/{fn}')
        if not(q.is_watertight and q.is_winding_consistent): rep.append('STL RUSAK '+fn)
    al=P['depan']+P['belakang']; q=al.bounding_box(); print('ukuran luar L x T x H:',*[round(q[i+3]-q[i],1) for i in range(3)],'| bola diameter',2*R)
    print('gram PLA:',{n:round(m.volume()*1.24e-3,1) for n,m in P.items()},'aksen',round(sum(m.volume() for m in AK.values())*1.24e-3,2))
    kontak=al.slice(ALAS+.05).bounds(); G_=dict(lcd=8.4,tp4056=1.7,esp32c3=3,mic=1,pam=2,saklar=1,baterai=13,speaker=4,getar=.6,ttpL=.7,ttpR=.7) # gram
    w=[(m,m.volume()*1.24e-3) for m in P.values()]+[(K[k],g) for k,g in G_.items()]
    cg=sum(np.array(mesh(m).center_mass)*g for m,g in w)/sum(g for _,g in w)   # berdiri: titik berat harus di dalam alas
    print('berat +-',round(sum(g for _,g in w)),'g | titik berat',cg.round(1),'alas x',round(kontak[0],1),round(kontak[2],1),'y',round(-kontak[3],1),round(-kontak[1],1),'atau',round(kontak[1],1),round(kontak[3],1))
    print('\n'.join(rep) or 'OK: tanpa tabrakan, semua STL rapat')
