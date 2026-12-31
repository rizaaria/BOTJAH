"""BOTJAH - generator cangkang 3D parametrik (mm).
  pip install numpy scipy trimesh manifold3d
  python gen.py            -> semua STL + cek tabrakan
Sumbu: x = lebar, y = depan(0) ke belakang(+), z = tinggi. Ukuran komponen ada di layout.py."""
import sys, os, json, numpy as np
from concurrent.futures import ProcessPoolExecutor
from manifold3d import Manifold as M, CrossSection as CS
import trimesh, layout as L
import manifold3d
Q=48   # segmen lingkaran
M.__mul__=lambda a,b:a^b   # "*" = irisan
OUT=os.path.dirname(os.path.abspath(__file__))
WALL=2.0; CLR=0.15; N=5
def box(x0,x1,y0,y1,z0,z1): return M.cube([x1-x0,y1-y0,z1-z0]).translate([x0,y0,z0])
def cz(r,h,x,y,z,r2=None): return M.cylinder(h,r,r if r2 is None else r2,Q).translate([x,y,z])
def cy(r,h,x,y,z,r2=None): return M.cylinder(h,r,r if r2 is None else r2,Q).rotate([-90,0,0]).translate([x,y,z])
def ell(rx,ry,rz,x,y,z): return M.sphere(1,Q).scale([rx,ry,rz]).translate([x,y,z])
def slab_y(cs,y0,h): # profil (x,z) ditarik ke +y
    return cs.mirror([0,1]).extrude(h).rotate([-90,0,0]).translate([0,y0,0])
def union(a):
    r=M()
    for q in a: r=r+q
    return r
class Body:
    def __init__(s,comp):
        s.C=comp; s.a,s.b,s.c,s.yc,s.zc=L.solve(comp,N); s.D=max(q[3] for q in comp.values())+.4
    def surf(s,w,y0,y1,fil=0):
        """superellipsoid; w = jarak ke dalam dari kulit luar; fil = radius sudut di muka depan/belakang"""
        o=WALL-w; P=[]; t=np.linspace(0,2*np.pi,120,endpoint=False)
        ys=np.unique(np.r_[np.linspace(y0,y1,26),np.linspace(y0,min(y0+fil,y1),9),np.linspace(max(y1-fil,y0),y1,9)])
        cx=np.sign(np.cos(t))*abs(np.cos(t))**(2/N); sz=np.sign(np.sin(t))*abs(np.sin(t))**(2/N)
        for y in ys:
            k=max(0,1-abs((y-s.yc)/(s.b+o))**N)**(1/N); ins=0
            for d in (y-y0,y1-y):
                if fil and d<fil: ins=max(ins,fil-np.sqrt(max(0,fil**2-(fil-d)**2)))
            P.append(np.c_[cx*max((s.a+o)*k-ins,.1),np.full(len(t),y),s.zc+sz*max((s.c+o)*k-ins,.1)])
        return M.hull_points(np.vstack(P))
    def top(s,x,y,o=WALL): return s.zc+(s.c+o)*max(0,1-abs(x/(s.a+o))**N-abs((y-s.yc)/(s.b+o))**N)**(1/N)
