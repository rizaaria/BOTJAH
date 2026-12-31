"""Ekspresi kucing BOTJAH untuk LCD bulat 240x240. python gen_ekspresi.py -> svg/*.svg, png/*.png, preview.png (butuh pillow + Edge/Chrome)"""
import os, math, subprocess, tempfile, sys
from PIL import Image
D=os.path.dirname(os.path.abspath(__file__))
KU,AB,HI,PU,PI,PI2,GE,ME,BI='#FFDD1C','#4A4A50','#060608','#FFFFFF','#FF4F7B','#FF8FB0','#8A2348','#FF2E3A','#6CC8FF'
LX,RX,EY=70,170,102
n=[0]
def el(x,y,rx,ry,f,s='none',w=0,rot=0,x2=''): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{f}" stroke="{s}" stroke-width="{w}" transform="rotate({rot} {x} {y})" {x2}/>'
def ga(d,c=PU,w=4,f='none'): return f'<path d="{d}" fill="{f}" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def bintang(x,y,r,c=KU): k=r*.2; return f'<path d="M{x} {y-r}Q{x+k} {y-k} {x+r} {y}Q{x+k} {y+k} {x} {y+r}Q{x-k} {y+k} {x-r} {y}Q{x-k} {y-k} {x} {y-r}Z" fill="{c}"/>'
def hati(x,y,r,c=PI,s='none',w=0): return f'<path d="M{x} {y+r*.95}C{x-r*1.7} {y-r*.1} {x-r*.9} {y-r*1.25} {x} {y-r*.42}C{x+r*.9} {y-r*1.25} {x+r*1.7} {y-r*.1} {x} {y+r*.95}Z" fill="{c}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round"/>'
def teks_z(x,y,k,w): return ga(f'M{x} {y}h{k}l{-k} {k}h{k}',PU,w)
def mata(cx,cy=EY,rx=33,ry=35,dx=0,dy=0,p=1.,lid=None,bawah=None,kilau=True,rot=0,isi=''):
    """dx,dy arah lirikan; p besar pupil; lid=(y kiri,y kanan) kelopak atas; bawah = pipi menekan mata dari bawah"""
    n[0]+=1; i=n[0]; o=f'<clipPath id="c{i}"><ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" transform="rotate({rot} {cx} {cy})"/></clipPath><g clip-path="url(#c{i})">'
    o+=el(cx,cy,rx,ry,KU,rot=rot)
    if isi: o+=isi
    else:
        px,py=cx+dx,cy+dy; o+=el(px,py,27*p,30*p,AB)+el(px,py+1,23*p,26.5*p,HI)
        if kilau: o+=el(px-8*p,py-11*p,8.5*p,9.5*p,PU)+el(px+9*p,py+11*p,4*p,4.4*p,PU)
    o+='</g>'+el(cx,cy,rx,ry,'none',PU,3.5,rot)
    a,b=cx-rx-6,cx+rx+6
    if lid:
        o+=f'<path d="M{a} {cy-ry-8}H{b}V{lid[1]}Q{cx} {(lid[0]+lid[1])/2-5} {a} {lid[0]}Z" fill="#000"/>'
        h=lambda y:rx*math.sqrt(max(.05,1-((y-cy)/ry)**2)); x0,x1=cx-h(lid[0])-1,cx+h(lid[1])+1
        o+=ga(f'M{x0:.1f} {lid[0]}Q{cx} {(lid[0]+lid[1])/2-5} {x1:.1f} {lid[1]}',PU,5)
    if bawah:
        h=rx*math.sqrt(max(.05,1-((bawah-cy)/ry)**2)); o+=f'<path d="M{a} {cy+ry+8}H{b}V{bawah+2}Q{cx} {bawah-14} {a} {bawah+2}Z" fill="#000"/>'+ga(f'M{cx-h:.1f} {bawah}Q{cx} {bawah-14} {cx+h:.1f} {bawah}',PU,4)
    return o
