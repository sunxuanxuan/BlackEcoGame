"""Render distant watcher cues after mine_sounds.py (NumPy and SciPy).
The cave supplies the ambient bed. Only the cart crash has a throat layer.
"""
import wave, numpy as np
from scipy import signal as s
from pathlib import Path
dest=Path(__file__).resolve().parent
r=24000
t=np.arange(r*8)/r
rng=np.random.default_rng(223)
tau=np.pi*2
def curve(x):
 x=np.clip(x,0,1)
 return x*x*(3-2*x)
def window(a,b,c,d):
 return curve((t-a)/(b-a))*curve((d-t)/(d-c))
def norm(x):
 return x/np.std(x)
def band(x,a,b):
 return s.sosfilt(s.butter(3,[a,b],btype='bandpass',fs=r,output='sos'),x)
def read(name,start=0,offset=0):
 w=wave.open(str(dest/(name+'.wav')))
 x=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype(float)
 return np.interp((t-start+offset)*r,np.arange(len(x)),norm(x),left=0,right=0)
def pan(x,p=0):
 return x[:,None]*np.sqrt([1-p,1+p])
def reverb(x):
 y=np.ones((len(t),2))*0
 z=t[:r*2]
 for i in range(2):
  ir=rng.normal(size=len(z))*np.exp(-z*3.8)*curve((z-.04)/.06)
  ir/=np.linalg.norm(ir)
  y[:,i]=s.fftconvolve(x,ir)[:len(t)]
 return y
noise=rng.normal(size=len(t))
wind=norm(band(noise,310,1050))
theme=read('watcher_theme',.44)
# thin the glass notes, leave a wavering harmonic behind
tone=band(theme,42,310)*.74+theme*.16
chill=norm(band(noise,650,685))*.13 + .1*np.sin(tau*(331*t+1.3*np.sin(t*2.5)))
shiver=chill*window(.62,1.98,2.23,3.48)
breath=read('watch',2.06)*.17+read('gaze',1.84)*.075
pad=tone*window(.4,1.6,3.4,6.5)*.68+shiver
base=pan(pad)+pan(breath,.32)+reverb(pad+breath)*.34
# subharmonics, rough breath, throat resonance
x=t-3.05
shape=window(3.05,3.59,3.92,5.17)
f=73+21*np.exp(-((x-.52)/.36)**2)-16*curve((x-.63)/1.17)+2.2*np.sin(tau*4.7*x)+3*norm(band(noise,7,23))
ph=tau*np.cumsum(f)/r
throat=np.tanh(2.6*(np.sin(ph)+.33*np.sin(1.5*ph+.5)+.27*np.sin(2*ph+.3)))
grain=norm(band(noise,130,1350))
source=(throat+.37*grain)*(.76+.16*np.sin(.5*ph)+.18*np.sin(2*ph))*(1+.15*norm(band(noise,9,27)))
g=(norm(band(source,72,180))*.52+norm(band(source,265,425))*.55+norm(band(source,720,880))*.19+norm(band(source,1140,1370))*.09)*shape
g+=.17*wind*window(2.69,3.0,3.17,3.68)+.12*wind*window(4.29,4.91,5.1,5.77)
growl=pan(g,.26)+reverb(g)*.52
# Leave the first encounter almost entirely to wind and wavering bass.
distant=band(theme,40,128)*.56+wind*window(.34,1.17,1.78,3.54)*.13+shiver*.42
nearer=pad*.8+breath*.68
versions={
    'watch_far': pan(distant)+reverb(distant)*.34,
    'watch_turn': pan(nearer)+reverb(nearer)*.34,
    'watch_crash': base+growl*.77,
}
peak=max(np.max(abs(v)) for v in versions.values())
for name,v in versions.items():
    v=v*window(0,.42,7.14,8)[:,None]*.90/peak
    with wave.open(str(dest/(name+'.wav')),'wb') as w:
        w.setparams((2,2,r,0,'NONE','NONE'))
        w.writeframes((v*32767).astype('<i2').tobytes())
