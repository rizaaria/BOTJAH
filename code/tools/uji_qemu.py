"""Jalankan firmware env:uji di emulator ESP32-C3 dan simpan tangkapan layarnya.
   pio run -e uji
   python tools/uji_qemu.py <qemu-system-riscv32.exe> <folder hasil>      butuh pillow + esptool (ikut PlatformIO)
QEMU: https://github.com/espressif/qemu/releases (qemu-riscv32-softmmu)"""
import os, sys, subprocess, threading
from PIL import Image, ImageDraw
Q,O=sys.argv[1:3]; R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); B=R+'/.pio/build/uji/'; os.makedirs(O,exist_ok=True)
f=bytearray(b'\xff'*4*1024*1024)
for a,n in((0,'bootloader.bin'),(0x8000,'partitions.bin'),(0x10000,'firmware.bin')): d=open(B+n,'rb').read(); f[a:a+len(d)]=d
boot=os.path.expanduser('~/.platformio/packages/framework-arduinoespressif32/tools/partitions/boot_app0.bin'); d=open(boot,'rb').read(); f[0xe000:0xe000+len(d)]=d
def jalan(bagian,S,log):       # 1 = dasar, 2 = update firmware, 3 = koneksi, janji, wajah
    F=f'{O}/flash{bagian}.bin'; g=bytearray(f); g[0x3FFFF0]=bagian; open(F,'wb').write(g)
    p=subprocess.Popen([Q,'-nographic','-machine','esp32c3','-drive',f'file={F},if=mtd,format=raw','-serial','mon:stdio'],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,stdin=subprocess.DEVNULL)
    t=threading.Timer(150,p.kill); t.start(); nama=None; data=''
    for l in p.stdout:
        l=l.decode('latin1').strip()
        if l.startswith('FOTO '): nama=l[5:]; data=''
        elif l=='AKHIR' and nama:
            px=[]
            for i in range(0,len(data)//8*8,8): c=int(data[i+4:i+8],16); px+=[((c>>11)*255//31,(c>>5&63)*255//63,(c&31)*255//31)]*int(data[i:i+4],16)
            im=Image.new('RGB',(240,240)); im.putdata(px[:57600]); S.append((nama,im,len(px)==57600)); nama=None
        elif nama: data+=l
        else:
            log.append(l)
            if l.startswith('SELESAI'): break
            if 'Guru Meditation' in l: log+=[p.stdout.readline().decode('latin1').strip() for _ in range(25)]; break
    t.cancel(); p.kill()
H=[([],[]),([],[]),([],[])]; T=[threading.Thread(target=jalan,args=(i+1,*h)) for i,h in enumerate(H)]; [x.start() for x in T]; [x.join() for x in T]
S=[x for h in H for x in h[0]]; [print(l) for h in H for l in h[1]]; ok=all(any(l.startswith('SELESAI') and l.endswith('gagal=0') for l in h[1]) for h in H)
K=7; W=Image.new('RGB',(K*256,max(1,-(-len(S)//K))*272),'#8a8f98'); m=Image.new('L',(240,240)); ImageDraw.Draw(m).ellipse((0,0,239,239),fill=255)
for i,(n,im,u) in enumerate(S): x,y=i%K*256+8,i//K*272+6; W.paste(im,(x,y),m); ImageDraw.Draw(W).text((x+70,y+244),n+('' if u else ' RUSAK'),fill='white')
W.save(O+'/layar.png'); print(len(S),'layar ->',O+'/layar.png'); sys.exit(0 if ok and all(u for _,_,u in S) else 1)