def lengkung(cx,cy=EY+6,w=27,t=24,c=PU): return ga(f'M{cx-w} {cy}Q{cx} {cy-2*t} {cx+w} {cy}',c,7)          # ^ ^
def pejam(cx,cy=EY+4,w=27,t=15): return ga(f'M{cx-w} {cy}Q{cx} {cy+2*t} {cx+w} {cy}',PU,6)+ga(f'M{cx-w+4} {cy+9}l-7 6M{cx+w-4} {cy+9}l7 6',PU,4)
def hidung(x=120,y=139,k=1): return f'<path d="M{x-9*k} {y-5*k}Q{x} {y-10*k} {x+9*k} {y-5*k}Q{x+10*k} {y+1*k} {x} {y+7*k}Q{x-10*k} {y+1*k} {x-9*k} {y-5*k}Z" fill="{PI}" stroke="{PU}" stroke-width="1.5"/>'
def omega(x=120,y=148,w=15,t=11): return ga(f'M{x-2*w} {y+1}Q{x-1.6*w} {y+t+5} {x-w} {y+t+1}Q{x-2} {y+t-3} {x} {y-1}Q{x+2} {y+t-3} {x+w} {y+t+1}Q{x+1.6*w} {y+t+5} {x+2*w} {y+1}',PU,4)
def cemberut(x=120,y=148): return ga(f'M{x} {y-1}V{y+9}M{x-19} {y+21}Q{x-13} {y+9} {x} {y+9}Q{x+13} {y+9} {x+19} {y+21}',PU,4)
def buka(x=120,y=151,w=19,h=30):
    n[0]+=1; i=n[0]; d=f'M{x-w} {y}Q{x} {y+7} {x+w} {y}Q{x+w+1} {y+h} {x} {y+h}Q{x-w-1} {y+h} {x-w} {y}Z'
    return f'<clipPath id="c{i}"><path d="{d}"/></clipPath>'+ga(d,PU,4,GE)+f'<g clip-path="url(#c{i})">'+el(x,y+h,w*.8,h*.42,PI)+f'<path d="M{x-w+3} {y}l4 8l4 -7zM{x+w-3} {y}l-4 8l-4 -7z" fill="#fff"/></g>'+ga(d,PU,4)+ga(f'M{x} {y-6}V{y+3}M{x-w-6} {y-2}Q{x-w} {y+2} {x-w} {y}M{x+w+6} {y-2}Q{x+w} {y+2} {x+w} {y}',PU,4)
def bulat(x=120,y=164,rx=9,ry=12): return el(x,y,rx,ry,GE,PU,4)+el(x,y+ry*.5,rx*.55,ry*.35,PI)
def kumis(a=0,y=0):
    o=''
    for s in(-1,1):
        for y0,y1,x0,x1 in((148,142,72,101),(158,159,73,102),(168,176,70,95)): o+=ga(f'M{120+s*x0} {y0+y}L{120+s*x1} {y1+y+a}',PU,2.6)
    return o
def pipi(c=PI2,o=.75,y=148): return el(58,y,14,7.5,c,x2=f'opacity="{o}"')+el(182,y,14,7.5,c,x2=f'opacity="{o}"')
def spiral(cx,cy,s=1):
    p=[(cx+s*r*math.cos(a),cy+r*math.sin(a)) for k in range(90) for a,r in[(k*.2,1+k*.29)]]; return ga('M'+'L'.join(f'{x:.1f} {y:.1f}' for x,y in p),HI,4)
def alis(l,r): return ga(f'M{l[0]} {l[1]}Q{(l[0]+l[2])/2} {l[4]} {l[2]} {l[3]}',PU,5)+ga(f'M{240-l[0]} {l[1]}Q{240-(l[0]+l[2])/2} {l[4]} {240-l[2]} {l[3]}',PU,5) if r is None else ''
def cabang(x,y,k=1):
    return f'<g transform="translate({x} {y}) scale({k})">'+ga('M-4 -20Q-3 -5 -20 -4M4 -20Q3 -5 20 -4M-20 5Q-4 4 -4 20M20 5Q4 4 4 20',ME,6)+'</g>'
