"""Tanda tangani firmware dan masukkan ke ../pembaruan supaya bisa dikirim aplikasi lewat Bluetooth.
   1. naikkan FIRMWARE_VERSION di include/config.h, lalu: pio run
   2. python tools/rilis_firmware.py "Catatan singkat untuk pengguna" "Short note in English"
   3. commit dan push folder pembaruan/
Pakai Python milik PlatformIO: ~/.platformio/penv/Scripts/python.exe

KUNCI: code/kunci-firmware.pem dibuat sekali. Rahasia dan wajib dicadangkan: bila hilang, alat yang sudah
beredar hanya bisa diperbarui lewat kabel USB. Bila bocor, orang lain bisa membuat firmware yang diterima alat."""
import hashlib, json, os, re, struct, sys
from cryptography.hazmat.primitives import hashes, serialization as ser
from cryptography.hazmat.primitives.asymmetric import ec, utils
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); K=R+'/kunci-firmware.pem'; H=R+'/src/system/OtaKey.h'; P=os.path.dirname(R)+'/pembaruan'

def publik(k): return k.public_key().public_bytes(ser.Encoding.X962, ser.PublicFormat.UncompressedPoint)
def kepala(k, mayor, minor, isi):
    h=b'BJFW'+bytes([1,mayor,minor,0])+struct.pack('<I',len(isi))+hashlib.sha256(isi).digest()
    r,s=utils.decode_dss_signature(k.sign(h, ec.ECDSA(hashes.SHA256()))); return h+r.to_bytes(32,'big')+s.to_bytes(32,'big')
def c_array(b): return ',\n    '.join(', '.join(f'0x{x:02X}' for x in b[i:i+16]) for i in range(0,len(b),16))
def buat_kunci():
    if os.path.exists(H): sys.exit(f'{K} tidak ada, padahal alat sudah memakai kuncinya. Kembalikan dari cadangan.')
    k=ec.generate_private_key(ec.SECP256R1())
    with open(K,'xb') as f: f.write(k.private_bytes(ser.Encoding.PEM, ser.PrivateFormat.PKCS8, ser.NoEncryption()))
    open(H,'w',newline='\n').write('#pragma once\n#include <stdint.h>\n// Kunci publik (boleh dilihat siapa pun). Pasangannya kunci-firmware.pem, lihat tools/rilis_firmware.py\n'
        'static const uint8_t OTA_PUBLIC_KEY[65] = {\n    '+c_array(publik(k))+'};\n')
    print('Kunci baru dibuat:',K,'-> CADANGKAN')

def main():
    if not os.path.exists(K): buat_kunci()
    if '--kunci' in sys.argv: return
    k=ser.load_pem_private_key(open(K,'rb').read(),None)
    if bytes(int(x,16) for x in re.findall(r'0x([0-9A-F]{2})',open(H).read()))!=publik(k): sys.exit('Kunci tidak cocok dengan src/system/OtaKey.h')
    v=re.search(r'FIRMWARE_VERSION\s+"(\d+)\.(\d+)"',open(R+'/include/config.h',encoding='utf-8').read()); n=f'{v[1]}.{v[2]}'
    isi=open(R+'/.pio/build/botjah/firmware.bin','rb').read()
    if f'--- BOTJAH {n} ---'.encode() not in isi: sys.exit(f'firmware.bin bukan versi {n}. Jalankan pio run dulu.')
    if publik(k) not in isi: sys.exit('firmware.bin memakai kunci lain. Jalankan pio run dulu.')
    j=P+'/katalog.json'; kat=json.load(open(j,encoding='utf-8')); lama=kat.get('firmware') or {}
    nama=f'firmware-{n}.bin'; teks=[a for a in sys.argv[1:] if not a.startswith('--')]; sama=lama if lama.get('versi')==n else {}
    catatan,en=(teks+['',''])[:2] if teks else (sama.get('catatan',''),sama.get('catatan_en',''))
    open(f'{P}/{nama}','wb').write(kepala(k,int(v[1]),int(v[2]),isi)+isi)
    kat['firmware']={'versi':n,'berkas':nama,'catatan':catatan,**({'catatan_en':en} if en else {})}
    open(j,'w',encoding='utf-8',newline='\n').write(json.dumps(kat,ensure_ascii=False,indent=2)+'\n')
    if lama.get('berkas') not in (None,nama) and os.path.exists(f"{P}/{lama['berkas']}"): print('Berkas lama boleh dihapus:',lama['berkas'])
    print(f'Siap: pembaruan/{nama} ({len(isi)/1024:.0f} KB)')
if __name__=='__main__': main()
