"""BOTJAH MINI BULAT - satu badan, 4 karakter (telinga + piringan muka). Satuan mm.
  pip install numpy scipy trimesh manifold3d ;  python gen_bulat.py c3   (atau: lolin)
x = lebar, y = depan(0) ke belakang(+), z = tinggi, pusat lingkaran di x=z=0."""
import os, sys, numpy as np, trimesh
from concurrent.futures import ProcessPoolExecutor
from scipy.optimize import minimize
from layout import b, corners
from gen import M, CS, Q, box, cz, cy, ell, slab_y, union, mesh, ear, grille, SHAPES
OUT=os.path.dirname(os.path.abspath(__file__))
if __name__=='__main__': os.environ['BOTJAH_BOARD']=sys.argv[1] if len(sys.argv)>1 else 'c3'
BOARD=os.environ.get('BOTJAH_BOARD','c3'); DST=os.path.join(OUT,'STL_bulat_'+BOARD)
WALL=2.0; CLR=.15; N=2.4; YS=11.6; D=28.0      # YS = bidang belah, D = dinding dalam belakang
C={ # komponen: pusat x,y,z lalu ukuran x,y,z
'lcd':b(0,2,0,44,4,32),              # ST7789 1,54" 240x240 (44x32x4)
'esp32':b(1.5,8.4,0,49.3,6.8,25.9),  # LOLIN32 Lite tanpa header
'baterai':b(0,15.6,0,40,6.4,30),     # 603040
'pam':b(-3,21.1,-1,18,3.4,21.5),
'getar':b(12.5,21.9,6,5,5,12),         # SW-18010P polos
'mic':b(-26.5,12,0,2.6,14.2,14.2),
'speaker':b(0,25.7,-6,20.2,4.2,20.2),
'switch':b(0,25.7,11.5,8.8,4.2,5),
}
SPK=(0,-6); SW=(0,11.5)               # pusat speaker & saklar (x,z)
USB=[(1,7.8,-7.2)]                    # lubang USB: sisi, y, z
MIC=None                              # None = mic di dinding kiri; (x,z) = mic di dinding belakang
if BOARD=='c3':
    D=26.0; SPK=(8.5,-9.5); SW=(-16.2,4); MIC=(-10,-8.5); USB=[(1,14.6,0),(-1,14.6,0)]
    C={
    'lcd':b(0,2,0,44,4,32),
    'baterai':b(0,8,0,40,6.4,30),        # 603040
    'tp4056':b(11.45,14.3,0,28,4.6,17.4),# charger Type-C + proteksi, USB kanan
    'esp32c3':b(-14.0,14.3,0,22.6,4.6,18),# ESP32-C3 Super Mini, USB kiri (untuk program)
    'pam':b(0,D-1.9,10.6,21.5,3.4,18),
    'speaker':b(8.5,D-2.3,-9.5,20.2,4.2,20.2),
    'mic':b(-10,D-1.5,-8.5,14.2,2.6,14.2),
    'switch':b(-16.2,D-2.3,4,8.8,4.2,5),
    'getar':b(14,D-2.7,7,5,5,12),
    'ttpL':b(-9,10.5,20.5,11,15,2.4),'ttpR':b(9,10.5,20.5,11,15,2.4), # TTP223, kabel ke foil telinga
    }
def solve():
    P=corners({k:v for k,v in C.items() if k!='mic' or MIC})
    if not MIC:
        q=C['mic']; t=np.linspace(0,2*np.pi,24); P=np.vstack([P]+[np.c_[np.full(24,x),12+7.1*np.cos(t),7.1*np.sin(t)] for x in q[:2]])
    f=lambda v:1-(np.hypot(P[:,0],P[:,2])/(v[0]-.4))**N-(np.abs(P[:,1]-v[2])/v[1])**N
    B=[minimize(lambda v:v[0]**2*v[1]/1e3+v[0],[31+s,20+s,11],constraints={'type':'ineq','fun':f},method='SLSQP',options={'maxiter':900}) for s in range(5)]
    return min((r for r in B if r.success),key=lambda r:r.fun).x
