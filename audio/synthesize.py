"""Render original seamless ambience and cave one-shots with Python + NumPy."""
from pathlib import Path
import wave
import numpy as np
rng = np.random.default_rng(42)
rate = 24000
tau = np.pi*2

def render(name, mix):
    mix = mix / np.max(np.abs(mix)) * .8
    with wave.open(str(Path(__file__).with_name(name+'.wav')), 'wb') as f:
        f.setparams((1,2,rate,0,'NONE','NONE'))
        f.writeframes((mix*32767).astype('<i2').tobytes())

def echo(mix):
    out = mix.copy()
    for delay in rng.uniform(.055,.89,40):
        n = int(delay*rate)
        out[n:] += mix[:-n]*.23*np.exp(-delay*4)*rng.choice([-1,1])
    return out

# Cyclic drones with slow beating. Wrap bell tails across the loop point.
duration = 48
t = np.arange(rate*duration)/rate
music = np.zeros_like(t)
for hz, level in [(110,.19),(110.125,.09),(164.8125,.11),(220,.05),(329.625,.024)]:
    music += level*np.sin(tau*hz*t+.36*np.sin(tau*t/12))*(.73+.27*np.sin(tau*t/16+hz))
for start, midi in [(1,64),(4.6,60),(10,59),(16,55),(19,57),(26,64),(29,67),(35,62),(40,60),(44,59)]:
    age = (t-start)%duration
    f = 440*2**((midi-69)/12)
    for ratio, gain in [(1,.43),(2.002,.09),(3.01,.028)]:
        music += gain*np.sin(tau*f*ratio*age)*(1-np.exp(-age*6))*np.exp(-age*.31*ratio)
render('underground', music)
t = np.arange(rate*2)/rate
drop = np.sin(tau*(710*t+5100*t*t))*np.exp(-t*34)*(1-np.exp(-t*1650))
drop += .18*rng.normal(size=len(t))*np.exp(-t*185)
render('drip',echo(drop))
noise = rng.normal(size=len(t))
def smooth(n):
    return np.convolve(noise,np.ones(n)/n,'same')
rustle = smooth(12)-smooth(70)+.07*(noise-smooth(5))
wings = np.zeros_like(t)
for start in [0,.074,.16,.23,.322,.404,.50,.612,.74,.81,.96,1.11]:
    wings += rustle*np.exp(-((t-start-.055)/.028)**2)*rng.uniform(.5,1)*np.exp(-start*1.6)
render('wings',echo(wings))

# Stone transients. Short inharmonic modes, plus a separate delayed reflection in game.
for name, base, decay in [('clack',535,32), ('knock',290,21), ('deep',126,7)]:
    hit = sum(np.sin(tau*base*r*t)*np.exp(-t*decay*r**.55)/r**.62
              for r in [1,1.53,2.79,4.16,5.81])
    hit += (noise*.44+smooth(7))*np.exp(-t*decay*4)
    render(name,echo(hit*(1-np.exp(-t*2400)))[:int(rate*1.4)])
render('toss', (smooth(20)-smooth(92))[:6000]*np.exp(-((t[:6000]-.07)/.037)**2))

def awakening():
    t = np.arange(6*rate)/rate
    mix = np.zeros_like(t)
    for start, length, strength, width in [
        (.32,.47,.38,18),(.89,.32,.48,12),(1.36,.54,.6,24),
        (2.05,.16,.75,4),(2.63,.17,.86,3),(3.14,.18,1,3),
        (3.28,.89,.68,32),(4.22,.43,.41,14),(4.85,.7,.56,21)]:
        x = np.clip((t-start)/length,0,1)
        noise = np.convolve(rng.normal(size=len(t)),np.ones(width)/width**.5,'same')
        grain = np.interp(t,t[::140],rng.random(len(t[::140]))**2)
        mix += strength*noise*np.sin(np.pi*x)**1.5*(.2+grain)
    render('awakening',echo(mix))

if __name__ == '__main__':
    awakening()
