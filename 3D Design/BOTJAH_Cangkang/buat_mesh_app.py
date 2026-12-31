"""Mesh ringan untuk aplikasi (app/assets/mesh/*.bin) dari bentuk cetak yang sama. python buat_mesh_app.py
Isi file: 'BJ1', jumlah segitiga uint32, lalu per sudut 3 x int16 posisi (mm*100), per sudut 3 x int8 normal, per segitiga uint8 warna (0 badan, 1 pink, 2 bingkai layar)."""
import os,sys,struct,numpy as np,trimesh
from scipy.spatial import cKDTree
import gen_kucing as G, komponen_asli as K
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','app','assets','mesh'); os.makedirs(OUT,exist_ok=True)
G.MIR,G.KY=G.BADAN['tegak']
YL=K.YP-1.88
def tulis(n,m,warna,tol,crease=38):
    """m: solid; warna(titik tengah, normal)->kelas"""
    hi=G.mesh(m); lo=G.mesh(m.simplify(tol)); vn=np.asarray(hi.vertex_normals); t=cKDTree(hi.vertices)
    tri=np.asarray(lo.triangles); fn=np.asarray(lo.face_normals); ok=lo.area_faces>1e-4; tri,fn=tri[ok],fn[ok]
    d,i=t.query(tri.reshape(-1,3)); N=vn[i].reshape(-1,3,3).copy(); beda=(N*fn[:,None]).sum(-1)<np.cos(np.radians(crease)); N[beda]=np.repeat(fn[:,None],3,1)[beda]
    C=warna(tri.mean(1),fn).astype(np.uint8)
    b=b'BJ1\0'+struct.pack('<I',len(tri))+np.clip(tri*100,-32767,32767).round().astype('<i2').tobytes()+(N*127).round().astype('i1').tobytes()+C.tobytes()
    open(f'{OUT}/{n}.bin','wb').write(b); print(n,len(tri),'segitiga',len(b)//1024,'KB')
luar=G.solid(G.kulit()).simplify(.01).trim_by_plane([0,-np.sin(np.radians(G.MIR)),np.cos(np.radians(G.MIR))],G.ALAS)
jend=G.cy(G.RV,60,0,YL-60,K.LZ)
usb=G.M.hull(G.union([G.M.cylinder(3.2,1.9,1.9,G.Q).rotate([0,-90,0]).translate([-24.4,-6.41,z]) for z in(-2.9,2.9)]))
r=lambda c:np.hypot(c[:,0],c[:,2]-K.LZ)
def wb(c,n):
    w=np.zeros(len(c)); w[(r(c)<G.RV+.02)&(c[:,1]<0)&(c[:,1]>YL-8)&((n[:,1]<-.99)&(abs(c[:,1]-YL)<.05))]=2
    w[(c[:,0]<-20)&(abs(c[:,2])<4.8)&(abs(c[:,1]+6.41)<1.95)&(c[:,0]>-60)&((abs(n[:,0])<.5)|(c[:,0]>-26.8))]=2
    return w
SAJA=sys.argv[1:]
if not SAJA: tulis('badan',luar-jend-usb,wb,.09)
print('layar',YL,K.LZ,'RV',G.RV)
E_=G.buat_telinga()
for j,(e,pk) in E_.items():
    pm=G.mesh(pk); sp,fi=trimesh.sample.sample_surface_even(pm,40000,seed=1); sn=pm.face_normals[fi]; tr=cKDTree(sp); gab=(e+pk+G.TK['telinga_kanan'](G.SOKET)*G.M.hull(e))-luar
    gab=G.bersih(gab)
    def w(c,n):
        d,i=tr.query(c); return ((d<.6)&(abs(((c-sp[i])*sn[i]).sum(1))<.06)&((n*sn[i]).sum(1)>.8)).astype(int)
    tulis('telinga_'+j,gab,w,.05,55)
if SAJA: sys.exit()
EK={'kucing':G.buat_ekor(),**{j:G.buat_ekor_bulat(j) for j in('beruang','kelinci')}}
for j,m in EK.items(): tulis('ekor_'+j,G.bersih((m+G.TK['ekor'](G.SOKET)*G.M.hull(m))-luar),lambda c,n:np.zeros(len(c)),.08)