A,BB,YC=solve()
def rad(w,y): o=WALL-w; return (A+o)*max(0,1-abs((y-YC)/(BB+o))**N)**(1/N)
def surf(w,y0,y1,fil=0):
    ys=np.unique(np.r_[np.linspace(y0,y1,40),np.linspace(y0,min(y0+fil,y1),9),np.linspace(max(y1-fil,y0),y1,9)]); t=np.linspace(0,2*np.pi,144,endpoint=False); P=[]
    for y in ys:
        ins=max([fil-np.sqrt(max(0,fil**2-(fil-d)**2)) for d in(y-y0,y1-y) if fil and d<fil] or [0]); r=max(rad(w,y)-ins,.1)
        P.append(np.c_[r*np.cos(t),np.full(144,y),r*np.sin(t)])
    return M.hull_points(np.vstack(P))
def kotak(w,h,r): return CS.square([w-2*r,h-2*r],True).offset(r,quality=Q)
RM=25.6 # radius piringan muka
def muka(sh):
    d=slab_y(CS.circle(RM-.15,Q)-kotak(28.4,28.4,2.5),-WALL,1.2)
    g=[]
    def garis(x0,z0,x1,z1,r=.55): return M.hull(ell(r,.6,r,x0,-WALL,z0)+ell(r,.6,r,x1,-WALL,z1))
    if sh=='kucing':
        for s in(-1,1): g+=[garis(s*16.5,-3,s*22.5,-1.2),garis(s*16.5,-6,s*22.3,-6),garis(s*16.5,-9,s*21.3,-10.8)]
    else:
        for s in(-1,1): g.append(ell(2.6,.6,1.8,s*18.8,-WALL,-7))
    if sh=='kodok': g+=[ell(.7,.6,.7,s*2.2,-WALL,-17.8) for s in(-1,1)]
    else:
        w={'kucing':1.7,'beruang':2.6,'kelinci':1.4}[sh]
        g+=[ell(w,.7,w*.72,0,-WALL,-17.4)]
    if sh!='kodok': g+=[garis(0,-18,0,-20,.4)]
    a=np.radians(np.linspace(200,340,9)); cx=2.0
    if sh=='kodok': pts=[(5*np.cos(q),-18+3.2*np.sin(q)) for q in a]; g+=[garis(*pts[i],*pts[i+1],.45) for i in range(8)]
    else:
        for s in(-1,1): pts=[(s*cx+cx*np.cos(q),-19.8+1.7*np.sin(q)) for q in np.radians(np.linspace(180,360,9))]; g+=[garis(*pts[i],*pts[i+1],.4) for i in range(8)]
    return d-union(g)
def komponen():
    R={}
    for k,q in C.items():
        if k=='speaker': R[k]=cy(10.1,4.2,SPK[0],q[2],SPK[1])
        elif k=='mic' and MIC: R[k]=cy(7.1,2.6,MIC[0],q[2],MIC[1])
        elif k=='mic': R[k]=M.cylinder(2.6,7.1,7.1,Q).rotate([0,90,0]).translate([q[0],12,0])
        else: R[k]=box(*q)
    return R