# ---------- telinga: dasar di z=0 ----------
def ear(shape,k=1.,neg=0):
    E=[];
    def stack(H,wf,tf,xf=lambda u:0):
        t=np.linspace(0,2*np.pi,64,endpoint=False)
        return M.hull_points(np.vstack([np.c_[xf(u)+wf(u)*np.cos(t),tf(u)*np.sin(t),np.full(64,u*H)] for u in np.linspace(0,1,30)]))
    r=lambda u,p: np.sqrt(max(1e-4,1-u**p))
    if shape=='kucing':
        e=stack(20*k,lambda u:10.8*k*max(.02,(1-u**1.25))**.8,lambda u:5.6*k*r(u,2.2),lambda u:1.6*k*u)
        d=stack(11*k,lambda u:5.2*k*max(.02,(1-u**1.25))**.8,lambda u:1.7*k*r(u,2.5),lambda u:1.2*k*u).translate([0,-5.6*k,5.9*k])
    elif shape=='beruang':
        c=4.8*k;R=10.6*k
        e=stack(c+R,lambda u:np.sqrt(max(1e-3,R**2-(u*(c+R)-c)**2)),lambda u:5.6*k*r(u,3))
        d=ell(5.6*k,1.4*k,5*k,0,-5.6*k,c+6*k)
    elif shape=='kelinci':
        e=stack(34*k,lambda u:(9.2-1.2*np.sin(np.pi*min(1,u*1.6))*(u<.625))*k*r(u,4),lambda u:5.7*k*r(u,4))
        d=ell(4.6*k,1.5*k,11*k,0,-5.8*k,19*k)
    elif shape=='kodok':
        c=4.*k;R=10.2*k
        e=stack(c+R,lambda u:np.sqrt(max(1e-3,R**2-(u*(c+R)-c)**2)),lambda u:np.sqrt(max(1e-3,R**2-(u*(c+R)-c)**2))*.85)
        d=ell(4.6*k,1.6*k,4.6*k,0,-8.4*k,c+2.5*k)
    return e-d
def mesh(m):
    q=m.simplify(.004).to_mesh(); return trimesh.Trimesh(q.vert_properties[:,:3],q.tri_verts,process=False)
WARN=[]
SHAPES=['kucing','beruang','kelinci','kodok']
def comps(comp):
    R={}
    for k,q in comp.items():
        if k in('speaker','mic'):
            r=(q[1]-q[0])/2;cx=(q[0]+q[1])/2
            R[k]=cz(r,q[5]-q[4],cx,(q[2]+q[3])/2,q[4]) if q[5]-q[4]<6 else cy(r,q[3]-q[2],cx,q[2],(q[4]+q[5])/2)
        else: R[k]=box(*q)
    return R
def lcd_model(q):
    x=(q[0]+q[1])/2;z=(q[4]+q[5])/2
    return slab_y(CS.square([37.3-10,30-10],True).offset(5,quality=Q).translate([x,z]),-1.8,1.8)
def grille(axis,cx,c2,start,h,skip=lambda u,v:False):
    H=[(0,0)]+[(3*np.cos(t),3*np.sin(t)) for t in np.arange(6)*np.pi/3]+[(6*np.cos(t),6*np.sin(t)) for t in np.arange(12)*np.pi/6]
    return union([(cz(.8,h,cx+u,c2+v,start) if axis=='z' else cy(.8,h,cx+u,start,c2+v)) for u,v in H if not skip(u,v)])
