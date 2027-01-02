"""Diagram kabel untuk PANDUAN_MERAKIT.md, isinya sama dengan code/WIRING.md.  python buat_diagram.py"""
import os
D=os.path.dirname(os.path.abspath(__file__)); M,H,T,O='#d92b2b','#231c42','#6b6385','#e07b00'
W={'5V':M,'3V3':M,'GND':H}
def teks(x,y,s,u=20,w=600,c=H,a='start'): return f'<text x="{x}" y="{y}" font-size="{u}" font-weight="{w}" fill="{c}" text-anchor="{a}">{s}</text>'
def kotak(x,y,w,h,n,ket='',c='#fff'): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="16" fill="{c}" stroke="{H}" stroke-width="2.5"/>'+teks(x+w/2,y+h/2+(0 if ket else 8),n,24,800,a='middle')+(teks(x+w/2,y+h/2+26,ket,16,500,T,'middle') if ket else '')
def garis(c,*p): return f'<polyline points="{" ".join(f"{a},{b}" for a,b in p)}" fill="none" stroke="{c}" stroke-width="5" stroke-linejoin="round"/>'
def titik(x,y,c=H): return f'<circle cx="{x}" cy="{y}" r="8" fill="{c}"/>'
def pad(x,y,n,a): return f'<circle cx="{x}" cy="{y}" r="7" fill="#e5b94a" stroke="{H}" stroke-width="2"/>'+teks(x+(14 if a=="start" else -14 if a=="end" else 0),y+6+(0 if a!="middle" else -18),n,18,700,a=a)
def komp(x,y,w,h,n): return f'<rect x="{x-w/2}" y="{y-h/2}" width="{w}" height="{h}" rx="7" fill="#f3dfb5" stroke="{H}" stroke-width="2.5"/>'+teks(x,y+6,n,17,700,a='middle')
def kap(x,y,n):  # kapasitor pada kabel tegak
    return f'<rect x="{x-18}" y="{y-6}" width="36" height="12" fill="#f6eadb"/><path d="M{x-18} {y-6}h36M{x-18} {y+6}h36" stroke="{H}" stroke-width="5"/>'+teks(x+26,y+6,n,17,700)
def simpan(n,w,h,judul,isi): open(f'{D}/{n}.svg','w',encoding='utf-8',newline='\n').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" font-family="Segoe UI,Roboto,Arial,sans-serif"><rect width="{w}" height="{h}" fill="#f6eadb"/>{teks(40,56,judul,30,800)}{isi}</svg>\n')

# 1. daya
g=''.join([
 garis(M,(300,200),(680,200)),garis(H,(300,260),(680,260)),garis(M,(920,200),(1120,200)),garis(H,(920,260),(1120,260)),
 garis(M,(740,330),(740,500)),garis(H,(860,330),(860,640)),garis('#4a3aba',(300,500),(530,500)),garis(M,(530,500),(1120,500)),garis(H,(860,570),(1120,570)),garis(H,(350,640),(860,640)),
 garis(M,(610,500),(610,200)),garis(H,(350,500),(350,640)),garis(H,(450,500),(450,640)),
 kotak(60,130,240,430,'ESP32-C3','USB-C ada di sini'),kotak(680,150,240,180,'TP4056','pengisi baterai'),kotak(1120,150,260,160,'Baterai LiPo','603040, 3,7 V'),kotak(1120,450,260,170,'PAM8403','penguat suara'),
 komp(740,415,150,44,'SAKLAR'),
 f'<rect x="594" y="345" width="32" height="66" rx="5" fill="#2b2b2f"/><rect x="594" y="352" width="32" height="11" fill="#fff"/>',teks(584,372,'1N5819',18,800,M,'end'),teks(584,394,'garis putih di atas',15,500,T,'end'),
 komp(530,500,76,34,'100k'),komp(350,572,76,34,'100k'),kap(450,572,'100nF'),
 titik(610,200,M),titik(610,500,M),titik(740,500,M),titik(350,500,'#4a3aba'),titik(450,500,'#4a3aba'),titik(860,570),titik(450,640),
 pad(300,200,'5V','end'),pad(300,260,'GND','end'),pad(300,500,'GPIO0','end'),pad(680,200,'IN+','start'),pad(680,260,'IN-','start'),pad(920,200,'B+','end'),pad(920,260,'B-','end'),pad(740,330,'OUT+','middle'),pad(860,330,'OUT-','middle'),
 pad(1120,200,'+','start'),pad(1120,260,'-','start'),pad(1120,500,'5V','start'),pad(1120,570,'GND','start'),
 teks(770,488,'VBAT',18,800,M),teks(660,630,'GND bersama',17,700,T,'middle'),
 teks(40,700,'Titik besar = kabel disambung. Garis yang bersilang tanpa titik tidak bersambung.',17,500,T)])
simpan('kabel_daya',1440,730,'Jalur daya',g)

