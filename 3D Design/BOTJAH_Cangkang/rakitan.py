"""Berkas rakitan (assembly) dari _rakit/kucing: BOTJAH_rakitan.step (CAD, mm) dan BOTJAH_rakitan.glb (berwarna).
Bentuk bawaan: hitam, telinga kucing, ekor kucing, layar tegak.  python rakitan.py [telinga] [ekor] [tegak|miring]
Untuk STEP permukaan disederhanakan maks TOL mm dan ESP32/mic memakai bentuk selubung, supaya ringan di CAD. Untuk mencetak tetap pakai STL_kucing."""
import os,sys,json,math,trimesh,numpy as np,manifold3d as M
from PIL import Image
import komponen_asli as K
D=os.path.dirname(os.path.abspath(__file__)); f=D+'/_rakit/kucing/'; TOL=.1
TEL,EKOR,BDN=(sys.argv[1:]+['klasik','kucing','tegak'][len(sys.argv)-1:])[:3]
HITAM,PINK,TOSKA,TEMBAGA=(.16,.16,.18),(.96,.50,.58),(.35,.75,.72),(.80,.42,.16)
W=json.load(open(f+'warna.json')); KB=json.load(open(f+'kabel.json'))
def stl(n,mx=1):
    m=trimesh.load(f+n+'.stl')
    if mx<0: m.vertices[:,0]*=-1; m.faces=m.faces[:,::-1]
    return m
def tabung(p,r=.4,n=6,eps=.15):
    p=np.array(p,float)
    def rdp(a,b):
        if b-a<2: return []
        d=p[b]-p[a]; q=p[a+1:b]-p[a]; t=np.clip(q@d/max(d@d,1e-9),0,1); e=np.linalg.norm(q-t[:,None]*d,axis=1); i=int(e.argmax())
        return rdp(a,a+1+i)+[a+1+i]+rdp(a+1+i,b) if e[i]>eps else []
    p=p[[0]+rdp(0,len(p)-1)+[len(p)-1]]; s=np.diff(p,axis=0); s/=np.linalg.norm(s,axis=1)[:,None]
    T=np.vstack([s[:1],s[:-1]+s[1:],s[-1:]]); T/=np.linalg.norm(T,axis=1)[:,None]
    u=np.cross(T[0],[0,0,1] if abs(T[0][2])<.9 else [1,0,0]); V=[]
    for c,t in zip(p,T): u=u-t*(u@t); u/=np.linalg.norm(u); v=np.cross(t,u); V+=[c+r*(math.cos(a)*u+math.sin(a)*v) for a in np.arange(n)*2*math.pi/n]
    F=[]; L=len(p)
    for i in range(L-1):
        for j in range(n): a,b=i*n+j,i*n+(j+1)%n; F+=[(a,b,b+n),(a,b+n,a+n)]
    V+=[p[0],p[-1]]
    for j in range(n): F+=[(L*n,(j+1)%n,j),(L*n+1,(L-1)*n+j,(L-1)*n+(j+1)%n)]
    return trimesh.Trimesh(V,F,process=False)
NAMA=dict(lcd='LCD GC9A01 1.28',esp32c3='ESP32-C3 Super Mini',tp4056='TP4056',mic='Mic INMP441',getar='Sensor getar SW-18010P',baterai='Baterai LiPo 603040',pam='PAM8403',ttpL='TTP223 kiri',ttpR='TTP223 kanan',saklar='Saklar',speaker='Speaker 20 mm')
SISI=(('kiri',-1),('kanan',1))
# pohon: nama -> cabang (dict) atau bagian (daftar (mesh, warna))
pohon={'Cangkang':{'Badan depan':[(stl('depan_'+BDN),HITAM)],'Badan belakang':[(stl('belakang_'+BDN),HITAM)],
 **{f'Telinga {n}':[(stl(f'telinga_{TEL}_{n}'),HITAM)] for n,_ in SISI},**{f'Telinga {n} pink':[(stl(f'telinga_{TEL}_{n}_pink'),PINK)] for n,_ in SISI},
 **({'Ekor':[(stl('ekor_'+EKOR),HITAM)]} if EKOR!='tanpa' else {}),
 **{f'Klip telinga {n}':[(stl('klip_telinga_'+n),TOSKA)] for n,_ in SISI},'Klip ekor':[(stl('klip_ekor'),TOSKA)],
 **{f'Alas {a} {n}':[(stl(f'alas_{a}_{n}_{BDN}'),PINK)] for a in('depan','belakang') for n,_ in SISI}},
 'Komponen':{v:[(stl(n),tuple(c)) for n,c in W.items() if n.split('_')[1]==k] for k,v in NAMA.items()},
 'Lakban tembaga':{f'{x} {n}':[(stl(b,s),TEMBAGA)] for b,x in((f'lakban_telinga_{TEL}','Lakban telinga'),('lakban_klip','Lakban klip'),('lakban_slot','Lakban slot')) for n,s in SISI},
 'Kabel':{f"{i+1:02d} {q['a']} ke {q['b']}":[(tabung(q['p']),tuple(q['w']))] for i,q in enumerate(KB)}}
