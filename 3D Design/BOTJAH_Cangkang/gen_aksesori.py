"""Aksesori BOTJAH: satu bentuk untuk dicetak (STL_aksesori) dan untuk aplikasi (app/assets/mesh/aks_*.bin). Badan, klip, dan telinga tidak berubah.
  python gen_aksesori.py          (butuh paket yang sama dengan gen_kucing.py)
pita, bunga   : punggungnya dibentuk pas dengan SATU jenis telinga, dilem ke telinga cadangan, lalu telinganya yang diganti (snap-fit)
mahkota, topi : penjepit C di bawahnya ditekan ke palang gantungan di puncak belakang
rok           : cetak TPU, ditahan klip di lubang ekor; pita di punggungnya menggantikan ekor"""
import os,sys,struct,numpy as np,trimesh
from scipy.spatial import cKDTree
import gen_kucing as G
from gen_kucing import M,CS,Q,R,box,cz,union,mesh,L
OUT=os.path.dirname(os.path.abspath(__file__)); DST=OUT+'/STL_aksesori'; APP=OUT+'/../../app/assets/mesh'; rep=[]
def satuan(v): v=np.array(v,float); return v/np.sqrt(v@v)
def pasang(m,u,w,n,p): # sumbu lokal x,y,z -> u,w,n lalu geser ke p
    A=np.c_[satuan(u),satuan(w),satuan(n),p]; assert np.linalg.det(A[:,:3])>.99,np.linalg.det(A[:,:3]); return m.transform(A)
def lokal(f,*b,h=.3): G.grid(*b,h=h); m=G.solid(f()).simplify(.01); G.grid(*G.G0); return m
# ---------- pita dan bunga, lokal: x lebar, y atas, z keluar dari muka telinga ----------
def pita(k=1.):
    def f():
        X,Y,Z=G.X/k,G.Y/k,G.Z/k; a=abs(X); t=np.clip((a-1)/6.6,0,1)
        tinggi=1.5+2.9*np.sin(t*np.pi*.62)**1.2; tebal=1.5+1.1*np.sin(t*np.pi*.8)
        d=np.maximum(L(Y/tinggi,Z/tebal)-1,(a-7.9+.10*Y*Y)/2.6); sayap=d*1.5+.22*np.exp(-((abs(Y)-.9-.12*a)/.45)**2)*np.clip((6-a)/3,0,1)*(Z>0)
        simpul=(L(X/1.9,Y/2.1,Z/2.9)-1)*1.9; ekor=1e9
        for s in(-1,1):
            p,q=np.array([s*.6,-1.]),np.array([s*3.6,-6.6]); e=q-p; l=np.sqrt(e@e); e/=l; u=(X-p[0])*e[0]+(Y-p[1])*e[1]; v=(X-p[0])*-e[1]+(Y-p[1])*e[0]
            ekor=np.minimum(ekor,np.maximum(np.maximum(abs(v)-.9-.13*u,abs(Z+.3)-.85),np.maximum(-u,u-l+.9*(1-abs(v)/1.6))))
        return G.smin(G.smin(sayap,ekor,.7),simpul,.5)*k
    return lokal(f,(-9.5*k,9.5*k),(-8*k,6*k),(-4*k,4*k))
def bunga():
    def f():
        d=1e9
        for i in range(5):
            a=np.radians(90+72*i); d=G.smin(d,(L((G.X-3.3*np.cos(a))/2.75,(G.Y-3.3*np.sin(a))/2.75,(G.Z-.1)/1.75)-1)*1.75,.35) if i else (L((G.X-3.3*np.cos(a))/2.75,(G.Y-3.3*np.sin(a))/2.75,(G.Z-.1)/1.75)-1)*1.75
        return d
    return lokal(f,(-7.5,7.5),(-7.5,7.5),(-3,3)), M.sphere(2.05,64).scale([1,1,.8]).translate([0,0,1.3])
def di_telinga(j,E,besar): # titik tempel: pangkal telinga kanan, condong ke luar supaya tidak menutup layar
    x,z=(16.6,25.2) if j!='kelinci' else (16.2,26.2); e=union(list(E[j])); n=satuan((.30,-1,.22))
    y=(box(x-.4,x+.4,-40,0,z-.4,z+.4)*(e+LUAR)).bounding_box()[1]; return n,np.array([x,y,z])+n*besar   # tepat di muka telinga
def tempel(j,E,m,besar,miring):
    n,p=di_telinga(j,E,besar); a=np.radians(miring); u=np.array([np.cos(a),0,-np.sin(a)]); u=satuan(u-n*(u@n)); w=np.cross(n,u); return pasang(m,u,w,n,p)
