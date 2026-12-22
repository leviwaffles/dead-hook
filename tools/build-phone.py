import numpy as np, soundfile as sf
sr=44100; rng=np.random.default_rng(4)
t=np.arange(int(sr*6))/sr; x=np.zeros_like(t)  # mechanical bell: 2 s on, 4 s off, ~20 Hz clapper on two gongs
for i in range(40):
    s=int(i/20*sr); n=int(.5*sr); tt=np.arange(n)/sr; f=(1180,1410)[i%2]; e=np.exp(-tt*9)
    g=sum(a*np.sin(2*np.pi*f*r*tt+rng.random()*6)*np.exp(-tt*d) for r,a,d in((1,.6,5),(2.41,.35,9),(3.9,.2,16),(5.6,.1,26))); x[s:s+n]+=g*e*.5
x/=abs(x).max(); sf.write('assets/audio/phone_ring.wav',x*.8,sr,subtype='PCM_16')
t=np.arange(int(.35*sr))/sr; y=rng.normal(size=len(t))*np.exp(-t*60)*.6+np.sin(2*np.pi*240*t)*np.exp(-t*30)*.5; k=int(.14*sr); y[k:]+=(rng.normal(size=len(t))*np.exp(-t*90))[:len(t)-k]*.4
sf.write('assets/audio/phone_pick.wav',y/abs(y).max()*.7,sr,subtype='PCM_16')
