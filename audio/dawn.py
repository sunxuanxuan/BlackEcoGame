"""A single airy chord, breeze and distant two-note calls after the door opens."""
import wave
from pathlib import Path
import numpy as np
rate = 24000
t = np.arange(16*rate)/rate
rng = np.random.default_rng(142)
signal = np.zeros_like(t)
for i,f in enumerate([146.83,220,293.66,369.99,440,659.25,739.99]):
    u = np.maximum(t-.47*i,0)
    tone = np.sin(2*np.pi*f*u+.22*np.sin(3*u))
    signal += tone*(1-np.exp(-u*2))*np.exp(-u/4.2)/(1+.38*i)
noise = rng.normal(size=len(t))
for k in [26,120]:
    signal += np.convolve(noise,np.ones(k)/np.sqrt(k),'same')*.12*(1+.38*np.sin(1.45*t))
for start,base in [(2.4,1830),(2.67,2140),(4.9,1770),(5.14,2070),(9,1990),(9.4,1770)]:
    u = t-start
    signal += .23*np.exp(-280*u*u)*np.sin(2*np.pi*(base*u+980*u*u)+2*np.sin(76*u))
signal *= np.minimum(t*3,1)*np.minimum((16-t)/3,1)
with wave.open(str(Path(__file__).with_name('dawn.wav')),'wb') as out:
    out.setparams((1,2,rate,0,'NONE','NONE'))
    out.writeframes((signal*27000/np.max(abs(signal))).astype('<i2').tobytes())
