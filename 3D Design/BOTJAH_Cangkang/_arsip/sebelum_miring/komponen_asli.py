"""Model komponen ukuran nyata. Posisi: x lebar, y depan(-) ke belakang(+), z tinggi, pusat bola di 0.
Asli (CAD): ESP32-C3 Super Mini, INMP441, PAM8403, saklar geser -> folder _model_asli
Dibuat dari ukuran nyata: LCD GC9A01 (modul MSP1281, hasil ukur), TP4056 Type-C, TTP223, 603040, speaker, SW-18010P"""
import os, numpy as np, trimesh
from gen import M, CS, Q, box, cz, cy, ell, slab_y, union, mesh
A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'_model_asli')
WARNA=dict(pcb_hitam=(.05,.05,.06),pcb_biru=(.05,.2,.6),pcb_ungu=(.3,.1,.42),pcb_merah=(.7,.08,.08),emas=(.86,.66,.25),logam=(.75,.76,.78),chip=(.06,.06,.07),kaca=(.015,.015,.02),baterai=(.72,.74,.78),kuning=(.92,.68,.1),putih=(.92,.92,.9),fpc=(.75,.42,.08),led=(.9,.15,.1),kerucut=(.13,.13,.14))
def asli(f,rows,geser):
    m=trimesh.load(f'{A}/{f}.stl'); T=np.eye(4); T[:3,:3]=rows; T[:3,3]=geser; m.apply_transform(T); return m
LZ=4.0; YP=-11.4      # pusat layar (z) dan muka depan PCB LCD (y)
def lcd():
    pin=[(i*2.54-7.62,LZ-24.9) for i in range(7)]
    pcb=CS.circle(19.015,96)+CS.square([23,11.8]).translate([-11.5,-26.8])
    for x,z in pin: pcb=pcb-CS.circle(.5,16).translate([x,z-LZ])
    for s in(-1,1): pcb=pcb-CS.circle(1,24).translate([s*9.4,-20.6])
    return [('pcb_biru',slab_y(pcb.translate([0,LZ]),YP,1.6)),
      ('putih',cy(17.8,1.0,0,YP-1.0,LZ)-cy(17.7,.2,0,YP-1.1,LZ)),
      ('kaca',cy(17.8,.88,0,YP-1.88,LZ)),
      ('fpc',box(-6.5,6.5,YP-.7,YP-.02,LZ-20.6,LZ-17.4)),
      ('emas',union([cy(.9,1.9,x,YP-.15,z) for x,z in pin])),
      ('chip',box(-3,3,YP+1.6,YP+2.5,LZ-15,LZ-11))]
def tp4056(cx=6.95,z0=-20.0): return [(w,m.rotate([0,-90,0]).translate([cx,0,z0])) for w,m in tp4056_rebah()]   # berdiri di kanan ESP32, USB-nya sendiri ke bawah dan tidak dipakai
def tp4056_rebah(x0=0.,zc=0.,yb=-3.75): # x0 = ujung USB; muka komponen menghadap depan
    p=yb-1.0; B=lambda u0,u1,v0,v1,h,o=0: box(x0+u0,x0+u1,p-o-h,p-o,zc+v0,zc+v1)
    u=M.hull(union([M.cylinder(7.3,1.6,1.6,Q).rotate([0,90,0]).translate([x0,p-1.62,zc+s*2.9]) for s in(-1,1)]))
    ub=M.hull(union([M.cylinder(5,1.25,1.25,Q).rotate([0,90,0]).translate([x0-.1,p-1.62,zc+s*2.9]) for s in(-1,1)]))
    pad=[(2.6,7.1),(2.6,-7.1),(27.2,7.1),(27.2,-7.1),(27.2,3.2),(27.2,-3.2)]
    return [('pcb_biru',box(x0+1,x0+29,p,yb,zc-8.65,zc+8.65)-union([cy(.55,3,x0+a,p-1,zc+c) for a,c in pad])),
      ('logam',u-ub),('chip',B(10.5,15.5,-2.4,1.5,1.5)+B(20,23,-2,3.4,1.1)+B(19.8,22.7,4.8,6.4,1.1)),
      ('emas',union([box(x0+a-1.1,x0+a+1.1,p-.06,p,zc+c-1.1,zc+c+1.1)-cy(.55,3,x0+a,p-1,zc+c) for a,c in pad])+B(16,17.4,2.4,4.6,1)),
      ('led',B(8.6,9.8,5.6,7.8,.8)),('putih',B(12.4,13.6,5.6,7.8,.8))]