# ---------- mahkota dan topi pesta, lokal: z keluar dari puncak, 0 di kulit badan ----------
NG=satuan(G.GANT); DP=np.sqrt(np.dot(G.GANT,G.GANT))-R     # palang, di bawah kulit (negatif)
def puncak(m): return pasang(m,(1,0,0),np.cross(NG,(1,0,0)),NG,NG*R)
def penjepit():
    c=CS.circle(3.05,64)-CS.circle(1.78,64)-CS.square([2.75,6]).translate([-1.375,-6]); c+=CS.square([3.4,3.6]).translate([-1.7,1.9])
    c-=CS.hull_points(np.array([(-2.3,-4),(2.3,-4),(0,-.9)]))   # mulut melebar supaya mudah ditekan
    return M.extrude(c,6.4).translate([0,0,-3.2]).rotate([90,0,0]).rotate([0,0,90]).translate([0,0,DP])
def alas(r): return cz(r,3.4,0,0,-1.9)
def mahkota():
    r0,r1,h,n=7.4,8.5,9.2,6; cin=M.cylinder(h+2,r0,r1,96).translate([0,0,-2])-M.cylinder(h+2.2,r0-1.5,r1-1.5,96).translate([0,0,-1.9])
    for i in range(n):
        v=CS.hull_points(np.array([(0,3.6),(-4.1,10.4),(4.1,10.4)])); cin-=M.extrude(v,12).rotate([90,0,0]).translate([0,0,0]).rotate([0,0,360/n*i])
    bola=union([M.sphere(1.25,32).translate([np.cos(q)*(r1-.75),np.sin(q)*(r1-.75),h-.1]) for q in np.radians(np.arange(n)*360/n)])
    return cin+bola+alas(r0-.4)
def topi():
    k=M.cylinder(17.5,7.6,1.1,96).translate([0,0,-1.5])+M.cylinder(1.5,8.3,8.0,96).translate([0,0,-1.4]); p=M.sphere(2.5,48).translate([0,0,17]); return k-p,p
# ---------- rok ----------
ZW=-16.2
def rok():
    G.grid((-35,35),(-28,36),(-27,-12),h=.42); X,Y,Z=G.X,G.Y,G.Z
    a=L(X,Y)-np.sqrt(R*R-ZW*ZW); b=G.YM-Y; h=np.maximum(5-abs(a-b),0)/5; d=np.maximum(a,b)+h*h*5/4          # jarak mendatar dari pinggang
    t=np.clip((ZW+.3-Z)/7.6,0,1); th=np.arctan2(X,-(Y-1)); g=1.0+5.2*t**.85+.9*t*np.cos(16*th)
    kain=np.maximum(abs(d-g)-.68,np.maximum(Z-(ZW+.6),-24.-Z+.35*np.cos(16*th)))
    pinggang=np.maximum(abs(G.badan()-.95)-.75,abs(Z-ZW)-1.35); f=G.smin(kain,pinggang,.8); m=G.solid(f).simplify(.015); G.grid(*G.G0)
    v=np.array(G.A_E); u=np.array([-1.,0,0]); u=satuan(u-v*(u@v)); w=np.cross(v,u)
    ue=satuan(np.array(G.U_E)-v*(np.array(G.U_E)@v)); simpul=pasang(M.sphere(1,64).scale([7.0,5.8,7.6]),ue,np.cross(v,ue),v,v*(R+.4))   # simpul membungkus soket klip
    pt=pasang(pita(1.45),u,w,v,v*(R+3.0))+simpul
    return m+pt
