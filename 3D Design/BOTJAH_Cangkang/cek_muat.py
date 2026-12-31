"""Uji muat: jarak antar komponen, ruang kabel, dan apakah tiap komponen bisa DIMASUKKAN sesuai urutan rakit. Dipanggil gen_kucing.py."""
import numpy as np
URUT=['lcd','esp32c3','tp4056','mic','getar','baterai','pam','ttpL','ttpR']   # masuk dari belakang cangkang depan
BELAKANG=['speaker','saklar']                                                  # terpasang di cangkang belakang
def periksa(BD,K,dalam):
    rep=[]; n=list(K); J=[(K[a].min_gap(K[b],1.0),a,b) for i,a in enumerate(n) for b in n[:i]]
    print('jarak antar komponen di bawah 0,8 mm:',', '.join(f'{a}-{b} {d:.2f}' for d,a,b in sorted(J) if d<.8))
    isi=sum(m.volume() for m in K.values()); print(f'ruang dalam {dalam.volume()/1000:.1f} cm3, komponen {isi/1000:.1f}, sisa untuk kabel {(dalam.volume()-isi)/1000:.1f} cm3')
    for b,P in BD.items():
        d=P['depan']; ada=d
        print(b,'jarak ke dinding depan:',', '.join(f'{k} {K[k].min_gap(d,2.0):.2f}' for k in URUT))
        for k in URUT:
            jalan=[(0,y,0) for y in(.4,1,2,3,4.5,6,8,10,13,16,20,25,30)]
            if k=='esp32c3': jalan=[(x,0,0) for x in(.5,1,1.5,2,2.5,3)]+[(3,y,0) for _,y,_ in jalan]   # masuk lurus, lalu digeser ke lubang USB
            t=max(((K[k].translate(p)*ada).volume(),p) for p in jalan)
            if t[0]>.3: v=K[k].translate(t[1])*ada; rep.append(f'{b}: {k} TIDAK BISA DIMASUKKAN, terhalang {t[0]:.1f} mm3 saat di {t[1]}, kotak {np.round(v.bounding_box(),1).tolist()}')
            ada=ada+K[k]
        blk=P['belakang']+K['speaker']+K['saklar']; isi_=sum((K[k] for k in URUT[1:]),K['lcd'])
        for y in(0,.5,1,2,3,5,8,12,18,25):
            v=(blk.translate([0,y,0])*isi_).volume()
            if v>.3: rep.append(f'{b}: cangkang belakang terhalang komponen {v:.1f} mm3 saat jarak {y} mm')
    if not rep: print('uji rakit: semua komponen bisa dimasukkan berurutan dan cangkang bisa ditutup')
    return rep
