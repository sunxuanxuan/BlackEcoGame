"""Original mono effects for the abandoned workings."""
from pathlib import Path
import wave
import numpy as np
rng = np.random.default_rng(173)
rate = 24000
t = np.arange(rate*3)/rate
n = rng.normal(size=len(t))
def low(k):
    return np.convolve(n,np.ones(k)/np.sqrt(k),'same')
def save(name,s):
    out = s.copy()
    for d in [.071,.153,.231,.37,.48,.66]:
        i = round(d*rate)
        out[i:] += s[:-i]*.34*np.exp(-d*2.9)
    with wave.open(str(Path(__file__).with_name(name+'.wav')),'wb') as w:
        w.setparams((1,2,rate,0,'NONE','NONE'))
        w.writeframes((out*25000/np.max(abs(out))).astype('<i2').tobytes())
save('squall',(low(85)-.55*low(240)+.2*low(12)+.12*np.sin(2*np.pi*(183*t+18*t*t)))*(
    .45*np.exp(-((t-.34)/.23)**2)+np.exp(-((t-.75)/.31)**2)+.3*np.exp(-((t-1.2)/.5)**2)))
save('kindle',(low(26)+.36*n)*np.exp(-((t-.14)/.095)**2)+.34*n*np.exp(-((t-.043)/.012)**2))
for name,times,base in [('pick',[.03,.91],670),('reply',[.02,.29,1.08],245)]:
    mix = np.zeros_like(t)
    for start in times:
        x = np.maximum(0,t-start)
        f = base*rng.uniform(.94,1.06)
        mix += (1-np.exp(-x*3200))*(low(6)*np.exp(-x*65)+sum(
            np.sin(2*np.pi*f*k*x)*np.exp(-x*8*k**.5)/k for k in [1,1.48,2.78,4.11]))
    save(name,mix)
