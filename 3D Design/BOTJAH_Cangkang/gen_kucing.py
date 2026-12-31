"""BOTJAH BOLA - badan bola polos, telinga dan ekor snap-fit bisa diganti, 4 kaki, alas TPU, LCD bulat GC9A01 1,28". Satuan mm.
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
ALAS=-31.2                             # bidang lantai
# ---------- fungsi jarak (SDF) ----------
G=[np.arange(a,e,H) for a,e in((-31,31),(-21,31),(-38,31))]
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
KX,KR=12.6,5.8             # kaki: posisi x, radius
KY={-1:-10.0,1:10.0}; MIR=0  # posisi y kaki depan/belakang, kemiringan badan (derajat)
BADAN={'tegak':(0,{-1:-10.0,1:10.0}),'miring':(12,{-1:-13.2,1:10.0})}   # miring: seluruh bola mendongak, kaki dan lantai tetap tegak
def ke_bola(m): return m.rotate([MIR,0,0])   # koordinat lantai -> koordinat bola
def kaki(sx,sy): # tabung tegak dengan tepi bawah membulat
    q=L(X-sx*KX,Y-KY[sy])-(KR-1.4+.35*np.clip((-26-Z)/7,0,1)); w=np.maximum(ALAS+1.4-Z,Z+17); return L(np.maximum(q,0),np.maximum(w,0))+np.minimum(np.maximum(q,w),0)-1.4
GANT=(0,8.2,24.0)          # palang gantungan, tenggelam di puncak belakang
def lubang_gantung(o=0): return elip(GANT,(5.6,6.4,5.2))-o
def solid(f):
    f=np.pad(np.broadcast_to(f,[len(g) for g in G]),1,constant_values=1.); v,t,_,_=marching_cubes(f.astype(np.float32),0,spacing=(H,)*3,gradient_direction='ascent')
    v=v+[g[0]-H for g in G]; m=M(Mesh(v.astype(np.float32),t.astype(np.uint32)))
    assert m.status().name=='NoError',m.status(); return m if m.volume()>0 else M(Mesh(v.astype(np.float32),t[:,::-1].astype(np.uint32)))
def kulit():
    global Y,Z
    f=badan(); y0,z0=Y,Z; c_,s_=np.cos(np.radians(MIR)),np.sin(np.radians(MIR)); Y,Z=c_*y0+s_*z0,c_*z0-s_*y0   # ke koordinat lantai
    for a in(-1,1):
        for c in(-1,1): f=smin(f,kaki(a,c),3)
    for a in(-1,1): # lekuk jari di kaki depan
        for u in(-2.1,2.1): y=KY[-1]-np.sqrt(KR**2-u*u)-.1; f=np.maximum(f,-kapsul((a*KX+u,y,ALAS-1),(a*KX+u,y,ALAS+3.6),.9,.7))
    Y,Z=y0,z0; h=lubang_gantung(); k=1.6; g=-h; e=np.maximum(k-abs(f-g),0)/k; return np.maximum(f,g)+e*e*k/4
def rongga(): return np.maximum(badan(W),-lubang_gantung(1.6))
# ---------- telinga + ekor, dipasang dengan klip snap-fit universal ----------
def grid(*b,h=.45): # ganti ruang hitung SDF
    global G,X,Y,Z,H
    H=h
    G=[np.arange(a,e,H) for a,e in b]; X,Y,Z=np.meshgrid(*G,indexing='ij',sparse=True)
G0=((-31,31),(-21,31),(-38,31))
def arah(p): p=np.array(p,float); return p/np.sqrt(p@p)
def bola(az,el,q): az,el=np.radians(az),np.radians(el); return q*np.array([np.sin(az)*np.cos(el),np.cos(az)*np.cos(el),np.sin(el)])
A_T=arah((np.sqrt(R*R-5.5**2)*np.sin(np.radians(33)),-5.5,np.sqrt(R*R-5.5**2)*np.cos(np.radians(33))))   # titik slot telinga kanan
# ekor: meliuk naik di punggung sambil menempel badan (azimut dari belakang ke kanan, elevasi, jarak dari kulit)
EKOR=[(-10,-40,1.6),(3,-36,1.),(16,-29.5,1.),(28,-19,1.),(37,-4,1.),(36,11,1.),(26,26,1.),(24,40,1.),(34,50,1.7)]; EKOR_R=[4.6,5.3,5.2,4.9,4.5,4.3,4.1,3.9,3.8]
A_E=arah(bola(3,-36,1)); U_E=tuple(bola(10,-33,1)-bola(-4,-38.5,1))      # titik slot ekor dan arah ekor di titik itu
def tancap(m,a,u): # lokal klip: x=u lebar, y tebal, z=keluar dari badan -> tegak lurus kulit di arah a
    v=np.array(a); u=np.array(u,float); u-=v*(u@v); u/=np.sqrt(u@u); w=np.cross(v,u); return m.transform(np.c_[u,w,v,v*R])
TK={'telinga_kanan':lambda m:tancap(m,A_T,(1,0,0)),'telinga_kiri':lambda m:tancap(m,A_T,(1,0,0)).mirror([1,0,0]),'ekor':lambda m:tancap(m,A_E,U_E)}
def klip(): # dicetak rebah: serat searah kait. Lidah tengah menahan beban, dua kait lentur di sisinya
    q=lambda x0,x1,y0,y1:CS.square([x1-x0,y1-y0]).translate([x0,y0])
    c=q(-3.4,3.4,2.9,4.4)+q(-1.6,1.6,-3.4,3)
    for a in(-1,1): c=c+q(*sorted((a*2.35,a*3.4)),-3.4,3)+CS.hull_points(np.array([(a*3.2,-2.42),(a*4.05,-2.47),(a*4.05,-2.67),(a*3.2,-3.4)]))
    return slab_y(c,-1.8,3.6)
SLOT=box(-3.6,3.6,-1.95,1.95,-7,3)
SOKET=box(-4.0,4.0,-1.95,1.95,-9,2.95)+box(-3.5,3.5,-1.9,1.9,2.5,4.5)
JALUR=box(-2.2,2.2,-4.15,-1.9,3.45,4.45)  # celah lakban tembaga: dari balik sisipan pink ke muka depan klip
BOS=box(-5.4,5.4,-3.6,3.6,-2.38,.5)     # penebalan rata di balik slot: tempat gigi klip mengait
TH,TILT,EY,RE=37,22,-5.5,3.6     # telinga: posisi, kemiringan, pusat y, radius pembulatan
EP=np.array([R*np.sin(np.radians(TH)),R*np.cos(np.radians(TH))]); YE=EY-1.6-RE
SETS=['klasik','mungil','lancip','beruang','kelinci']   # tiga pertama telinga kucing
def telinga(j): # kanan
    a=np.radians(TILT); x=X-EP[0]; z=Z-EP[1]; u,v=x*np.cos(a)-z*np.sin(a),x*np.sin(a)+z*np.cos(a)
    if j=='beruang': d=L(u,v-4.6)-5.2
    else: t=np.clip(v/23,0,1); d=L(u-1.5*t,v-23*t)-(3.0+1.2*np.sin(np.pi*t))
    w=abs(Y-EY)-1.6; return L(np.maximum(d,0),np.maximum(w,0))+np.minimum(np.maximum(d,w),0)-RE
def profil(j,o): # isi pink, (u,v)
    c=lambda r,x,y:CS.circle(r,Q).translate([x,y])
    p={'beruang':[(4.9,0,5.4)],'kelinci':[(2.4,.2,4.5),(3.1,.9,13),(2.2,1.4,22.5)]}[j]
    return CS.batch_hull([c(*q) for q in p]).offset(o,quality=Q)
def muter(m): return m.rotate([0,TILT,0]).translate([EP[0],0,EP[1]])
# telinga kucing: tinggi, setengah lebar, kelancipan sisi, condong, radius ujung, posisi, kemiringan
KUCING={'klasik':(15.5,9.4,.80,.8,1.5,33,19),'mungil':(11.5,9.4,.62,.5,2.0,35,24),'lancip':(19.5,9.2,.92,1.2,1.2,32,16)}
def telinga_kucing(j): # -> bentuk halus, prisma pink, dan tinggi permukaan cekungnya
    Ht,W0,p,c,rt,th,tl=KUCING[j]; T0=5.6; ey=-6.4; a=np.radians(tl); P=R*np.sin(np.radians(th)),R*np.cos(np.radians(th))
    grid((-2,40),(-19,8),(8,52),h=.36); x=X-P[0]; z=Z-P[1]; u,v,y=x*np.cos(a)-z*np.sin(a),x*np.sin(a)+z*np.cos(a),Y-ey
    def lebar(v,w0,e): q=np.clip(1-v/Ht,0,1.5); return w0*np.sqrt((q*q+2*e*q)/(1+2*e))   # sisi hampir lurus, ujung membulat tanpa tonjolan
    k=min(rt*Ht/W0**2,.42); ew=k/(1-2*k); w=lambda v:lebar(v,W0,ew); t=lambda v:lebar(v,T0,2.)
    ww,tt=np.maximum(w(v),.05),np.maximum(t(v),.05); uu=u-c*np.clip(v/Ht,0,1)**1.4
    k0=L(uu/ww,y/tt); k1=L(uu/ww**2,y/tt**2); f=np.maximum(k0*(k0-1)/np.maximum(k1,1e-6),v-Ht)
    e=menempel(f,3.2)
    q=np.r_[np.linspace(-3.5,Ht*.7,30),Ht*(.86-.16*np.linspace(1,0,14)[1:]**2)]; lb=.68*w(np.maximum(q,0)/.86); m=c*np.clip(q/Ht,0,1)**1.4
    cs=CS.hull_points(np.r_[np.c_[m-lb,q],np.c_[m+lb,q][::-1]]); letak=lambda M_:M_.rotate([0,tl,0]).translate([P[0],ey,P[1]])
    tepi=-t(v)*.74; lantai=np.minimum(tepi+1.7,-1.75-1.25*np.clip((9.5-v)/3,0,1)); lbv=.70*ww
    muka=tepi+.25+1.0*np.clip(1-(uu/lbv)**2,0,1)*np.clip((Ht*.84-v)/4,0,1); muka=np.minimum(muka,lantai-.7)
    bawah=solid(np.maximum(y-lantai,-badan(-.06))); isi=solid(np.maximum(np.maximum(y-lantai,muka-y),-badan(-.06)))
    cb=CS.hull_points(np.array([(-lb[0],-3),(lb[0],-3),(lb[0]*1.25,-14),(-lb[0]*1.25,-14)]))   # buang bibir tipis di bawah pink
    kantong=letak(slab_y((cs+cb).offset(CLR,quality=Q),-12,20))*bawah; return e-kantong,letak(slab_y(cs,-12,20))*isi*solid(np.maximum(f,-badan(-.06)))
def menempel(f,k): # bagian di luar badan, bertemu badan dengan lengkung halus, tepi minimal 0,5 mm
    b=badan(); g=smin(b,f,k); c=.6-(b-g); return solid(-smin(-g,-c,.9)).simplify(.01)-solid(badan(-.06))
FOIL={}    # celah lakban tembaga per telinga: (tersumbat mm3, menyentuh sisipan pink mm3)
TIPIS={}   # soket + dinding 0,7 mm yang keluar dari bentuk (mm3), harus ~0
def cek_dinding(nama,e,k): TIPIS[nama]=(TK[k](box(-4.7,4.7,-2.6,2.6,1.6,3.6)+box(-4.1,4.1,-2.5,2.5,3,5.1))-e).volume()
def buat_telinga():
    E={}
    for j in SETS:
        if j in KUCING: e,pk=telinga_kucing(j); cek_dinding(j,e,'telinga_kanan'); E[j]=(e-TK['telinga_kanan'](SOKET),pk-TK['telinga_kanan'](SOKET)); continue
        grid((-4,46),(-17,10),(8,64 if j=='kelinci' else 48),h=.36); e=menempel(telinga(j),4.5)
        cek_dinding(j,e-muter(slab_y(profil(j,CLR),YE-9,9+.9)),'telinga_kanan')
        e=e-muter(slab_y(profil(j,CLR),YE-9,9+.9))-TK['telinga_kanan'](SOKET); pk=muter(slab_y(profil(j,0),YE-.3,1.2))-TK['telinga_kanan'](SOKET)-solid(badan(-.06))
        E[j]=(e,pk)
    for j,(e,pk) in E.items():
        t=TK['telinga_kanan']; E[j]=(e-t(JALUR),pk); buntu=(t(box(-1.8,1.8,-4.1,-1.9,3.6,4.3))*E[j][0]).volume(); sampai=(t(box(-1.8,1.8,-4.15,-3.7,3.6,4.3))*pk).volume(); FOIL[j]=(round(buntu,2),round(sampai,2))
    grid(*G0); return E
def buat_ekor():
    from scipy.interpolate import CubicSpline
    p=np.array([bola(a,e,R+o) for a,e,o in EKOR]); t=np.r_[0,np.cumsum(np.sqrt((np.diff(p,axis=0)**2).sum(1)))]; q=np.linspace(0,t[-1],70); C=CubicSpline(t,p)(q); rq=np.interp(q,t,EKOR_R)
    grid(*zip(C.min(0)-7,C.max(0)+7),h=.36); f=kapsul(C[0],C[1],rq[0],rq[1])
    for i in range(1,69): f=np.minimum(f,kapsul(C[i],C[i+1],rq[i],rq[i+1]))
    e=menempel(f,1.2); cek_dinding('ekor',e,'ekor'); e=e-TK['ekor'](SOKET); grid(*G0); return e
def buat_ekor_bulat(j): # kelinci: pompom berbulu; beruang: tonjolan bulat pendek
    c=A_E*(R+(4.6 if j=='kelinci' else .6)); grid(*[(q-12,q+12) for q in c],h=.36); D=[X-c[0],Y-c[1],Z-c[2]]; l=np.maximum(L(*D),1e-6)
    if j=='kelinci':
        i=np.arange(70)+.5; ph=np.arccos(1-2*i/70); th=np.pi*(1+5**.5)*i; b=0
        for a in np.c_[np.cos(th)*np.sin(ph),np.sin(th)*np.sin(ph),np.cos(ph)]: b=np.maximum(b,np.exp(38*(sum(D[k]*a[k] for k in range(3))/l-1)))
        f=l-6.6-.75*b
    else:
        n=sum(D[k]*A_E[k] for k in range(3)); r=np.sqrt(np.maximum(l*l-n*n,0)); k0=L(r/7.6,n/7.4); f=k0*(k0-1)/np.maximum(L(r/7.6**2,n/7.4**2),1e-6)
    e=menempel(f,1.6); cek_dinding('ekor_'+j,e,'ekor'); e=e-TK['ekor'](SOKET); grid(*G0); return e
def alas_kaki(sx,sy): # TPU, atau tempel karet bulat 8 mm
    x,y=sx*KX,KY[sy]; return ke_bola(cz(4.0,2.0,x,y,ALAS-1.0)+M.hull(cz(4.0,.1,x,y,ALAS-1.0)+cz(3.2,.1,x,y,ALAS-1.5))+cz(1.75,3.2,x,y,ALAS+.9))
def bangun(bd):
    global MIR,KY
    MIR,KY=BADAN[bd]
    luar=solid(kulit()).simplify(.01).trim_by_plane([0,-np.sin(np.radians(MIR)),np.cos(np.radians(MIR))],ALAS); dalam=solid(rongga()).simplify(.01); tipis=solid(kulit()+1.1).simplify(.01)
    cut=[cy(RV+1.7,1.02,0,YM-.01,LZ,RV)+cy(RV,8,0,YM-2,LZ)]                  # jendela, bibir tipis
    cut.append(slab_y((CS.circle(19.3,96)+CS.square([23.6,12.2]).translate([-11.8,-27.1])).translate([0,LZ]),YP-.2,10)*tipis+cy(18.1,3,0,YP-2.05,LZ))
    # satu lubang USB-C (charge + program) pas seukuran soket, 9,6 x 3,8 mm, dan ceruk dalam untuk sudut papan ESP32
    usb=M.hull(union([M.cylinder(12,1.9,1.9,Q).rotate([0,-90,0]).translate([-20,-6.41,dz]) for dz in(-2.9,2.9)])); cut.append(usb)
    cut.append(box(-24.85,-20,-5.2,-3.6,-9.25,9.25))
    cut.append(box(-3.6,3.6,9.5,11.4,-30,-20)+box(-5.6,5.6,7.8,13.2,-32,-25.0)) # saklar di bawah
    cut.append(grille('y',0,0,18,14))
    cut.append(M.cylinder(16,.8,.8,Q).rotate([0,90,0]).translate([0,0,0]).rotate([0,-90,0]).translate([0,-4.4,21]))   # lubang mic, puncak depan
    for s in(-1,1):
        for c in(-1,1): cut.append(ke_bola(cz(4.15,1.1,s*KX,KY[c],ALAS-.05)+cz(1.7,4.4,s*KX,KY[c],ALAS)))
    cut+=[f(SLOT) for f in TK.values()]
    cuts=union(cut); padat=luar-dalam-cuts
    TL=2.4; YS=0.0
    def cincin(o,y0,y1): return M.cylinder(y1-y0,R-o,R-o,144).rotate([-90,0,0]).translate([0,y0,0])
    lidah=(cincin(.8+CLR,YS-TL,YS+1.2)-cincin(W+.05,YS-TL-1,YS+2))*solid(badan(.8+CLR))-cuts; alur=cincin(.8,YS-TL-.3,YS+.01)
    ben=[(np.cos(q),np.sin(q),q) for q in np.radians([90,-8,188,-42,222])]
    def benjol(r,ry,rz,o): return union([ell(r,ry,rz,0,0,0).rotate([0,90-np.degrees(q),0]).translate([c*(R-o),YS-1.3,t*(R-o)]) for c,t,q in ben])
    bump=benjol(1.5,.65,.35,.8+CLR); bumpc=benjol(1.8,.85,.5,.8)
    zb=-R; yb=-3.0; bagian=solid(badan(W+.2)); isi=solid(badan(W-.3))
    kunci=box(-9.5,9.5,-6.2,.5,zb,-21.6)*bagian+box(-9.5,9.5,0,5,zb,-21.6)*isi
    pil=union([cz(.85,12,s*5.5,yb,zb-1) for s in(-1,1)]); kep=union([cz(1.2,14,s*5.5,yb,zb-8)+cz(2.2,8,s*5.5,yb,zb-7.4) for s in(-1,1)])
    dudukan=((cy(11.4,9,0,20.4,0)-cy(10.3,20,0,10,0))+(box(-5.8,5.8,7.3,13.6,zb,-19.2)-box(-4.5,4.5,8.3,12.6,-22.6,-10)))*isi-cuts
    rusuk=box(15.85,30,-8.5,-4,-9.8,-7.9)*isi   # penahan dorongan colokan: ESP32 > TP4056 > rusuk
    palang=(M.cylinder(14,1.7,1.7,Q).rotate([0,90,0]).translate([-7,GANT[1],GANT[2]]))*luar.translate([0,0,0])+(M.cylinder(14,1.7,1.7,Q).rotate([0,90,0]).translate([-7,GANT[1],GANT[2]]))*solid(badan(.2))
    bos={k:(f(BOS)*isi)-cuts for k,f in TK.items()}
    P={'depan':padat.trim_by_plane([0,-1,0],-YS)-alur-bumpc-kep+(rusuk-cuts)+(bos['telinga_kiri']+bos['telinga_kanan']).trim_by_plane([0,-1,0],TL+.35),
       'belakang':padat.trim_by_plane([0,1,0],YS)+lidah+bump+(kunci-pil)+dudukan+palang+bos['ekor']}
    P={k:bersih(m) for k,m in P.items()}
    return P,{f'{"depan" if c<0 else "belakang"}_{"kiri" if a<0 else "kanan"}':alas_kaki(a,c) for a in(-1,1) for c in(-1,1)}
def bersih(m): # buang serpihan < 0,5 mm3
    d=m.decompose(); return union([c for c in d if c.volume()>.5]) if len(d)>1 else m
def aksesori(): # telinga, ekor, klip: sama untuk semua badan
    T={}
    for j,(e,pk) in buat_telinga().items(): T[j,'kanan']=(bersih(e),bersih(pk)); T[j,'kiri']=(bersih(e.mirror([1,0,0])),bersih(pk.mirror([1,0,0])))
    EK={'kucing':bersih(buat_ekor()),**{j:bersih(buat_ekor_bulat(j)) for j in('beruang','kelinci')}}
    global MIR,KY
    MIR,KY=BADAN['miring']; kaki_=solid(kulit()-.08); EK={j:bersih(m-kaki_) for j,m in EK.items()}   # pangkal kaki badan miring
    return T,{k:f(klip()) for k,f in TK.items()},EK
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
    BD={b:bangun(b) for b in BADAN}; T,KL,EK=aksesori(); KP=KA.muat(); K={k:KA.selubung(v,k) for k,v in KP.items()}; rep=[]
    def tabrak(A,B,batas=.05,ket=''):
        for n,m in A.items():
            for n2,m2 in B.items():
                if n!=n2:
                    v=m*m2
                    if v.volume()>batas: rep.append(f'TABRAKAN {ket}{n} x {n2} {v.volume():.2f} mm3 di {[round(q,1) for q in v.bounding_box()]}')
    KK={'k_'+k:v for k,v in K.items()}; L_=list(KK.items())
    for i,(n,m) in enumerate(L_): tabrak({n:m},dict(L_[:i]))
    TT={f'telinga_{j}_{n}{x}':m for (j,n),q in T.items() for x,m in zip(('','_pink'),q)}; TT.update({'ekor_'+j:m for j,m in EK.items()}); KLP={'klip_'+k:v for k,v in KL.items()}
    def satu(n,m):
        p=[c for c in m.decompose() if c.volume()>.3]
        if len(p)!=1: rep.append(f'{n}: {len(p)} bagian {[round(c.volume(),1) for c in p]}')
    for n,m in TT.items(): satu(n,m)
    tabrak(TT,KK); tabrak(KLP,{**KK,**TT})
    for (j,n),(e,pk) in T.items(): tabrak({f'{j}_{n}':e},{'pink':pk})
    print('dinding soket kurang dari 0,7 mm (mm3):',{k:round(v,2) for k,v in TIPIS.items()}); rep+=[f'DINDING TIPIS {k} {v:.2f}' for k,v in TIPIS.items() if v>.3]
    print('celah lakban tembaga (tersumbat, menyentuh pink):',FOIL); rep+=[f'CELAH LAKBAN BUNTU {k}' for k,(a,b) in FOIL.items() if a>.05 or b<.3]
    G_=dict(lcd=8.4,tp4056=1.7,esp32c3=3,mic=1,pam=2,saklar=1,baterai=13,speaker=4,getar=.6,ttpL=.7,ttpR=.7) # gram
    g=lambda m:round(m.volume()*1.24e-3,1)
    for b,(P,AL) in BD.items():
        MIR,KY=BADAN[b]; lantai=lambda m:m.rotate([-MIR,0,0]); alas={f'alas_{k}':v for k,v in AL.items()}
        for n,m in P.items(): satu(b+' '+n,m)
        tabrak({'depan':P['depan']},{'belakang':P['belakang']},ket=b+' '); tabrak(P,{**KK,**TT,**KLP},ket=b+' '); tabrak(alas,P,2.0,b+' ') ; tabrak(alas,TT,ket=b+' ')  # tangkai TPU sengaja sesak 0,05 mm
        for k,a in(('telinga_kanan',A_T),('ekor',A_E)): # klip ditarik 0,8 mm keluar harus tertahan dinding
            t=(KL[k].translate(list(.8*a))*(P['depan']+P['belakang'])).volume(); print(b,'klip',k,'menahan (mm3 bila ditarik 0,8 mm):',round(t,2))
            if t<.5: rep.append('KLIP TIDAK MENAHAN '+k)
        for j,m in EK.items():
            z=lantai(m).bounding_box()[2]-(ALAS-1.5); print(b,'ekor',j,'di atas lantai',round(z,1),'mm')
            if z<.8: rep.append(f'EKOR MENYENTUH LANTAI {b} {j}')
        q=lantai(P['depan']+P['belakang']+union(AL.values())+T[SETS[0],'kiri'][0]+T[SETS[0],'kanan'][0]+EK['kucing']).bounding_box(); print(b,'ukuran luar L x T x H:',*[round(q[i+3]-q[i],1) for i in range(3)],'gram',{n:g(m) for n,m in P.items()})
        w=[(m,m.volume()*1.24e-3) for m in[*P.values(),EK['kucing'],T[SETS[0],'kiri'][0],T[SETS[0],'kanan'][0]]]+[(K[k],v) for k,v in G_.items()]
        cg=sum(np.array(mesh(lantai(m)).center_mass)*v for m,v in w)/sum(v for _,v in w); tinggi=cg[2]-ALAS+1.5; sd=lambda d:round(np.degrees(np.arctan(d/tinggi)))
        print(b,'berat +-',round(sum(v for _,v in w)),'g | titik berat',cg.round(1),'| sudut guling samping',sd(KX+3.2-abs(cg[0])),'depan',sd(cg[1]-KY[-1]+3.2),'belakang',sd(KY[1]+3.2-cg[1]),'derajat')
    print('gram telinga',{j:round(2*g(T[j,'kiri'][0]),1) for j in SETS},'ekor',{j:g(m) for j,m in EK.items()})
    import cek_muat; rep+=cek_muat.periksa({b:P for b,(P,_) in BD.items()},K,solid(rongga()))
    for fn in os.listdir(DST): os.remove(f'{DST}/{fn}')
    for b,(P,AL) in BD.items(): mesh(orient(P['depan'],-90)).export(f'{DST}/badan_{b}_depan.stl'); mesh(orient(P['belakang'],90)).export(f'{DST}/badan_{b}_belakang.stl')
    for (j,n),(e,pk) in T.items():
        s=1 if n=='kanan' else -1
        for m,x in((e,''),(pk,'_pink')): mesh(orient(m.rotate([0,-TILT*s,0]),-90)).export(f'{DST}/telinga_{j}_{n}{x}.stl')
    for j,m in EK.items(): mesh(orient(m,90 if j=='kucing' else 90+36)).export(f'{DST}/ekor_{j}.stl')
    mesh(orient(klip(),-90)).export(DST+'/klip_x3.stl'); mesh(orient(BD['tegak'][1]['depan_kiri'],0)).export(DST+'/alas_kaki_TPU_x4.stl')
    for fn in os.listdir(RA): os.remove(f'{RA}/{fn}')
    for n,m in{**{f'{n}_{b}':m for b,(P,_) in BD.items() for n,m in P.items()},**TT,**KLP,**{f'alas_{k}_{b}':v for b,(_,AL) in BD.items() for k,v in AL.items()}}.items(): mesh(m).export(f'{RA}/{n}.stl')
    warna={}
    for k,v in KP.items():
        for i,(w,m) in enumerate(v): n=f'k_{k}_{i}'; (mesh(m) if isinstance(m,M) else m).export(f'{RA}/{n}.stl'); warna[n]=KA.WARNA[w]
    json.dump(warna,open(RA+'/warna.json','w'))
    for fn in os.listdir(DST):
        q=trimesh.load(f'{DST}/{fn}')
        if not(q.is_watertight and q.is_winding_consistent): rep.append('STL RUSAK '+fn)
    print('\n'.join(rep) or 'OK: tanpa tabrakan, semua STL rapat')