# 2. sinyal: tiap kaki modul diberi tujuan di ESP32
def label(x,y,t):
    c={'5V':M,'3V3':M,'GND':H}.get(t,'#4a3aba'); w=34+11*len(t); return f'<rect x="{x}" y="{y-16}" width="{w}" height="32" rx="16" fill="{c}"/>'+teks(x+w/2,y+6,t,17,700,'#fff','middle')
def kartu(x,y,n,ket,pin,w=330):
    s=f'<rect x="{x}" y="{y}" width="{w}" height="{82+40*len(pin)}" rx="18" fill="#fff"/>'+teks(x+22,y+38,n,22,800)+teks(x+22,y+60,ket,15,500,T)
    for i,(a,b) in enumerate(pin):
        q=y+96+40*i; s+=f'<circle cx="{x+30}" cy="{q-6}" r="7" fill="#e5b94a" stroke="{H}" stroke-width="2"/>'+teks(x+48,q,a,18,700)+garis('#d9cbb8',(x+150,q-6),(x+180,q-6))+label(x+186,q-6,b)
    return s
g=kartu(40,90,'LCD GC9A01','konektor menghadap ke bawah',[('VCC','3V3'),('GND','GND'),('SCL','GPIO6'),('SDA','GPIO7'),('DC','GPIO2'),('CS','GND'),('RST','GPIO21')])
g+=kartu(400,90,'Mic INMP441','papan bulat',[('VDD','3V3'),('GND','GND'),('SCK','GPIO8'),('WS','GPIO9'),('SD','GPIO20'),('L/R','GND')])
g+=kartu(760,90,'TTP223 kiri','telinga kiri dilihat dari depan',[('VCC','3V3'),('GND','GND'),('OUT','GPIO1')])+kartu(760,310,'TTP223 kanan','telinga kanan dilihat dari depan',[('VCC','3V3'),('GND','GND'),('OUT','GPIO3')])
g+=kartu(1120,90,'Sensor getar','SW-18010P, tanpa arah',[('kaki 1','GPIO4'),('kaki 2','GND')])+kartu(1120,270,'Lainnya','lihat gambar daya dan suara',[('baterai','GPIO0'),('suara','GPIO5')])
g+=f'<rect x="330" y="560" width="830" height="190" rx="18" fill="#1f1d26"/><rect x="296" y="610" width="90" height="90" rx="14" fill="#c9ccd2" stroke="{H}" stroke-width="2.5"/>'+teks(341,662,'USB',18,800,a='middle')+teks(745,664,'ESP32-C3 Super Mini',24,800,'#fff','middle')
for i,(a,b) in enumerate(zip('5V GND 3V3 4 3 2 1 0'.split(),'5 6 7 8 9 10 20 21'.split())):
    x=440+92*i
    for q,n,dy in((582,a,32),(728,b,-20)): g+=f'<circle cx="{x}" cy="{q}" r="9" fill="#e5b94a"/>'+teks(x,q+dy,n,17,700,'#fff','middle')
g+=teks(40,800,'Di papan tertulis 6, di panduan ini disebut GPIO6. Urutan kaki modul bisa berbeda: ikuti tulisan di papannya. GPIO10 kosong, kecuali LCD-nya punya kaki BLK.',17,500,T)
simpan('kabel_sinyal',1490,830,'Kaki tiap modul dan tujuannya di ESP32-C3',g)

# 3. suara
g=''.join([garis('#4a3aba',(270,170),(1010,170)),garis(H,(560,170),(560,340)),garis(H,(700,170),(700,340)),garis(H,(560,340),(1010,340)),garis(M,(1250,170),(1400,170)),garis(H,(1250,250),(1400,250)),
 kotak(50,110,220,120,'')+teks(68,178,'ESP32-C3',22,800),kotak(1010,110,240,260,'PAM8403'),f'<circle cx="1470" cy="210" r="78" fill="#2b2b2f"/><circle cx="1470" cy="210" r="38" fill="#8b8f98"/>',teks(1470,320,'Speaker 8 ohm',20,800,a='middle'),
 komp(420,170,90,38,'10k'),komp(560,255,80,36,'1k'),kap(700,255,'22nF'),
 '<rect x="834" y="150" width="12" height="40" fill="#f6eadb"/><path d="M834 150v40M846 150v40" stroke="#231c42" stroke-width="5"/>',teks(840,138,'1uF',17,700,a='middle'),
 titik(560,170,'#4a3aba'),titik(700,170,'#4a3aba'),titik(700,340),pad(270,170,'GPIO5','end'),pad(1010,170,'L-IN','start'),pad(1010,340,'GND','start'),pad(1250,170,'L+','end'),pad(1250,250,'L-','end'),
 teks(50,420,'L- bukan GND: jangan disambung ke GND. Saluran R dibiarkan kosong.',17,500,T)])
simpan('kabel_suara',1600,450,'Saringan suara',g)
