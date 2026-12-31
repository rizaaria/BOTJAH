import numpy as np, itertools
from scipy.optimize import minimize
# x0,x1,y0,y1,z0,z1   (y=0 = bidang dalam muka depan, +y ke belakang)
def b(cx,cy,cz,sx,sy,sz): return (cx-sx/2,cx+sx/2,cy-sy/2,cy+sy/2,cz-sz/2,cz+sz/2)
SX=20.3; YS=3.6; SZ=16.9; YSH=YS+4.8+5.9
FULL={
'lcd':b(0,1.6,20,47.7,3.2,31),
'baterai':b(0,YS+17,4.2,50,34,8.4),
'servoL':b(-SX,YS+4.8+11.35,SZ+11.35,12.2,22.7,22.7),'servoR':b(SX,YS+4.8+11.35,SZ+11.35,12.2,22.7,22.7),
'flangeL':b(-SX,YS+16.15,SZ+17.2,12.2,32.3,2.6),'flangeR':b(SX,YS+16.15,SZ+17.2,12.2,32.3,2.6),
'esp32':b(-2,38+3.4,21.6,49.3,6.8,25.9),
'rtc':b(0,YS+17,14,27.5,28.5,10),
'pam':b(0,YS+10,21.2,21.5,18,3.4),
'adxl':b(0,YS+9,26.5,20.4,16,3.2),'lvl':b(-SX,YS+8.5,11,12.7,15.3,3.2),
'mic':b(0,7.3,38.6,14.2,14.2,2.6),'speaker':b(0,27.6,38.6,20.2,20.2,4),
'stepup':b(SX,YS+15,11.2,11.3,22.5,4.6),'elco':b(-SX,YS+25,12.6,8.2,13,8.2),
'switch':b(10,42.6,4.6,8.8,4.2,4.2),
}
MINI={
'lcd':b(0,1.6,17,47.7,3.2,31),
'esp32':b(2,4.2+3.4,17,49.3,6.8,25.9),
'baterai':b(4,11.4+3.2,17,40,6.4,30),
'speaker':b(-11,18.2+2.1,12,20.2,4.2,20.2),'mic':b(-11,18.2+1.4,29.6,14.2,2.8,14.2),
'pam':b(10.6,18.2+1.7,10.5,21.5,3.4,18),'adxl':b(10.6,18.2+1.6,28,20.4,3.2,16),
'switch':b(-25.3,14.6,17,5,4.2,8.8),
}
def corners(L):
    P=[]
    for k,q in L.items():
        if k in('speaker','mic'):
            ax= 2 if (q[5]-q[4])<6 else 1
            r=(q[1]-q[0])/2;cx=(q[0]+q[1])/2
            for t in np.linspace(0,2*np.pi,24,endpoint=False):
                for e in (0,1):
                    if ax==2: P.append((cx+r*np.cos(t),(q[2]+q[3])/2+r*np.sin(t),q[4+e]))
                    else: P.append((cx+r*np.cos(t),q[2+e],(q[4]+q[5])/2+r*np.sin(t)))
        else: P+=list(itertools.product(q[0:2],q[2:4],q[4:6]))
    return np.array(P)
def solve(L,n,gap=.4,fz=1.):
    P=corners(L)
    def con(v):
        a,bb,c,yc,zc=v
        return 1-(np.abs(P[:,0]/(a-gap))**n+np.abs((P[:,1]-yc)/(bb))**n+np.abs((P[:,2]-zc)/(c-gap))**n)
    best=None
    for s in range(6):
        x0=[32+s,28,25+s,P[:,1].max()/2,P[:,2].mean()]
        r=minimize(lambda v:v[0]*v[1]*v[2]/1e4,x0,constraints={'type':'ineq','fun':con},method='SLSQP',options={'maxiter':800})
        if r.success and (best is None or r.fun<best.fun): best=r
    return best.x
if __name__=='__main__':
    for nm,L in(('FULL',FULL),('MINI',MINI)):
        ks=list(L)
        for i in range(len(ks)):
            for j in range(i):
                p,q=L[ks[i]],L[ks[j]]
                o=[min(p[2*k+1],q[2*k+1])-max(p[2*k],q[2*k]) for k in range(3)]
                if min(o)>.01 and not('servo' in ks[j]+ks[i] and 'flange' in ks[i]+ks[j]): print(nm,'TABRAKAN',ks[i],ks[j],np.round(o,1))
        D=max(q[3] for q in L.values())
        for n in(3,4,5,6):
            v=solve(L,n); a,bb,c,yc,zc=v
            print(nm,n,'dalam a,b,c,yc,zc',v.round(1),'LUAR W %.1f H %.1f D(potong) %.1f'%(2*a+4,2*c+4,min(yc+bb,D+.5)+4))
