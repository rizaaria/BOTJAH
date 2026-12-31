"""Ubah ekspresi SVG (Ekspresi/lcd_kucing) menjadi src/display/faces_data.cpp.
   python tools/gen_wajah.py      butuh pillow + Edge/Chrome. Jalankan lagi bila ekspresi diubah.
Format: palet 128 warna RGB565 bersama; tiap gambar punya kotak x,y,w,h dan data RLE:
byte < 0x80 = satu piksel warna itu; byte >= 0x80 = ulang (b & 0x7F) + 2 kali warna di byte berikutnya."""
import os, sys, math, subprocess, tempfile
from PIL import Image, ImageChops
D=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(D); SRC=os.path.join(ROOT,'..','Ekspresi','lcd_kucing','gen_ekspresi.py')
teks=open(SRC,encoding='utf8').read().split("if __name__=='__main__':")[0]
def muat(tambahan=''):
    a,b=teks.split('\nEX={',1); g={'__file__':os.path.abspath(SRC),'__name__':'ekspresi'}; exec(a+'\n'+tambahan+'\nEX={'+b,g); return g
KEDIP='''
_mata=mata
def mata(cx,cy=EY,*a,isi='',**k):
    if isi: return _mata(cx,cy,*a,isi=isi,**k)
    return ga(f'M{cx-27} {cy+2}Q{cx} {cy+20} {cx+27} {cy+2}',PU,6)
'''
LIRIK='''
_mata=mata
def mata(cx,cy=EY,*a,dx=0,**k): return _mata(cx,cy,*a,dx=dx+(%d),**k)
'''
dasar=muat(); kedip=muat(KEDIP); kiri=muat(LIRIK%-9); kanan=muat(LIRIK%9); nama=list(dasar['EX']); N=len(nama)
svg=[dasar['svg'](dasar['EX'][n][0],480) for n in nama]+[kedip['svg'](kedip['EX'][n][0],480) for n in nama]+[g['svg'](g['EX'][nama[0]][0],480) for g in(kiri,kanan)]
def potret(svg):
    tmp=tempfile.mkdtemp(); K=8; W,H=K*480,math.ceil(len(svg)/K)*480
    # id clipPath harus unik per gambar
    isi=''.join(f'<div style="left:{i%K*480}px;top:{i//K*480}px">'+s.replace('id="c',f'id="g{i}c').replace('url(#c',f'url(#g{i}c')+'</div>' for i,s in enumerate(svg))
    open(tmp+'/a.html','w',encoding='utf8').write('<meta charset=utf8><style>body{margin:0;background:#000}div{position:absolute}svg{display:block}</style>'+isi)
    ex=next(p for p in(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',r'C:\Program Files\Google\Chrome\Application\chrome.exe') if os.path.exists(p))
    subprocess.run([ex,'--headless=new','--disable-gpu',f'--user-data-dir={tmp}/u',f'--window-size={W},{H}','--hide-scrollbars',f'--screenshot={tmp}/o.png','file:///'+tmp.replace('\\','/')+'/a.html'],capture_output=True,timeout=90)
    im=Image.open(tmp+'/o.png').convert('RGB'); assert im.size==(W,H),im.size
    return [im.crop((i%K*480,i//K*480,i%K*480+480,i//K*480+480)).resize((240,240),Image.BOX) for i in range(len(svg))]
G=potret(svg)
semua=Image.new('RGB',(240,240*len(G)))
for i,g in enumerate(G): semua.paste(g,(0,240*i))
q=semua.quantize(128,method=Image.MEDIANCUT,kmeans=3,dither=0); pal=q.getpalette()[:384]; pal+=[0]*(384-len(pal))
P=[q.crop((0,240*i,240,240*i+240)) for i in range(len(G))]
def rle(b):
    o=bytearray(); i=0
    while i<len(b):
        n=1
        while i+n<len(b) and b[i+n]==b[i] and n<129: n+=1
        if n>1: o+=bytes([0x80|(n-2),b[i]])
        else: o.append(b[i])
        i+=n
    return bytes(o)
data=bytearray(); entri=[]
def tambah(im,box):
    if box is None: entri.append((0,0,0,0,0,0)); return
    d=rle(im.crop(box).tobytes()); entri.append((box[0],box[1],box[2]-box[0],box[3]-box[1],len(data),len(d))); data.extend(d)
hitam=Image.new('RGB',(240,240))
for i in range(N): tambah(P[i],G[i].getbbox())
for i in range(N): tambah(P[N+i],ImageChops.difference(P[i].convert('RGB'),P[N+i].convert('RGB')).getbbox())
for i in(2*N,2*N+1): tambah(P[i],ImageChops.difference(P[0].convert('RGB'),P[i].convert('RGB')).getbbox())
c565=lambda r,g,b:(r>>3)<<11|(g>>2)<<5|b>>3
hx=lambda L,f,n:',\n'.join('  '+','.join(f%v for v in L[i:i+n]) for i in range(0,len(L),n))
open(ROOT+'/src/display/faces_data.cpp','w',encoding='utf8',newline='\n').write('// Dibuat oleh tools/gen_wajah.py - jangan diedit manual\n#include "faces_data.h"\n\nconst uint16_t FACE_PALETTE[128] = {\n'
 +hx([c565(*pal[i*3:i*3+3]) for i in range(128)],'0x%04X',12)+'\n};\n\nconst FaceImage FACE_IMAGES[FACE_IMAGE_COUNT] = {\n'+'\n'.join('  {%d,%d,%d,%d,%d,%d},'%e for e in entri)+'\n};\n\nconst uint8_t FACE_DATA[] = {\n'+hx(data,'%d',40)+'\n};\n')
open(ROOT+'/src/display/faces_data.h','w',encoding='utf8',newline='\n').write(f'''// Dibuat oleh tools/gen_wajah.py - jangan diedit manual
#ifndef FACES_DATA_H
#define FACES_DATA_H
#include <stdint.h>

struct FaceImage {{ uint8_t x, y, w, h; uint32_t offset, length; }};   // w == 0 -> tidak ada gambar

// 0-{N-1}  : wajah penuh, urut FaceExpressionType
// {N}-{2*N-1} : potongan mata berkedip untuk wajah yang sama
// {2*N},{2*N+1} : wajah santai melirik kiri / kanan
#define FACE_BLINK_FIRST {N}
#define FACE_LOOK_LEFT   {2*N}
#define FACE_LOOK_RIGHT  {2*N+1}
#define FACE_IMAGE_COUNT {2*N+2}

extern const uint16_t  FACE_PALETTE[128];
extern const FaceImage FACE_IMAGES[FACE_IMAGE_COUNT];
extern const uint8_t   FACE_DATA[];

#endif
''')
if len(sys.argv)>1:
    m=Image.new('RGB',(8*240,5*240))
    for i,p in enumerate(P): m.paste(p.convert('RGB'),(i%8*240,i//8*240))
    m.save(sys.argv[1])
print(len(data)//1024,'KB; hitam =',P[0].getpixel((0,0)),pal[P[0].getpixel((0,0))*3:][:3])