# ---------- keluaran ----------
def tulis(n,bag,tol=.09,crease=42): # [(solid, kelas warna)], format sama dengan buat_mesh_app.py
    TT,NN,CC=[],[],[]
    for m,k in bag:
        hi=mesh(m); lo=mesh(m.simplify(tol)); t=cKDTree(hi.vertices); tri=np.asarray(lo.triangles); fn=np.asarray(lo.face_normals); ok=lo.area_faces>1e-4; tri,fn=tri[ok],fn[ok]
        N=np.asarray(hi.vertex_normals)[t.query(tri.reshape(-1,3))[1]].reshape(-1,3,3).copy(); beda=(N*fn[:,None]).sum(-1)<np.cos(np.radians(crease)); N[beda]=np.repeat(fn[:,None],3,1)[beda]
        TT.append(tri); NN.append(N); CC.append(np.full(len(tri),k,np.uint8))
    tri,N,C=map(np.concatenate,(TT,NN,CC)); b=b'BJ1\0'+struct.pack('<I',len(tri))+np.clip(tri*100,-32767,32767).round().astype('<i2').tobytes()+(N*127).round().astype('i1').tobytes()+C.tobytes()
    open(f'{APP}/aks_{n}.bin','wb').write(b); print(n,len(tri),'segitiga',len(b)//1024,'KB')
def satu(n,m):
    p=sorted(m.decompose(),key=lambda c:-c.volume()); p=[c for c in p if c.volume()>max(.5,.02*p[0].volume())]; m=union(p)   # buang serpihan
    if len(p)!=1: rep.append(f'{n}: {len(p)} bagian {[round(c.volume(),1) for c in p]}')
    return m
def cetak(n,m,arah): # arah = sisi yang menghadap ke atas saat dicetak
    r=trimesh.geometry.align_vectors(satuan(arah),[0,0,1])[:3]; m=m.transform(r); q=m.bounding_box(); t=mesh(m.translate([-(q[0]+q[3])/2,-(q[1]+q[4])/2,-q[2]])); t.export(f'{DST}/{n}.stl')
    if not(t.is_watertight and t.is_winding_consistent): rep.append('STL RUSAK '+n)
    print(f'  {n}: {t.volume*1.24e-3:.1f} g, {" x ".join(f"{v:.0f}" for v in t.extents)} mm')
def tabrak(n,m,lain,batas=.05):
    for k,v in lain.items():
        x=m*v
        if x.volume()>batas: rep.append(f'TABRAKAN {n} x {k} {x.volume():.2f} mm3 {[round(q,1) for q in x.bounding_box()]}')
if __name__=='__main__':
    os.makedirs(DST,exist_ok=True); BD={}
    for b in G.BADAN: P,AL=G.bangun(b); BD[b]=union(list(P.values())); BD['alas_'+b]=union(list(AL.values()))
    G.MIR,G.KY=G.BADAN['tegak']; LUAR=G.solid(G.badan()).simplify(.01); E=G.buat_telinga(); BAD={k:v for k,v in BD.items()}
    layar=G.cy(G.RV+.3,40,0,-55,G.LZ); mic=M.cylinder(14,1.2,1.2,Q).translate([0,-4.4,22])
    SEMUA={f'telinga_{j}':union([e+p,(e+p).mirror([1,0,0])]) for j,(e,p) in E.items()}
    Pt=pita(); Bk,Bt=bunga()
    for j in G.SETS:
        pad=E[j][0]+E[j][1]+G.TK['telinga_kanan'](G.SOKET)*M.hull(E[j][0])+LUAR
        p=satu('pita_'+j,tempel(j,E,Pt,1.0,38)-pad); b=satu('bunga_'+j,tempel(j,E,Bk,.9,15)-pad); t=satu('bunga_tengah_'+j,tempel(j,E,Bt,.9,15)-pad); b=satu('bunga_'+j,b-t)
        for n,m in((f'pita_{j}',p),(f'bunga_{j}',b+t)): tabrak(n,m,{**BAD,'layar':layar,'mic':mic})
        n=di_telinga(j,E,0)[0]; cetak('pita_telinga_'+j,p,n); cetak('bunga_telinga_'+j,b,n)
        if j=='klasik': cetak('bunga_tengah',t,n)
        tulis('pita_'+j,[(p,3)]); tulis('bunga_'+j,[(b,3),(t,4)])
    J=puncak(penjepit()); palang=M.cylinder(14,1.7,1.7,Q).rotate([0,90,0]).translate([-7,G.GANT[1],G.GANT[2]])
    t,p=topi(); isi={'mahkota':[puncak(mahkota())-LUAR],'topi':[puncak(t)-LUAR,puncak(p)]}
    for n,bag in isi.items():
        bag[0]=satu(n,bag[0]+J); tabrak(n,union(bag),{**BAD,**SEMUA,'layar':layar,'mic':mic})
        print(n,'menahan bila ditarik 0,8 mm (mm3):',round((bag[0].translate(list(NG*.8))*palang).volume(),2)); cetak(n,bag[0],NG)
        tulis(n,[(m-LUAR,3+i) for i,m in enumerate(bag)])
    cetak('topi_pompom',isi['topi'][1]-isi['topi'][0],NG)
    r=rok(); r=r-LUAR-G.TK['ekor'](G.SOKET)
    for b in G.BADAN: G.MIR,G.KY=G.BADAN[b]; r=r-G.solid(G.kulit()-.25)
    G.MIR,G.KY=G.BADAN['tegak']; r=satu('rok',r); tabrak('rok',r,{**BAD,'layar':layar,'usb':box(-45,-24,-9.5,-3.4,-6,6)})
    dn=(G.TK['ekor'](box(-4.7,4.7,-2.6,2.6,1.6,5.1))-r-G.TK['ekor'](G.SOKET)-LUAR).volume(); print('dinding soket rok kurang dari 0,7 mm:',round(dn,2),'mm3')
    if dn>.3: rep.append('DINDING TIPIS rok')
    print('rok di atas lantai',round(r.bounding_box()[2]-(G.ALAS-1.5),1),'mm'); cetak('rok_TPU',r,(0,0,1)); tulis('rok',[(r+G.TK['ekor'](G.SOKET)*M.hull(r)-LUAR,5)],.16)
    print('\n'.join(rep) or 'OK: tanpa tabrakan, semua STL rapat')