assert sum(len(v) for v in pohon['Komponen'].values())==len(W)

# ── GLB: meter, Y ke atas ──
def glb(o):
    R=np.diag([.001,.001,.001,1.])@trimesh.transformations.rotation_matrix(-math.pi/2,[1,0,0]); s=trimesh.Scene(); s.graph.update('BOTJAH','world',matrix=R); lin=lambda c:[x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]
    for g,isi in pohon.items():
        s.graph.update(g,'BOTJAH')
        for n,b in isi.items():
            s.graph.update(n,g)
            for i,(m,c) in enumerate(b):
                m=m.copy(); logam=c in(tuple(K.WARNA['logam']),tuple(K.WARNA['emas']),TEMBAGA)
                m=trimesh.graph.smooth_shade(m,angle=.6); m.visual=trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(name=n,baseColorFactor=[*lin(c),1.],metallicFactor=.8 if logam else 0.,roughnessFactor=.35 if logam else .55))
                s.add_geometry(m,node_name=f'{n} {i+1}' if len(b)>1 else n+' .',geom_name=f'{n} {i+1}',parent_node_name=n)
    a=np.arange(64)*2*math.pi/64; r=16.2; y=K.YP-1.9; V=np.vstack([[0,y,K.LZ],np.c_[r*np.cos(a),0*a+y,K.LZ+r*np.sin(a)]]); F=[(0,i+1,(i+1)%64+1) for i in range(64)]
    uv=np.c_[V[:,0]/r/2+.5,(V[:,2]-K.LZ)/r/2+.5]; im=Image.open(LAYAR).convert('RGB')
    s.add_geometry(trimesh.Trimesh(V,F,process=False,visual=trimesh.visual.TextureVisuals(uv=uv,material=trimesh.visual.material.PBRMaterial(name='Layar',baseColorFactor=[0,0,0,1.],emissiveTexture=im,emissiveFactor=[1.,1.,1.],metallicFactor=0.,roughnessFactor=.2))),node_name='Wajah di layar',geom_name='Wajah di layar',parent_node_name='LCD GC9A01 1.28')
    open(o,'wb').write(s.export(file_type='glb'))
import glob
LAYAR=sorted(glob.glob(D+'/../../Ekspresi/lcd_kucing/png/*.png'))[0]

# ── STEP AP214: satu produk per bagian, tiap segitiga jadi bidang datar ──
def ringan(m):
    """[(titik,segitiga,tertutup)] per badan"""
    out=[]
    for b in m.split(only_watertight=False) if m.body_count>1 else [m]:
        b.merge_vertices()
        utuh=b.is_watertight
        if not utuh:      # model unduhan berlubang: pakai selubungnya, ukuran luar tetap; lapisan setipis kertas diberi tebal
            v=np.asarray(b.vertices); b=trimesh.convex.convex_hull(np.vstack([v-[0,.02,0],v+[0,.02,0]]) if np.ptp(v[:,1])<.05 else v)
        x=M.Manifold(M.Mesh(np.asarray(b.vertices,np.float32),np.asarray(b.faces,np.uint32))) if b.is_watertight else None
        if x is not None and x.status()==M.Error.NoError and x.volume()>0:
            for y in x.simplify(TOL if len(b.faces)>3000 else TOL/3 if utuh else 1e-4).decompose(): q=y.to_mesh(); t=trimesh.Trimesh(np.array(q.vert_properties)[:,:3],np.array(q.tri_verts)); out.append((t.vertices,t.faces,t.is_watertight))
        else: out.append((b.vertices,b.faces,b.is_watertight))
    return out
