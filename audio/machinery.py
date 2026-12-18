"""Short, mono mine foley. Run with python3 audio/machinery.py to regenerate."""
from pathlib import Path
import wave
import numpy as np

rate = 24000
random = np.random.default_rng(921)
t = np.arange(rate * 3) / rate
noise = random.normal(size=len(t))
def band(width):
    return np.convolve(noise, np.ones(width)/np.sqrt(width), "same")
def hit(at, length, freq, grain, tone):
    x = np.maximum(t-at,0)
    return (1-np.exp(-x*1900))*np.exp(-x/length)*(grain+sum(
        np.sin(2*np.pi*x*freq*f)*a for f,a in tone))
def save(name, data, duration):
    for delay, strength in [(0.067,.22),(.109,.15),(.237,.09)]:
        n = round(delay*rate)
        data[n:] += strength*data[:-n]
    data = data[:round(duration*rate)]
    data[-1000:] *= np.linspace(1,0,1000)
    with wave.open(str(Path(__file__).with_name(name+'.wav')), 'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes((data*27000/np.max(abs(data))).astype('<i2').tobytes())

iron = [(1,1),(1.52,.63),(2.72,.48),(4.11,.36),(6.9,.2)]
save("iron",hit(0,.31,326,noise*.02,iron)+hit(0,.018,108,band(4),[(1,.8)]),1.66)
save("wheel",hit(0,.054,178,band(7)*.29,iron)+hit(.055,.041,231,noise*.22,iron),.46)
wood = hit(0,.075,131,band(15)*.47,[(1,1.7),(1.85,.9),(3.45,.45)])
save("timber",wood+hit(.06,.021,412,band(3)*.42,[(1,.23)]),.64)
grit = sum(hit(random.uniform(0,.62),random.uniform(.009,.042),random.uniform(170,830),
               band(5),[(1,.65)]) for i in range(32))
save("gravel",grit,1.05)
save("splinter",wood+grit*.32+sum(hit(i,.029,90,noise*.58+band(14)*.5,[(1,.75)])
        for i in [0,.035,.11,.175])+hit(.21,.23,53,band(80)*.85,[(1,1)]),1.56)
save("pulley",hit(0,.42,187,band(31)*.45,[(1,.54),(3.3,.4)])+
      sum(hit(i*.086,.05,370+i*21,noise*.06,[(1,.21),(2,.18)]) for i in range(9)),1.46)
save("splash",hit(0,.16,105,band(8)*.7,[(1,.46)])+grit*.075+
     sum(hit(i,.06,random.uniform(340,1050),noise*.07,[(1,.34)]) for i in [.05,.16,.19,.28]),1.18)