def bangun():
    Y1=D+WALL; outer=surf(0,-WALL,Y1,1.5); inner=surf(WALL,0,D)
    legs=[]
    for sx in(-1,1):
        for y in(4.8,19.6):
            zt=-np.sqrt(rad(0,y)**2-13**2); legs.append(M.hull(cz(4.6,1,sx*13,y,zt+3)+cz(4.4,1,sx*13,y,-33.6)+cz(3.6,.8,sx*13,y,-34.4)))
    ry=YS+2.3; rt=rad(0,ry)
    ring=slab_y((CS.circle(5.6,Q).translate([0,rt+2.8])+CS.square([12,4],True).translate([0,rt-.9]))-CS.circle(3,Q).translate([0,rt+3.2]),ry-2.1,4.2)
    solid=(outer+union(legs)+ring)-inner
    cut=[slab_y(CS.circle(RM,Q),-9,9-.8), slab_y(kotak(39,32.6,4),-3,4)]
    for s,uy,uz in USB:
        e=(max if s>0 else min)([q[1] if s>0 else q[0] for k,q in C.items() if k in('esp32','esp32c3','tp4056')])
        dz_,dy_=(4.2,1.7)
        u=M.hull(union([M.cylinder(20,1.9,1.9,Q).rotate([0,s*90,0]).translate([e+s*.3,uy+dy,uz+dz]) for dy in(-dy_,dy_) for dz in(-dz_,dz_)])); cut.append(u)
    sx_,sz_=SW
    cut.append(box(sx_-3.1,sx_+3.1,D-2,Y1+1,sz_-1.4,sz_+1.4)+box(sx_-5,sx_+5,Y1-.8,Y1+1,sz_-2.6,sz_+2.6))
    cut.append(grille('y',*SPK,D-2,9))
    cut.append(cy(1,9,MIC[0],D-2,MIC[1]) if MIC else M.cylinder(20,1,1,Q).rotate([0,-90,0]).translate([-27,12,0]))
    TH=32; TILT=20                    # posisi & kemiringan telinga
    pos=np.array([rad(0,YS)*np.sin(np.radians(TH)),YS,rad(0,YS)*np.cos(np.radians(TH))])
    def T(m,s): return m.rotate([0,s*TILT,0]).translate([s*pos[0],pos[1],pos[2]])
    for s in(-1,1): cut.append(T(box(-4.2,4.2,-2.2,2.2,-9,5),s))
    cuts=union(cut)
    # penahan ESP32 (menahan dorongan colokan USB)
    ribs=[box(-25.2,-23.35,-.5,9.4,z0,z0+4) for z0 in(8.6,-12.6)]+[box(26.35,28.3,-.5,9.4,8.6,12.6)]
    if BOARD=='c3': ribs=[]        # C3 dan TP4056 saling menahan ujung ke ujung
    ribs=union(ribs)*surf(1.,-WALL,Y1)
    lain=union([box(q[0]-.3,q[1]+.3,q[2]-.5,D+.01,q[4]-.3,q[5]+.3) for k,q in C.items() if k in('pam','switch','getar') or (k=='mic' and MIC)])
    back=((cy(11.4,2.6,SPK[0],D-2.2,SPK[1])-cy(10.3,9,SPK[0],D-5,SPK[1]))-lain)*surf(1.,YS,D+1)
    zt=-A; tab=box(-9.5,9.5,YS-6,YS+2.5,zt-3,zt+4)*surf(1+CLR,-1,Y1)+box(-9.5,9.5,YS-6,YS+8.5,zt-3,zt+4)*surf(WALL+.2,-1,Y1)
    by=YS+5.2; pil=union([cz(.85,9,s*5.5,by,zt-1) for s in(-1,1)]); head=union([cz(1.2,12,s*5.5,by,zt-6)+cz(2.2,4,s*5.5,by,zt-WALL-2.9) for s in(-1,1)])
    TL=2.6; tongue=(surf(1+CLR,YS-1,YS+TL)-surf(WALL,YS-2,YS+TL+1))-cuts
    for s in(-1,1): tongue=tongue-T(box(-4.7,4.7,-6,6,-9,9),s)
    groove=surf(1,YS-1,YS+TL+.3)
    bp=[(np.cos(a)*(rad(1+CLR,YS+1.5)),np.sin(a)*(rad(1+CLR,YS+1.5)),a) for a in np.radians([82,98,150,30])]
    bump=union([ell(1.5,.7,.35,0,0,0).rotate([0,90-np.degrees(a),0]).translate([x,YS+1.5,z]) for x,z,a in bp]); bumpc=union([ell(1.8,.9,.5,0,0,0).rotate([0,90-np.degrees(a),0]).translate([x,YS+1.5,z]) for x,z,a in bp])
    solid=solid-cuts
    P={'depan':solid.trim_by_plane([0,-1,0],-YS)+tongue+(ribs-cuts)+tab+bump-pil,
       'belakang':solid.trim_by_plane([0,1,0],YS)+(back-cuts)-groove.trim_by_plane([0,1,0],YS-2)-bumpc-head}
    E={}; body=surf(-.08,-WALL-.1,Y1+.1,1.5)
    for sh in SHAPES:
        for s,n in((-1,'kiri'),(1,'kanan')):
            e=ear(sh,.84); base=e.slice(.02).extrude(7).translate([0,0,-7]); e=e+base
            if s>0: e=e.mirror([1,0,0])
            peg=box(-4,4,-2,2,-4,1.5); e=T(e,s)-body+T(peg,s)-T(box(-1.5,1.5,-.8,.8,-9,3.5),s); E[sh,n]=e
    return P,E,{sh:muka(sh) for sh in SHAPES},outer