def shell(kind):
    full=kind=='full'; B=Body(L.FULL if full else L.MINI); C=B.C; D=B.D; Y1=D+WALL
    ys=L.YSH if full else 12.6                     # bidang belah
    outer=B.surf(0,-WALL,Y1,3.2); inner=B.surf(WALL,0,D)
    lx,lz=0,(C['lcd'][4]+C['lcd'][5])/2
    fy=[7.5,D-6.5] if full else [4.2,D-3.2]; fx=.6*(B.a+2); zb=B.zc-B.c-WALL
    feet=union([ell(5.4,5 if full else 4.2,6,sx*fx,y,zb+1.8) for sx in(-1,1) for y in fy])-box(-99,99,-99,99,-99,zb-2.6)
    # gantungan
    ry=22.5 if full else 12.6+2.1; rt=B.top(0,ry); rh=2.1
    ring=slab_y((CS.circle(5.6,Q).translate([0,rt+3.0])+CS.square([13,3],True).translate([0,rt-.2]))-CS.circle(3,Q).translate([0,rt+3.4]),ry-rh,2*rh)
    solid=(outer+feet+ring)-inner
    cut=[]; back=[]; front=[]
    # jendela LCD (kaca 37.3x30 R5) + ruang solder header
    cut.append(slab_y(CS.square([37.9-11,30.6-11],True).offset(5.5,quality=Q).translate([lx,lz]),-9,10))
    for s in(-1,1): cut.append(box(min(s*20.1,s*23.8),max(s*20.1,s*23.8),-1.2,1,lz-11,lz+11))
    fr=box(-25.3,25.3,-.5,2.4,lz-16.9,lz+16.9)-box(-24.05,24.05,-1,3,lz-15.75,lz+15.75)-box(-18,18,-1,3,-99,99)-box(-99,99,-1,3,lz-9,lz+9)
    front.append(fr*B.surf(1.,-WALL,Y1))
    # USB-C
    e=C['esp32']; uy,uz=(e[3]-2.8,(e[4]+e[5])/2-7.2) if full else (e[2]+2.8,(e[4]+e[5])/2-7.2)
    s=-1 if full else 1
    usb=M.hull(union([M.cylinder(20,1.9,1.9,Q).rotate([0,90,0]).translate([0,dy,dz]) for dy in(-1.7,1.7) for dz in(-4.2,4.2)]))
    ux=e[0]-.3 if s<0 else e[1]+.3
    cut.append(usb.translate([ux-20 if s<0 else ux,uy,uz]))
    # saklar geser: lubang tuas
    w=C['switch']
    if full: cut.append(box((w[0]+w[1])/2-3.1,(w[0]+w[1])/2+3.1,D-2,Y1+1,(w[4]+w[5])/2-1.4,(w[4]+w[5])/2+1.4)+box((w[0]+w[1])/2-5,(w[0]+w[1])/2+5,Y1-.8,Y1+1,(w[4]+w[5])/2-2.6,(w[4]+w[5])/2+2.6))
    else: cut.append(box(-99,w[0]+1,(w[2]+w[3])/2-1.4,(w[2]+w[3])/2+1.4,(w[4]+w[5])/2-3.1,(w[4]+w[5])/2+3.1)+box(-99,-B.a-WALL+.8,(w[2]+w[3])/2-2.6,(w[2]+w[3])/2+2.6,(w[4]+w[5])/2-5,(w[4]+w[5])/2+5))
    # speaker & mic
    p=C['speaker']; pcx=(p[0]+p[1])/2; m=C['mic']; mx=(m[0]+m[1])/2
    if full:
        pcy=(p[2]+p[3])/2; g=grille('z',pcx,pcy,36,20,lambda u,v:abs(pcy+v-ry)<3.2 and abs(u)<7.5); cut.append(g)
        back.append((cz(11.6,9,pcx,pcy,38.4)-cz(10.3,9,pcx,pcy,38))*B.surf(1.,ys+3.2,Y1))
        my=(m[2]+m[3])/2; cut.append(cz(.8,20,mx,my,36))
        front.append((cz(8.4,9,mx,my,39)-cz(7.3,9,mx,my,38))*B.surf(1.,-1,ys-.3))
    else:
        pz=(p[4]+p[5])/2; cut.append(grille('y',pcx,pz,D-3,9))
        back.append((cy(11.4,2.6,pcx,D-2.2,pz)-cy(10.3,9,pcx,D-5,pz))*B.surf(1.,ys,D+1)-union([box(q[0]-.3,q[1]+.3,q[2]-.3,D,q[4]-.3,q[5]+.3) for q in (C['pam'],C['adxl'],C['mic'])]))
        mz=(m[4]+m[5])/2; cut.append(cy(.8,9,mx,D-3,mz))
    # telinga
    ears={}; ex=L.SX if full else 17.; ey=ys if full else 12.6; k=1. if full else .84
    if full:
        pad=L.SZ+22.7+4.0
        for sx in(-1,1):
            cut+= [cz(12.,20,sx*ex,ey,pad), cz(6.5,20,sx*ex,ey,30)+cz(3.6,20,sx*ex,ey+6.8,30)]
        arm=lambda w,x,y,h,z:M.hull_points(np.array([[a*p,b*q,c] for a,b in((x,y),(1.5,w)) for p in(-1,1) for q in(-1,1) for c in(z,h)],float))
        horn=cz(3.8,5,0,0,-.1)+arm(3.2,7.2,2.2,2.6,-.1)     # kantong horn 2 lengan, lengan dipotong jadi total 14 mm
        tebal=cz(4.5,5.6,0,0,.3)+arm(3.9,7.9,2.7,3.3,.3)
        for sh in SHAPES:
            info_w=(tebal-ear(sh)).volume()
            if info_w>.05: WARN.append(f'dinding kantong horn {sh} < 0.7 mm ({info_w:.2f} mm3)')
            for sx,n in((-1,'kiri'),(1,'kanan')):
                q=ear(sh)-horn; q=q if sx<0 else q.mirror([1,0,0]); ears[sh,n]=(q,[sx*ex,ey,pad+.6])
    else:
        tz=B.top(ex,ey)
        for sx in(-1,1): cut.append(box(sx*ex-4.2,sx*ex+4.2,ey-2.2,ey+2.2,tz-8,tz+5))
        for sh in SHAPES:
            for sx,n in((-1,'kiri'),(1,'kanan')):
                q=ear(sh,k)
                base=q.slice(.02).extrude(5).translate([0,0,-5])   # diteruskan ke bawah lalu dipotong ikut lengkung badan
                q=q+base; q=q if sx<0 else q.mirror([1,0,0])
                q=q.translate([sx*ex,ey,tz-.6])-B.surf(-.08,-WALL-.1,Y1+.1,3.2)
                peg=box(sx*ex-4,sx*ex+4,ey-2,ey+2,tz-3.4,tz+1.5)-box(sx*ex-1.5,sx*ex+1.5,ey-.8,ey+.8,tz-9,tz+4)
                ears[sh,n]=((q+peg),[0,0,0])
    # sekrup bawah M2
    bx=9; by=ys+4.6; ztab=B.zc-B.c
    tab=box(-13.5,13.5,ys-6,ys+2.4,ztab-3,ztab+2.9)*B.surf(1.15,-1,Y1)+box(-13.5,13.5,ys-6,ys+8,ztab-3,ztab+2.9)*B.surf(WALL+.2,-1,Y1)
    pil=union([cz(.85,9,sx*bx,by,ztab-1) for sx in(-1,1)])
    head=union([cz(1.2,12,sx*bx,by,ztab-6)+cz(2.2,3,sx*bx,by,ztab-WALL-2.2)for sx in(-1,1)])
    cuts=union(cut); solid=solid-cuts
    # lidah + alur
    TL=2.6
    tongue=(B.surf(1+CLR,ys-1,ys+TL)-B.surf(WALL,ys-2,ys+TL+1))-cuts
    if full:
        for sx in(-1,1): tongue=tongue-cz(12.6,20,sx*ex,ey,30)
    else:
        for sx in(-1,1): tongue=tongue-box(sx*ex-4.6,sx*ex+4.6,ey-5,ey+5,30,60)
    bz=B.top(0,ys+1.5,WALL-1-CLR)
    bump=union([ell(1.6,.7,.35,x,ys+1.5,bz) for x in(-4,4)]); bumpc=union([ell(1.9,.9,.5,x,ys+1.5,bz) for x in(-4,4)])
    groove=B.surf(1,ys-1,ys+TL+.3)
    F=(solid.trim_by_plane([0,-1,0],-ys)+tongue+union(front)+tab+bump-pil)-(cuts-box(-99,99,-99,99,-99,-98))
    K=(solid.trim_by_plane([0,1,0],ys)+union(back)-(groove-B.surf(WALL,ys-2,ys+TL+2)))-bumpc-head-groove.trim_by_plane([0,-1,0],-(ys+TL+.3))*box(-99,99,ys-2,ys+TL+.3,-99,99)
    P={'depan':F,'belakang':K}
    if full: # dudukan servo + rel
        z1=L.SZ+15.9; z0=z1-2.4; inn=B.surf(WALL+.35,.5,D)
        dk=box(-99,99,4.2,36.6,z0,z1)*inn
        for sx in(-1,1):
            yc=L.YS+16.15; dk=dk-box(sx*ex-6.35,sx*ex+6.35,yc-11.6,yc+11.6,z0-1,z1+1)
            for q in(-14.0,14.0): dk=dk-cz(.8,9,sx*ex,yc+q,z0-2)
        dk=dk-union([box(-9,9,20,33.5,z0-1,z1+1),box(-9,9,6,9,z0-1,z1+1)])   # jalur kabel
        P['dudukan_servo']=dk
        rail=union([box(27.4,99,ys+TL+.6,38.2,z0-2.2,z0-.2),box(27.4,99,ys+TL+.6,38.2,z1+.2,z1+2.2),box(27.4,99,36.9,38.6,z0-2.2,z1+2.2)])
        rail=(rail+rail.mirror([1,0,0]))*B.surf(1.,-1,Y1)
        P['belakang']=P['belakang']+rail
    info=dict(luar=[round(float(v),1) for v in np.diff(np.array(outer.bounding_box()).reshape(2,3),axis=0)[0]])
    return B,P,ears,info
