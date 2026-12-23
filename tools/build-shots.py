"""Gun and bat sounds, made from noise and sine sweeps. Nothing recorded."""
import numpy as np, wave
R=44100; rng=np.random.default_rng(7)
def lp(x,f):
    X=np.fft.rfft(x); q=np.fft.rfftfreq(len(x),1/R); return np.fft.irfft(X/(1+(q/f)**4)**.5,len(x))
def hp(x,f): return x-lp(x,f)
def out(n,x,peak=.92):
    x=x/np.abs(x).max()*peak; x[-400:]*=np.linspace(1,0,400)
    w=wave.open(f'assets/audio/{n}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def shot(n,crack,boom,f0,f1,tail,dur):
    t=np.arange(int(R*dur))/R; no=rng.normal(size=len(t))
    x=hp(no,1800)*np.exp(-t/crack)*1.0+lp(no,1400)*np.exp(-t/boom)*3.0
    ph=2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/.03))/R; x+=np.sin(ph)*np.exp(-t/(boom*1.3))*1.6
    for d,g in [(.061,.30),(.113,.24),(.187,.18),(.274,.13),(.395,.09)]: # off the walls on the other side of the street
        k=int(d*R); x[k:]+=lp(rng.normal(size=len(t)-k),900/(1+d*2))*np.exp(-t[:len(t)-k]/tail)*g*4
    out(n,np.tanh(x*1.4))
shot('shot_revolver',.012,.045,210,70,.22,1.5)
shot('shot_pump',.018,.085,150,45,.32,1.9)
shot('shot_beanbag',.008,.060,130,55,.20,1.3)
def clicks(n,rows,dur):
    t=np.arange(int(R*dur))/R; x=np.zeros(len(t))
    for at,f,dec,g in rows:
        k=int(at*R); s=t[:len(t)-k]; x[k:]+=(sum(np.sin(2*np.pi*f*m*s+m)/m for m in (1,1.73,2.61,3.9))+rng.normal(size=len(s))*.9)*np.exp(-s/dec)*g
    out(n,hp(x,250),.7)
clicks('gun_open',[(0,1500,.012,1),(.09,900,.02,.7)],.35)
clicks('gun_load',[(0,1100,.014,.8),(.05,2100,.010,.6),(.13,700,.022,1)],.4)
clicks('gun_dry',[(0,2400,.008,1)],.15)
t=np.arange(int(R*.75))/R; x=np.zeros(len(t))
for a,b,g in [(.25,.36,1),(.46,.56,1)]:
    m=(t>a)&(t<b); x[m]+=rng.normal(size=m.sum())*.25*g
    k=int(b*R); s=t[:len(t)-k]; x[k:]+=(np.sin(2*np.pi*620*s)+np.sin(2*np.pi*1340*s)*.6+rng.normal(size=len(s)))*np.exp(-s/.018)
out('gun_pump',hp(x,300),.7)
t=np.arange(int(R*.5))/R
out('bat',(np.sin(2*np.pi*430*t)*np.exp(-t/.035)+np.sin(2*np.pi*1120*t)*np.exp(-t/.018)*.7+np.sin(2*np.pi*95*t)*np.exp(-t/.06)*1.2+lp(rng.normal(size=len(t)),2500)*np.exp(-t/.012)*1.5))