def simpan(m,fn): mesh(m).export(fn)
def cek(sh):
    P,E,F,outer=bangun(); K=komponen(); r=[]
    A_={**P,'muka':F[sh],'t_kiri':E[sh,'kiri'],'t_kanan':E[sh,'kanan']}; L=list({**A_,**{'k_'+k:v for k,v in K.items()}}.items())
    for n,m in A_.items():
        p=[c for c in m.decompose() if abs(c.volume())>.5]
        if len(p)!=1: r.append(f'{sh}: {n} terpecah {[round(c.volume(),1) for c in p]}')
    for i,(n,m) in enumerate(L):
        for n2,m2 in L[:i]:
            v=(m*m2).volume()
            if v>.05: r.append(f'{sh}: TABRAKAN {n} x {n2} {v:.2f} mm3')
    return r
def orient(m,rx,ry=0):
    m=m.rotate([rx,0,0]).rotate([0,ry,0]); q=m.bounding_box(); return m.translate([-(q[0]+q[3])/2,-(q[1]+q[4])/2,-q[2]])
if __name__=='__main__':
    os.makedirs(DST,exist_ok=True); ra=os.path.join(OUT,'_rakit','bulat_'+BOARD); os.makedirs(ra,exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        J=ex.map(cek,SHAPES); P,E,F,outer=bangun()
        simpan(orient(P['depan'],-90),DST+'/depan.stl'); simpan(orient(P['belakang'],90),DST+'/belakang.stl')
        for sh in SHAPES:
            simpan(orient(F[sh],90),f'{DST}/muka_{sh}.stl'); simpan(F[sh],f'{ra}/muka_{sh}.stl')
            for n in('kiri','kanan'):
                s=1 if n=='kanan' else -1
                simpan(orient(E[sh,n],0,-20*s),f'{DST}/telinga_{sh}_{n}.stl'); simpan(E[sh,n],f'{ra}/telinga_{sh}_{n}.stl')
        for n,m in P.items(): simpan(m,f'{ra}/{n}.stl')
        for n,m in komponen().items(): simpan(m,f'{ra}/k_{n}.stl')
        simpan(slab_y(kotak(27.7,27.7,1),-.8,.8),f'{ra}/kaca.stl')
        rep=sum(J,[])
    for fn in os.listdir(DST):
        q=trimesh.load(f'{DST}/{fn}')
        if not(q.is_watertight and q.is_winding_consistent): rep.append('STL RUSAK '+fn)
    g=lambda m:round(m.volume()*1.24e-3,1)
    print(BOARD,'A,B,YC',round(A,1),round(BB,1),round(YC,1),'| diameter',round(2*(A+WALL),1),'tebal',D+2*WALL)
    print('gram PLA:',{n:g(m) for n,m in P.items()},'muka',g(F['kucing']),'telinga sepasang',{s:round(2*g(E[s,'kiri']),1) for s in SHAPES})
    print('\n'.join(rep) or 'OK: tanpa tabrakan, semua STL rapat')