def tetes(x,y,k=1,c=BI): return f'<path d="M{x} {y-9*k}Q{x+8*k} {y+2*k} {x} {y+8*k}Q{x-8*k} {y+2*k} {x} {y-9*k}Z" fill="{c}" stroke="#fff" stroke-width="1.5"/>'
def ombak(x,y,s): return ''.join(ga(f'M{x+s*k*9} {y-6-k*6}Q{x+s*(k*9+6+k*2)} {y} {x+s*k*9} {y+6+k*6}',BI,4) for k in range(3))
EX={
'01_santai':  (kumis()+mata(LX)+mata(RX)+pipi()+hidung()+omega(),'Santai'),
'02_senang':  (kumis(-5)+lengkung(LX)+lengkung(RX)+pipi(o=1)+hidung()+omega(w=17),'Senang'),
'03_girang':  (kumis(-9)+mata(LX,rx=35,ry=37,p=1.08)+mata(RX,rx=35,ry=37,p=1.08)+bintang(120,52,17)+bintang(98,34,8)+bintang(143,33,8)+pipi(o=1,y=152)+hidung()+buka(),'Sangat senang'),
'04_sedih':   (kumis(12)+mata(LX,cy=106,dy=5,p=1.02)+mata(RX,cy=106,dy=5,p=1.02)+alis((36,66,80,50,62),None)+el(56,134,8,6,BI)+el(184,134,8,6,BI)+tetes(56,152,1.15)+hidung()+cemberut(),'Sedih'),
'05_marah':   (kumis(-3)+mata(LX,p=.72,dx=5,dy=4,lid=(80,101))+mata(RX,p=.72,dx=-5,dy=4,lid=(101,80))+cabang(120,48)+hidung()+ga('M96 166L104 158L112 166L120 158L128 166L136 158L144 166',PU,4),'Marah'),
'06_kesal':   (kumis(4)+mata(LX,dx=9,dy=12,p=.85,lid=(97,97))+mata(RX,dx=9,dy=12,p=.85,lid=(97,97))+hidung()+ga('M120 147V153M102 163Q112 154 121 160T140 158',PU,4),'Kesal'),
'07_pusing':  (kumis(8)+mata(LX,isi=spiral(LX,EY))+mata(RX,isi=spiral(RX,EY,-1))+bintang(76,42,9)+bintang(120,30,11)+bintang(164,42,9)+hidung()+ga('M96 164Q102 154 108 162T120 162T132 162T144 160',PU,4),'Pusing'),
'08_bingung': (kumis(3)+mata(LX,rx=35,ry=37,dx=3,dy=-6,p=.95)+mata(RX,cy=106,rx=29,ry=28,dx=2,dy=-6,p=.75)+ga('M108 40Q109 26 122 27Q135 29 131 41Q128 49 121 53V60',PU,7)+el(121,73,4.5,4.5,PU)+hidung()+bulat(x=126,y=161,rx=7,ry=7),'Bingung'),
'09_ngantuk': (kumis(9)+mata(LX,dy=17,lid=(110,107))+mata(RX,dy=17,lid=(107,110))+hidung()+bulat(y=167,rx=14,ry=17)+teks_z(150,42,14,4.5)+teks_z(132,62,8,3.5),'Ngantuk'),
'10_tidur':   (kumis(8)+pejam(LX)+pejam(RX)+pipi()+hidung()+omega(w=11,t=8)+teks_z(130,56,10,4)+teks_z(147,36,14,5)+el(136,150,11,11,BI,PU,2,x2='opacity=".85"')+el(132,146,3,3,PU),'Tidur'),
'11_sayang':  (kumis(-6)+hati(LX,EY,31,PI,PU,3.5)+hati(RX,EY,31,PI,PU,3.5)+el(LX-13,EY-11,6,8,PU,rot=30)+el(RX-13,EY-11,6,8,PU,rot=30)+hati(120,48,12,PI2)+hati(144,34,7,PI2)+pipi(o=1,y=152)+hidung()+omega(w=16),'Sayang'),
'12_pesan':   (kumis(-4)+mata(LX,dy=-7,dx=6)+mata(RX,dy=-7,dx=-6)+f'<rect x="94" y="28" width="52" height="36" rx="7" fill="{PI2}" stroke="#fff" stroke-width="3.5"/>'+ga('M97 33L120 50L143 33',PU,3.5)+pipi()+hidung()+bulat(y=161,rx=8,ry=8),'Ada pesan'),
'13_dengar':  (kumis()+mata(LX,cy=106,dy=-3)+mata(RX,cy=106,dy=-3)+f'<rect x="111" y="24" width="18" height="29" rx="9" fill="{PI}" stroke="#fff" stroke-width="3"/>'+ga('M103 43Q104 60 120 60Q136 60 137 43M120 60V68',PU,3.5)+ombak(90,42,-1)+ombak(150,42,1)+hidung()+omega(w=12,t=8),'Mendengar'),
'14_bicara':  (kumis(-3)+mata(LX)+mata(RX)+pipi()+hidung()+buka(w=15,h=21)+ga('M166 186l10 7M158 196l6 10M172 174l12 1',PU,3.5),'Berbicara'),
'15_kedip':   (kumis(-6)+mata(LX)+ga(f'M196 86L150 103L196 119',PU,7)+bintang(208,72,10)+pipi(o=1)+hidung()+omega()+f'<path d="M112 164Q113 180 121 180Q129 180 129 164Q124 163 120 158Q117 163 112 164Z" fill="{PI}" stroke="#fff" stroke-width="2.5"/>','Kedip'),
'16_malu':    (kumis(2)+mata(LX,dx=-7,dy=8,p=.95,bawah=128)+mata(RX,dx=-7,dy=8,p=.95,bawah=128)+pipi(PI,.95,146)+''.join(ga(f'M{x} 150l5 -9',PU,2.5) for x in(48,56,64,172,180,188))+hidung(y=141)+ga('M108 160Q114 153 120 160T132 160',PU,4)+hati(120,50,10,PI2),'Malu'),
'17_kaget':   (kumis(-10)+mata(LX,rx=36,ry=39,p=.5)+mata(RX,rx=36,ry=39,p=.5)+ga('M120 24V48',ME,9)+el(120,63,5,5,ME)+hidung(y=141)+bulat(y=170,rx=12,ry=16),'Kaget'),
'18_lapar':   (kumis(-4)+mata(LX,dy=5,p=1.05)+mata(RX,dy=5,p=1.05)+f'<g transform="translate(120 44)"><path d="M-22 0Q-6 -17 12 -2L25 -12Q21 0 25 12L12 2Q-6 17 -22 0Z" fill="{BI}" stroke="#fff" stroke-width="3" stroke-linejoin="round"/><circle cx="-10" cy="-2" r="2.6" fill="#060608"/></g>'+pipi()+hidung()+omega(w=16)+f'<path d="M141 163Q149 176 145 182Q139 186 136 180Q134 172 137 164Z" fill="{BI}" stroke="#fff" stroke-width="2"/>','Lapar'),
'19_minum':   (kumis(-5)+lengkung(LX)+lengkung(RX)+pipi(o=1)+hidung()+bulat(y=159,rx=7,ry=6)+ga('M97 178L102 218Q102 220 105 220H135Q138 220 138 218L143 178',PU,3.5,HI)+ga('M120 161V215',PI2,5),'Minum'),   # airnya digambar firmware/aplikasi
}
def svg(b,s=240): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{s}" height="{s}" viewBox="0 0 240 240"><circle cx="120" cy="120" r="120" fill="#000"/><g transform="translate(0 7)">{b}</g></svg>'
if __name__=='__main__':
    for d in('svg','png'): os.makedirs(f'{D}/{d}',exist_ok=True)
    for k,(b,_) in EX.items(): open(f'{D}/svg/{k}.svg','w').write(svg(b))
    W,Hh=1640,24+-(-len(EX)//6)*312
    t='<style>body{margin:0;background:#F6EBDD;font:600 21px Segoe UI;color:#5a4636;text-align:center}div{position:absolute;width:240px}</style>'
    for i,(k,(b,nm)) in enumerate(EX.items()): t+=f'<div style="left:{28+i%6*268}px;top:{24+i//6*312}px">{svg(b)}<br>{nm}</div>'
    tmp=tempfile.mkdtemp(); f=tmp+'/a.html'; open(f,'w',encoding='utf8').write('<meta charset=utf8>'+t)
    ex=next(p for p in(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',r'C:\Program Files\Google\Chrome\Application\chrome.exe') if os.path.exists(p))
    subprocess.run([ex,'--headless=new','--disable-gpu',f'--user-data-dir={tmp}/u',f'--window-size={W},{Hh}','--hide-scrollbars',f'--screenshot={D}/preview.png','file:///'+f.replace('\\','/')],capture_output=True,timeout=60)
    im=Image.open(f'{D}/preview.png').convert('RGB'); m=Image.new('L',(960,960)); from PIL import ImageDraw; ImageDraw.Draw(m).ellipse((0,0,959,959),fill=255); m=m.resize((240,240))
    for i,k in enumerate(EX):
        x,y=28+i%6*268,24+i//6*312; o=Image.new('RGB',(240,240)); o.paste(im.crop((x,y,x+240,y+240)),(0,0),m); o.save(f'{D}/png/{k}.png')
    print(im.size,len(EX))