def esp32c3(cx=-13.34,zc=0.,cyy=-4.4): # ujung USB di x -26,1: hampir rata dengan kulit, satu-satunya lubang colokan
    R=[[0,-1,0],[0,0,-1],[1,0,0]]; g=[cx,cyy,zc]
    return [(w,asli('c3_'+f,R,g)) for f,w in(('pcb','pcb_hitam'),('pad','emas'),('logam','logam'),('chip','chip'))]
def mic(x=0.0,z=16.6,y=-5.6): R=[[1,0,0],[0,1,0],[0,0,1]]; return [(w,asli('mic_'+f,R,[x,y,z])) for f,w in(('pcb','pcb_ungu'),('pad','emas'),('logam','logam'))]
def pam(): return [('pcb_merah',asli('pam_pcb',[[0,1,0],[0,0,1],[1,0,0]],[-10.75,3.6,-14.2]))]
def saklar(y=12.4,z=-19.0): R=[[0,0,1],[-1,0,0],[0,-1,0]]; return [('logam',asli('sw_logam',R,[4.27,y,z])),('chip',asli('sw_tuas',R,[4.27,y,z]))]
def baterai():
    c=M.hull(union([M.cylinder(37,1.2,1.2,Q).rotate([0,90,0]).translate([-20+0,s*1.85,t*13.8]) for s in(-1,1) for t in(-1,1)]))
    return [('baterai',c),('kuning',box(17,20,-2.6,2.6,-14.6,14.6))]
def speaker(y=23.6): return [('chip',cy(10,1.4,0,y-1.4,0)-cy(8.8,1,0,y-.7,0)),('kerucut',cy(8.8,.5,0,y-1.2,0)+ell(4.2,.9,4.2,0,y-.8,0)),('logam',cy(9,1.2,0,y-2.6,0)+cy(5.6,1.4,0,y-4,0))]
def getar(x=18.9,y=-6.2,z=-1.0): return [('kuning',cz(2.3,11,x,y,z)),('logam',cz(.35,3,x,y,z-2.7)+cz(.35,2.2,x,y,z+10.9))]
def ttp(cx): # 15 x 11
    y=4.0; return [('pcb_merah',box(cx-7.5,cx+7.5,y,y+1,4.4,15.4)),('chip',box(cx-3.6,cx-.8,y+1,y+2.1,8.6,10.2)),('emas',union([cy(.75,1.1,cx-5+k*5,y-.03,5.8) for k in range(3)]))]
SEMUA=dict(lcd=lcd,tp4056=tp4056,esp32c3=esp32c3,mic=mic,pam=pam,saklar=saklar,baterai=baterai,speaker=speaker,getar=getar,ttpL=lambda:ttp(-7.8),ttpR=lambda:ttp(7.8))
def muat(): return {k:f() for k,f in SEMUA.items()}
def selubung(L,nama=''):
    """bentuk untuk cek tabrakan: padat apa adanya untuk model buatan, kotak per bagian untuk model CAD"""
    if nama=='mic': q=L[0][1].bounds; return cy(7.12,1.72,(q[0][0]+q[1][0])/2,L[2][1].bounds[0][1] if L[2][1].bounds[0][1]<q[0][1] else q[0][1],(q[0][2]+q[1][2])/2)   # papan bulat
    if nama=='esp32c3': L=[(w,M.hull_points(np.array(c.vertices))) for w,m in L for c in m.split(only_watertight=False) if c.extents.min()>1e-3]   # soket USB dan tombol dihitung terpisah
    return union([m if isinstance(m,M) else box(*[m.bounds[j][i] for i in range(3) for j in(0,1)]) for _,m in L])