def orient(n,m):  # orientasi cetak: sisi rata di meja
    if n=='depan': m=m.rotate([-90,0,0])
    elif n=='belakang': m=m.rotate([90,0,0])
    bb=m.bounding_box(); return m.translate([-(bb[0]+bb[3])/2,-(bb[1]+bb[4])/2,-bb[2]])
def build(kind):
    B,P,ears,info=shell(kind); C=comps(B.C); d=os.path.join(OUT,'STL_'+kind); os.makedirs(d,exist_ok=True)
    rep=list(WARN)
    pos=[(n,m) for n,m in P.items()]+[('telinga_%s_%s'%k,q.translate(t)) for k,(q,t) in ears.items()]
    for n,m in P.items(): mesh(orient(n,m)).export(f'{d}/{n}.stl')
    for (sh,s),(q,t) in ears.items(): mesh(orient('e',q)).export(f'{d}/telinga_{sh}_{s}.stl')
    # ---- pemeriksaan
    for n,m in pos:
        t=mesh(m); parts=[c for c in m.decompose() if abs(c.volume())>.5]
        if m.status().name!='NoError' or not t.is_watertight or len(parts)!=1: rep.append(f'MESH {n}: watertight={t.is_watertight} potongan={[round(c.volume(),1) for c in parts]}')
        for cn,c in C.items():
            v=(m*c).volume()
            if v>.05: rep.append(f'TABRAKAN {n} x {cn}: {v:.2f} mm3')
    for i,(n,m) in enumerate(pos):
        for n2,m2 in pos[:i]:
            if n.startswith('telinga') and n2.startswith('telinga'): continue
            v=(m*m2).volume()
            if v>.05: rep.append(f'TABRAKAN {n} x {n2}: {v:.2f} mm3')
    if kind=='full':   # sapuan telinga +-40 derajat
        for (sh,s),(q,t) in ears.items():
            for a in range(-40,41,10):
                r=q.rotate([0,0,a]).translate(t)
                for n,m in P.items():
                    if (r*m).volume()>.05: rep.append(f'SAPUAN {sh}_{s} {a} deg x {n}: {(r*m).volume():.2f}')
    info['gram_PLA_padat']={n:round(m.volume()*1.24e-3,1) for n,m in P.items()}
    info['gram_telinga_sepasang']={sh:round(2*ears[sh,'kiri'][0].volume()*1.24e-3,1) for sh in SHAPES}
    info['isi_rongga_cm3']=round(B.surf(WALL,0,B.D).volume()/1000,1); info['volume_komponen_cm3']=round(union(C.values()).volume()/1000,1)
    for fn in os.listdir(d):   # baca ulang STL dari disk, gabung titik, pastikan rapat
        q=trimesh.load(f'{d}/{fn}')
        if not(q.is_watertight and q.is_winding_consistent): rep.append(f'STL RUSAK {fn}')
    # rakitan utk render
    a=os.path.join(OUT,'_rakit',kind); os.makedirs(a,exist_ok=True)
    for n,m in pos: mesh(m).export(f'{a}/{n}.stl')
    for n,c in C.items(): mesh(c).export(f'{a}/k_{n}.stl')
    mesh(lcd_model(B.C['lcd'])).export(f'{a}/kaca.stl')
    return kind,info,rep
if __name__=='__main__':
    with ProcessPoolExecutor(2) as ex:
        R=list(ex.map(build,['full','mini']))
    for k,i,r in R: print(k,json.dumps(i)); print('\n'.join('  '+x for x in r) or '  OK: tanpa tabrakan, semua mesh rapat')