def step(o):
    L=[]
    def e(s): L.append(s); return f'#{len(L)}'
    def v3(a): return ','.join((f'{x:.7f}'.rstrip('0') if abs(x)>5e-8 else '0.') for x in a)
    j=lambda a:','.join(a)
    ac=e("APPLICATION_CONTEXT('automotive design')"); e(f"APPLICATION_PROTOCOL_DEFINITION('international standard','automotive_design',2000,{ac})")
    pc=e(f"PRODUCT_CONTEXT('',{ac},'mechanical')"); dc=e(f"PRODUCT_DEFINITION_CONTEXT('part definition',{ac},'design')")
    mm=e("(LENGTH_UNIT() NAMED_UNIT(*) SI_UNIT(.MILLI.,.METRE.))"); rd=e("(NAMED_UNIT(*) PLANE_ANGLE_UNIT() SI_UNIT($,.RADIAN.))"); sr=e("(NAMED_UNIT(*) SI_UNIT($,.STERADIAN.) SOLID_ANGLE_UNIT())")
    un=e(f"UNCERTAINTY_MEASURE_WITH_UNIT(LENGTH_MEASURE(1.E-4),{mm},'distance_accuracy_value','')")
    cx=e(f"(GEOMETRIC_REPRESENTATION_CONTEXT(3) GLOBAL_UNCERTAINTY_ASSIGNED_CONTEXT(({un})) GLOBAL_UNIT_ASSIGNED_CONTEXT(({mm},{rd},{sr})) REPRESENTATION_CONTEXT('',''))")
    o0=e("CARTESIAN_POINT('',(0.,0.,0.))"); dz=e("DIRECTION('',(0.,0.,1.))"); dx=e("DIRECTION('',(1.,0.,0.))"); ax=e(f"AXIS2_PLACEMENT_3D('',{o0},{dz},{dx})")
    gaya={}; hias=[]; n3=0
    def warna(it,c):
        if c not in gaya: q=e(f"COLOUR_RGB('',{c[0]:.3f},{c[1]:.3f},{c[2]:.3f})"); q=e(f"FILL_AREA_STYLE_COLOUR('',{q})"); q=e(f"FILL_AREA_STYLE('',({q}))"); q=e(f"SURFACE_STYLE_FILL_AREA({q})"); q=e(f"SURFACE_SIDE_STYLE('',({q}))"); q=e(f"SURFACE_STYLE_USAGE(.BOTH.,{q})"); gaya[c]=e(f"PRESENTATION_STYLE_ASSIGNMENT(({q}))")
        hias.append(e(f"STYLED_ITEM('',({gaya[c]}),{it})"))
    def badan(V,F,tutup):
        nonlocal n3
        P={}; E={}; A=[]
        def ti(i):
            if i not in P: q=e(f"CARTESIAN_POINT('',({v3(V[i])}))"); P[i]=(q,e(f"VERTEX_POINT('',{q})"))
            return P[i]
        for t in F:
            a,b,c=(V[i] for i in t); n=np.cross(b-a,c-a); l=np.linalg.norm(n)
            if l<1e-9: continue
            O=[]
            for i,k in((t[0],t[1]),(t[1],t[2]),(t[2],t[0])):
                w=(min(i,k),max(i,k))
                if w not in E:
                    d=V[w[1]]-V[w[0]]; s=np.linalg.norm(d); x=e(f"DIRECTION('',({v3(d/s)}))"); x=e(f"VECTOR('',{x},1.)"); p,q=ti(w[0]),ti(w[1]); x=e(f"LINE('',{p[0]},{x})"); E[w]=e(f"EDGE_CURVE('',{p[1]},{q[1]},{x},.T.)")
                O.append(e(f"ORIENTED_EDGE('',*,*,{E[w]},{'.T.' if i==w[0] else '.F.'})"))
            u=(b-a)/np.linalg.norm(b-a); x=e(f"DIRECTION('',({v3(n/l)}))"); y=e(f"DIRECTION('',({v3(u)}))"); x=e(f"AXIS2_PLACEMENT_3D('',{P[t[0]][0]},{x},{y})"); x=e(f"PLANE('',{x})")
            y=e(f"EDGE_LOOP('',({j(O)}))"); y=e(f"FACE_OUTER_BOUND('',{y},.T.)"); A.append(e(f"ADVANCED_FACE('',({y}),{x},.T.)")); n3+=1
        return e(f"MANIFOLD_SOLID_BREP('',{e(f'CLOSED_SHELL({chr(39)*2},({j(A)}))')})") if tutup else e(f"SHELL_BASED_SURFACE_MODEL('',({e(f'OPEN_SHELL({chr(39)*2},({j(A)}))')}))")
    def produk(n,isi):
        p=e(f"PRODUCT('{n}','{n}','',({pc}))"); e(f"PRODUCT_RELATED_PRODUCT_CATEGORY('part','',({p}))"); q=e(f"PRODUCT_DEFINITION_FORMATION('','',{p})"); pd=e(f"PRODUCT_DEFINITION('design','',{q},{dc})"); ps=e(f"PRODUCT_DEFINITION_SHAPE('','',{pd})")
        if isinstance(isi,dict):
            r=e(f"SHAPE_REPRESENTATION('{n}',({ax}),{cx})"); e(f"SHAPE_DEFINITION_REPRESENTATION({ps},{r})")
            for k,b in isi.items():
                cd,cr=produk(k,b); u=e(f"NEXT_ASSEMBLY_USAGE_OCCURRENCE('{k}','{k}','',{pd},{cd},$)"); us=e(f"PRODUCT_DEFINITION_SHAPE('','',{u})"); t=e(f"ITEM_DEFINED_TRANSFORMATION('','',{ax},{ax})")
                rr=e(f"(REPRESENTATION_RELATIONSHIP('','',{cr},{r}) REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION({t}) SHAPE_REPRESENTATION_RELATIONSHIP())"); e(f"CONTEXT_DEPENDENT_SHAPE_REPRESENTATION({rr},{us})")
        else:
            I=[]; padat=True
            for m,c in isi:
                for V,F,t in ringan(m): it=badan(V,F,t); I.append(it); padat&=bool(t); warna(it,c)
            r=e(f"{'ADVANCED_BREP_SHAPE_REPRESENTATION' if padat else 'SHAPE_REPRESENTATION'}('{n}',({j([ax]+I)}),{cx})"); e(f"SHAPE_DEFINITION_REPRESENTATION({ps},{r})")
        return pd,r
    produk('BOTJAH',pohon); e(f"MECHANICAL_DESIGN_GEOMETRIC_PRESENTATION_REPRESENTATION('',({j(hias)}),{cx})")
    with open(o,'w',newline='\n') as h:
        h.write("ISO-10303-21;\nHEADER;\nFILE_DESCRIPTION(('Rakitan BOTJAH'),'2;1');\nFILE_NAME('BOTJAH_rakitan.step','',(''),(''),'rakitan.py','','');\nFILE_SCHEMA(('AUTOMOTIVE_DESIGN { 1 0 10303 214 1 1 1 1 }'));\nENDSEC;\nDATA;\n")
        h.writelines(f'#{i+1}={s};\n' for i,s in enumerate(L)); h.write('ENDSEC;\nEND-ISO-10303-21;\n')
    return n3
if __name__=='__main__':
    glb(D+'/BOTJAH_rakitan.glb'); n=step(D+'/BOTJAH_rakitan.step')
    print(n,'bidang di STEP;',*(f'{x} {os.path.getsize(D+"/BOTJAH_rakitan."+x)/1e6:.1f} MB' for x in('step','glb')))
