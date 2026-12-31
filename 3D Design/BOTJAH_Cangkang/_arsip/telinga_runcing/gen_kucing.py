"""BOTJAH BOLA - badan bola polos, telinga snap-fit bisa diganti, 4 kaki, alas TPU, LCD bulat GC9A01 1,28". Satuan mm.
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
G=[np.arange(a,e,H) for a,e in((-31,31),(-19,31),(-36,31))]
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
KX,KY,KR=12.6,10.0,5.8     # kaki: posisi x, y, radius
def kaki(sx,sy): # tabung tegak dengan tepi bawah membulat
    q=L(X-sx*KX,Y-sy*KY)-(KR-1.4+.35*np.clip((-26-Z)/7,0,1)); w=np.maximum(ALAS+1.4-Z,Z+17); return L(np.maximum(q,0),np.maximum(w,0))+np.minimum(np.maximum(q,w),0)-1.4
GANT=(0,8.2,24.0)          # palang gantungan, tenggelam di puncak belakang
def lubang_gantung(o=0): return elip(GANT,(5.6,6.4,5.2))-o
def solid(f):
    f=np.broadcast_to(f,[len(g) for g in G]); v,t,_,_=marching_cubes(f.astype(np.float32),0,spacing=(H,)*3,gradient_direction='ascent')
    v=v+[g[0] for g in G]; m=M(Mesh(v.astype(np.float32),t.astype(np.uint32)))
    assert m.status().name=='NoError',m.status(); return m if m.volume()>0 else M(Mesh(v.astype(np.float32),t[:,::-1].astype(np.uint32)))
def kulit():
    f=badan()
    for a in(-1,1):
        for c in(-1,1): f=smin(f,kaki(a,c),3)
    for a in(-1,1): # lekuk jari di kaki depan
        for u in(-2.1,2.1): y=-KY-np.sqrt(KR**2-u*u)-.1; f=np.maximum(f,-kapsul((a*KX+u,y,ALAS-1),(a*KX+u,y,ALAS+3.6),.9,.7))
    h=lubang_gantung(); k=1.6; g=-h; e=np.maximum(k-abs(f-g),0)/k; return np.maximum(f,g)+e*e*k/4
def rongga(): return np.maximum(badan(W),-lubang_gantung(1.6))
# ---------- telinga snap-fit. Koordinat lokal: u=x menyamping, y=depan(-)/belakang(+), v=z keluar dari badan ----------
TH,TILT,EY=35,27,-6.0
EP=np.array([np.sqrt((R)**2-EY**2)*np.sin(np.radians(TH)),EY,np.sqrt(R**2-EY**2)*np.cos(np.radians(TH))])
def pasang(m,s): m=m.rotate([0,TILT,0]).translate(list(EP)); return m if s>0 else m.mirror([1,0,0])
YB=2.5                      # punggung telinga rata: rebah di meja cetak, serat sejajar kait
SETS=['kucing','beruang','kelinci']
def daun(jenis,k=1.,tebal=5.2,dv=0):
    """bentuk telinga; k = skala untuk sisipan pink"""
    t=np.linspace(0,np.pi,25); P=[]
    H_={'kucing':19,'beruang':14.5,'kelinci':33}[jenis]
    for q in np.linspace(0,1,34):
        if jenis=='kucing': w=9.6*(1-q)**.92*(1+.16*np.sin(np.pi*q))+.55; m=1.6*q**1.3    # runcing, sisi sedikit cembung, ujung condong keluar
        elif jenis=='beruang': w=9.4*np.sqrt(max(1e-3,1-(max(0,q-.38)/.62)**2)); m=0
        else: w=(6.4+1.6*np.sin(np.pi*min(1,q*1.15)))*np.sqrt(max(1e-3,1-max(0,(q-.72)/.28)**2)); m=1.5*q
        h=max(.9,tebal*(w/9.6)**.55 if jenis!='kelinci' else tebal*np.sqrt(w/9))
        P.append(np.c_[m+w*k*np.cos(t),YB-.7-h*np.sin(t)*(1 if k==1 else 0)-0*t,np.full(25,q*H_*k+dv)]); P.append(np.c_[[m-(w*k-.7*(w>1)),m+(w*k-.7*(w>1))],[YB,YB],[q*H_*k+dv]*2])
    return M.hull_points(np.vstack(P)) if jenis!='kelinci' else union([M.hull_points(np.vstack(P[a:a+4])) for a in range(0,len(P)-2,2)])
def profil(jenis,o=0): # bidang (u,v) bagian pink
    if jenis=='kucing':
        t=np.linspace(0,1,24); w=5.7*(1-t)**.92*(1+.16*np.sin(np.pi*t))+.35; m=1.6*(.05+.8*t)**1.3; v=.3+14*t; pt=np.r_[[[-6,-4],[6,-4]][:1],np.c_[m-w,v],np.c_[m+w,v][::-1],[[6,-4]]]
    elif jenis=='beruang': a=np.linspace(0,2*np.pi,48,endpoint=False); pt=np.r_[np.c_[5.6*np.cos(a),5.6+5.4*np.sin(a)],[[-5.4,-4],[5.4,-4]]]
    else: a=np.linspace(0,2*np.pi,48,endpoint=False); pt=np.r_[np.c_[.9+4.3*np.cos(a),15+13*np.sin(a)],[[-4.3,-4],[4.3,-4]]]
    return CS.hull_points(pt).offset(o,quality=Q)
def telinga(jenis):
    """-> (telinga, sisipan pink) di koordinat lokal, kait menghadap ke -v"""
    w0,h0={'kucing':(10.15,5.36),'beruang':(9.4,5.14),'kelinci':(6.4,4.39)}[jenis]; t=np.linspace(0,np.pi,40)
    d=daun(jenis)+M.hull_points(np.vstack([np.vstack([np.c_[w0*np.cos(t),YB-.7-h0*np.sin(t),np.full(40,v)],[[-w0+.7,YB,v],[w0-.7,YB,v]]]) for v in(-4,.3)]))
    y=lambda cs,a,b: slab_y(cs,a,b-a)
    # permukaan pink sejajar kulit depan telinga: potong tipis mengikuti lengkung
    maju=d.translate([0,1.5,0])                        # kulit telinga digeser 1,5 mm ke belakang
    kant=(y(profil(jenis,CLR),-9,YB)-maju)*d; pink=(y(profil(jenis),-9,YB)-maju)*d.translate([0,.0,0])
    # lidah tengah diam (menahan beban) + 2 kait lentur; akar kait naik ke v=5,5 di balik sisipan pink supaya lentur, bukan patah
    celah=union([box(*sorted((a*p,a*q)),-9,YB+1,-9,5.5) for a in(-1,1) for p,q in((1.45,2.1),(3.4,4.05))])
    kait=box(-3.4,3.4,-1.7,YB-.5,-6,1)
    gigi=union([M.hull(box(*sorted((a*3.0,a*4.0)),-1.7,YB-.5,-2.2,-1.0)+box(*sorted((a*2.9,a*3.15)),-1.7,YB-.5,-3.5,-1.0)) for a in(-1,1)])
    return d-kant-celah,pink-box(-3.6,3.6,-1.9,YB,-6,1.2),kait,gigi,celah
SLOT=box(-3.6,3.6,-1.9,YB-.3,-9,6)
def alas_kaki(sx,sy): # TPU, atau tempel karet bulat 8 mm
    x,y=sx*KX,sy*KY; return cz(4.0,2.0,x,y,ALAS-1.0)+M.hull(cz(4.0,.1,x,y,ALAS-1.0)+cz(3.2,.1,x,y,ALAS-1.5))+cz(1.75,3.2,x,y,ALAS+.9)
def bangun():
    luar=solid(kulit()).simplify(.01).trim_by_plane([0,0,1],ALAS); dalam=solid(rongga()).simplify(.01); tipis=solid(kulit()+1.1).simplify(.01)
    cut=[cy(RV+1.7,1.02,0,YM-.01,LZ,RV)+cy(RV,8,0,YM-2,LZ)]                  # jendela, bibir tipis
    cut.append(slab_y((CS.circle(19.3,96)+CS.square([23.6,12.2]).translate([-11.8,-27.1])).translate([0,LZ]),YP-.2,10)*tipis+cy(18.1,3,0,YP-2.05,LZ))
    for z in(9.0,-9.3): # lubang colokan USB-C: charge (atas), program (bawah)
        cut.append(M.hull(union([M.cylinder(20,2.2,2.2,Q).rotate([0,-90,0]).translate([-17.3,-6.4+dy,z+dz]) for dy in(-1.4,1.4) for dz in(-4.1,4.1)])))
    cut.append(box(-3.6,3.6,9.5,11.4,-30,-20)+box(-5.6,5.6,7.8,13.2,-32,-25.0)) # saklar di bawah
    cut.append(grille('y',0,0,18,14))
    cut.append(M.cylinder(16,.8,.8,Q).rotate([0,90,0]).translate([18,-4.4,-7.6]))   # lubang mic, sisi kanan
    for s in(-1,1):
        cut.append(pasang(SLOT,s))
        for c in(-1,1): cut.append(cz(4.15,1.1,s*KX,c*KY,ALAS-.05)+cz(1.7,4.4,s*KX,c*KY,ALAS))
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
    rusuk=(box(12.3,30,-8.5,-4,15.9,17.7)+box(7.7,30,-8.5,-4,-18.3,-16.2))*isi-pasang(box(-4.6,4.6,-2.6,YB+.6,-9,0),1)
    palang=(M.cylinder(14,1.7,1.7,Q).rotate([0,90,0]).translate([-7,GANT[1],GANT[2]]))*luar.translate([0,0,0])+(M.cylinder(14,1.7,1.7,Q).rotate([0,90,0]).translate([-7,GANT[1],GANT[2]]))*solid(badan(.2))
    P={'depan':padat.trim_by_plane([0,-1,0],-YS)-alur-bumpc-kep+(rusuk-cuts),
       'belakang':padat.trim_by_plane([0,1,0],YS)+lidah+bump+(kunci-pil)+dudukan+palang}
    def bersih(m): # buang serpihan < 0,5 mm3
        d=m.decompose(); return union([c for c in d if c.volume()>.5]) if len(d)>1 else m
    P={k:bersih(m) for k,m in P.items()}
    kulit_t=solid(badan(-.06)); dlm=solid(badan(W+.12)); T={}
    for j in SETS:
        d,pink,kait,gigi,celah=telinga(j)
        for s,n in((-1,'kiri'),(1,'kanan')):
            e=pasang(d,s)-kulit_t+pasang(kait-celah,s)-pasang(box(-9,9,-9,9,-12,-3.5),s)+pasang(gigi,s)*dlm
            T[j,n]=(bersih(e),bersih(pasang(pink,s)-kulit_t))
    return P,T,{f'{"depan" if c<0 else "belakang"}_{"kiri" if a<0 else "kanan"}':alas_kaki(a,c) for a in(-1,1) for c in(-1,1)}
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
    P,T,AL=bangun(); KP=KA.muat(); K={k:KA.selubung(v,k) for k,v in KP.items()}; rep=[]
    def tabrak(A,B,batas=.05):
        for n,m in A.items():
            for n2,m2 in B.items():
                if n!=n2:
                    v=m*m2
                    if v.volume()>batas: rep.append(f'TABRAKAN {n} x {n2} {v.volume():.2f} mm3 di {[round(q,1) for q in v.bounding_box()]}')
    KK={'k_'+k:v for k,v in K.items()}; L_=list(KK.items())
    tabrak({'depan':P['depan']},{'belakang':P['belakang']}); tabrak(P,KK)
    for i,(n,m) in enumerate(L_): tabrak({n:m},dict(L_[:i]))
    TT={f'telinga_{j}_{n}{x}':m for (j,n),q in T.items() for x,m in zip(('','_pink'),q)}
    for n,m in{**P,**TT}.items():
        p=[c for c in m.decompose() if c.volume()>.3]
        if len(p)!=1: rep.append(f'{n}: {len(p)} bagian {[round(c.volume(),1) for c in p]}')
    tabrak(TT,{**P,**KK}); tabrak({f'alas_{k}':v for k,v in AL.items()},P,2.0)   # tangkai TPU sengaja sesak 0,05 mm
    for (j,n),(e,pk) in T.items(): tabrak({f'{j}_{n}':e},{'pink':pk})
    # snap-fit: telinga ditarik 0,8 mm keluar harus tertahan gigi, dan lolos saat kait dijepit
    a=np.radians(TILT); arah=[np.sin(a),0,np.cos(a)]
    tahan=(T['kucing','kanan'][0].translate([.8*q for q in arah])*P['depan']).volume(); print('kait menahan (mm3 bila ditarik 0,8 mm):',round(tahan,2))
    if tahan<.5: rep.append('KAIT TIDAK MENAHAN')
    for fn in os.listdir(DST): os.remove(f'{DST}/{fn}')
    mesh(orient(P['depan'],-90)).export(DST+'/depan.stl'); mesh(orient(P['belakang'],90)).export(DST+'/belakang.stl')
    for (j,n),(e,pk) in T.items():
        s=1 if n=='kanan' else -1
        for m,x in((e,''),(pk,'_pink')): mesh(orient(m.rotate([0,-TILT*s,0]),-90)).export(f'{DST}/telinga_{j}_{n}{x}.stl')
    mesh(orient(AL['depan_kiri'],0)).export(DST+'/alas_kaki_TPU_x4.stl')
    for fn in os.listdir(RA): os.remove(f'{RA}/{fn}')
    for n,m in{**P,**TT,**{'alas_'+k:v for k,v in AL.items()}}.items(): mesh(m).export(f'{RA}/{n}.stl')
    warna={}
    for k,v in KP.items():
        for i,(w,m) in enumerate(v): n=f'k_{k}_{i}'; (mesh(m) if isinstance(m,M) else m).export(f'{RA}/{n}.stl'); warna[n]=KA.WARNA[w]
    json.dump(warna,open(RA+'/warna.json','w'))
    for fn in os.listdir(DST):
        q=trimesh.load(f'{DST}/{fn}')
        if not(q.is_watertight and q.is_winding_consistent): rep.append('STL RUSAK '+fn)
    al=P['depan']+P['belakang']; q=(al+T['kucing','kiri'][0]+T['kucing','kanan'][0]+union(AL.values())).bounding_box(); print('ukuran luar L x T x H:',*[round(q[i+3]-q[i],1) for i in range(3)],'| bola diameter',2*R)
    g=lambda m:round(m.volume()*1.24e-3,1); print('gram PLA:',{n:g(m) for n,m in P.items()},{j:round(2*g(T[j,'kiri'][0]),1) for j in SETS})
    G_=dict(lcd=8.4,tp4056=1.7,esp32c3=3,mic=1,pam=2,saklar=1,baterai=13,speaker=4,getar=.6,ttpL=.7,ttpR=.7) # gram
    w=[(m,m.volume()*1.24e-3) for m in[*P.values(),T['kucing','kiri'][0],T['kucing','kanan'][0]]]+[(K[k],v) for k,v in G_.items()]
    cg=sum(np.array(mesh(m).center_mass)*v for m,v in w)/sum(v for _,v in w); tinggi=cg[2]-ALAS+1.5
    print('berat +-',round(sum(v for _,v in w)),'g | titik berat',cg.round(1),'| sudut guling samping',round(np.degrees(np.arctan((KX+3.2-abs(cg[0]))/tinggi))),'depan/belakang',round(np.degrees(np.arctan((KY+3.2-abs(cg[1]))/tinggi))),'derajat')
    print('\n'.join(rep) or 'OK: tanpa tabrakan, semua STL rapat')
