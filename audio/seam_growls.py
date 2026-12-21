"""Render four mono throat responses. Godot positions them left of the miner."""
import wave
from pathlib import Path
import numpy as np
from scipy import signal

RATE = 24000
TAU = 2*np.pi

def smooth(x):
    u = np.clip(x, 0, 1)
    return u*u*(3-2*u)

def band(x, low, high):
    filt = signal.butter(3, [low, high], fs=RATE, btype='bandpass', output='sos')
    y = signal.sosfilt(filt, x)
    return y / np.std(y)

def gallery_echo(dry, rng):
    # Uneven returns from the galleries, progressively darker with distance.
    returns = [(0.34, .48, 1050), (0.73, .33, 790), (1.16, .21, 580), (1.62, .12, 430)]
    mix = np.pad(dry, (0, round(returns[-1][0]*RATE)))
    for seconds, gain, cutoff in returns:
        filt = signal.butter(2, cutoff, fs=RATE, output='sos')
        reflected = signal.sosfilt(filt, dry)
        start = round(seconds*RATE)
        mix[start:start+len(dry)] += gain*reflected
    # Diffuse reflections bridge the repeats without smearing the attack.
    t = np.arange(round(1.9*RATE))/RATE
    ir = rng.normal(size=len(t))*np.exp(-t*2.65)*smooth((t-.075)/.085)
    wet = signal.fftconvolve(dry, ir/np.linalg.norm(ir))[:len(mix)]
    mix += .36*wet
    mix[-RATE//5:] *= smooth(np.linspace(1,0,RATE//5))
    return mix

def render(index, delay, duration, base, lift, crest):
    rng = np.random.default_rng(6713 + index)
    t = np.arange(round(RATE*(duration*1.12))) / RATE
    u = t / duration
    noise = rng.standard_normal(len(t))
    # Same rough subharmonic voice as the watcher at the cart crash.
    f = base + lift*np.exp(-((u-crest)/.22)**2) - 14*smooth((u-.43)/.52)
    f += 3.4*band(noise, 7, 22) + 2.8*np.sin(TAU*4.7*t)
    phase = TAU*np.cumsum(f)/RATE
    throat = np.tanh(2.6*(np.sin(phase)+.35*np.sin(1.5*phase+.5)+.28*np.sin(2*phase+.3)))
    rasp = (throat+.32*band(noise,130,1350))*(.76+.18*np.sin(.5*phase)+.18*np.sin(2*phase))
    rasp *= 1+.16*band(noise,9,27)
    voice = .60*band(rasp,72,180)+.51*band(rasp,265,425)+.18*band(rasp,720,880)
    voice *= smooth(t/.18)*smooth((1-u)/.39)
    breath = band(noise,270,1100)*smooth(t/.065)*smooth((1.12-u)/.35)
    dry = voice + breath*(.08+.11*smooth((u-.53)/.36))
    mix = gallery_echo(dry, rng)
    # Preserve the increasing loudness across the four in-game gain settings.
    target = .18 / np.sqrt(np.mean(mix[:round(duration*RATE)]**2))
    mix *= min(target, .90/np.max(abs(mix)))
    mix = np.pad(mix,(round(delay*RATE),0))
    with wave.open(str(Path(__file__).with_name(f'seam_{index}.wav')), 'wb') as w:
        w.setparams((1,2,RATE,0,'NONE','NONE'))
        w.writeframes((mix*32767).astype('<i2').tobytes())

if __name__ == '__main__':
    # Keep the original four takes for comparison. Only 1 and 4 play in game.
    render(1,.24,1.33,74,15,.28)
    render(2,.20,1.54,77,23,.44)
    render(3,.46,1.62,72,20,.25)
    render(4,.26,2.12,79,26,.34)
