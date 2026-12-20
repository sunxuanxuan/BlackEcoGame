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

# The watcher: a soft, shaped breath under a low, slightly beating pressure.
# Keep the attack gradual so it starts as the eyes finish opening.
watcher_rng = np.random.default_rng(417)
wt = np.arange(rate*2)/rate
wn = watcher_rng.normal(size=len(wt))
def wlow(k):
    return np.convolve(wn,np.ones(k)/np.sqrt(k),'same')
breath = .72*np.exp(-((wt-.20)/.18)**2)+.28*np.exp(-((wt-.58)/.26)**2)
pressure = (.42+.58*np.exp(-((wt-.32)/.42)**2))*np.sin(2*np.pi*47*wt)+.55*np.sin(2*np.pi*52.4*wt)
w = (wlow(260)*.58+wlow(64)*.23+wlow(12)*.28)*breath
w += .085*pressure*np.exp(-((wt-.36)/.62)**2)
w *= (1-np.exp(-wt*18))*np.clip((2.0-wt)/.55,0,1)
save('watch',w)

# A quiet movement of air when the watcher turns its gaze.
gt = np.arange(rate*.9)/rate
gn = watcher_rng.normal(size=len(gt))
def glow(k):
    return np.convolve(gn,np.ones(k)/np.sqrt(k),'same')
g = (glow(90)*.46+glow(28)*.18)*(1-np.exp(-gt*95))*np.exp(-gt*10.5)
g += .07*np.sin(2*np.pi*(63*gt+42*gt*gt))*np.exp(-gt*13)
save('gaze',g)

# The music that comes with the watcher. It is not a hit and it never resolves:
# a slowly beating low pair, a semitone/tritone cluster with wordless vibrato,
# air moving through a hollow, and four glass notes that hang a little too
# long. Every element is gone before the 7.2 seconds are up, so it can be
# started with the first reply and left to die under the closing lids.
theme = np.arange(rate*7.2)/rate
tn = len(theme)
theme_rng = np.random.default_rng(9203)
def theme_curve(x):
    x = np.clip(x,0,1)
    return x*x*(3-2*x)
theme_in = theme_curve(theme/0.85)
theme_out = theme_curve((7.2-theme)/1.8)
low = (.55*np.sin(2*np.pi*55*theme+.9*np.sin(2*np.pi*.13*theme))
    +.38*np.sin(2*np.pi*58.27*theme+.8*np.sin(2*np.pi*.17*theme+.4))
    +.13*np.sin(2*np.pi*82.41*theme+.7*np.sin(2*np.pi*.11*theme+1.1)))
low *= .62+.24*np.sin(2*np.pi*.10*theme)+.07*np.sin(2*np.pi*.23*theme+1.0)
voices = np.zeros(tn)
for i,(hz,gain) in enumerate([(164.81,.055),(174.61,.060),(233.08,.043),(329.63,.038),(349.23,.034)]):
    ph = 2*np.pi*hz*theme+.85*np.sin(2*np.pi*(3.1+.17*i)*theme+i*1.3)+.4*np.sin(2*np.pi*.27*theme+i*.8)
    shape = 1.0+.25*np.sin(2*np.pi*(.18+.02*i)*theme+.5*i)
    voices += gain*shape*(np.sin(ph)+.18*np.sin(2*ph+.3)+.06*np.sin(3*ph))
voices *= theme_curve((theme-.45)/1.25)*theme_curve((5.3-theme)/1.5)
spec = np.fft.rfft(theme_rng.normal(size=tn))
freqs = np.fft.rfftfreq(tn,1/rate)
spec *= (np.exp(-((freqs-820)/260)**2)+.45*np.exp(-((freqs-1750)/380)**2)
    +.2*np.exp(-((freqs-3100)/550)**2))
air = np.fft.irfft(spec,tn)
air /= np.sqrt(np.mean(air*air))+1e-9
air *= .12*theme_curve((theme-.9)/1.5)*theme_curve((4.4-theme)/1.5)*(.72+.28*np.sin(2*np.pi*.27*theme+.5))
rise = theme_curve((theme-.85)/3.1)
bend = np.cumsum(466.16*(1+.06*rise))*2*np.pi/rate+.75*np.sin(2*np.pi*4.4*theme)
whine = (np.sin(bend)+.16*np.sin(2*bend))*theme_curve((theme-.9)/.9)*theme_curve((4.9-theme)/1.2)*.06
def glass(start,hz,gain):
    x = theme-start
    xp = np.maximum(x,0)
    env = (1-np.exp(-xp*3.8))*np.exp(-xp*.85)*(x>=0)
    ph = 2*np.pi*hz*xp+.55*np.sin(2*np.pi*3.1*xp)*np.exp(-xp*.35)
    return gain*(np.sin(ph)+.26*np.sin(2.003*ph+.4)+.10*np.sin(3.02*ph+1.1))*env
bells = glass(1.04,349.23,.105)+glass(1.60,329.63,.10)+glass(2.23,233.08,.09)+glass(3.02,466.16,.055)
watcher_music = (low*.74+voices*3.0+air+whine+bells)*theme_in*theme_out
with wave.open(str(Path(__file__).with_name('watcher_theme.wav')),'wb') as w:
    w.setparams((1,2,rate,0,'NONE','NONE'))
    w.writeframes((watcher_music*25000/np.max(abs(watcher_music))).astype('<i2').tobytes())
