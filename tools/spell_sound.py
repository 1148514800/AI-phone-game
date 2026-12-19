"""Original magic SFX for Snow Garden, generated entirely from waveforms."""
import numpy as np
import scipy.signal as sig
from pathlib import Path
import wave
sr=44100
t=np.arange(sr)/sr
r=np.random.default_rng(42082)
def tone(f, delay=0):
    return np.sin(2*np.pi*sig.sawtooth(2*np.pi*np.cumsum(t*0+f)/sr+np.pi)*.5)
def click(start=0,duration=.12,attack=.008):
    dt=np.clip(t-start,0,1)
    return (1-np.exp(-dt/attack))*np.exp(-dt/duration)
def hiss(lo,hi):
    buf=sig.sosfilt(sig.butter(3,[lo,hi],'bandpass',fs=sr,output='sos'), r.standard_normal(t.shape))
    return buf/np.std(buf)
def write(name,duration,x,lev=.73):
    y=np.tanh(x[:int(sr*duration)]*.77)
    y[-1500:]*=np.linspace(1.,0.,1500)
    y=(y*np.clip(lev/max(abs(y)),0,6)*32760).astype('<i2')
    print(name,len(y),round(20*np.log10(np.mean((y/32768.)**2)**.5),2))
    with wave.open(str(Path("game/audio")/("spell_"+name+".wav")),"wb") as w:
        w.setparams((1,2,sr,len(y),"NONE","NONE"));w.writeframes(y)
# Fire orb: crackling flint sweeping into a forceful release.
wind=click(0,.17,.052)
punch=click(.128,.147,.005)
write('fire',.65,(tone(240+1950*t)*.58+tone(361+2900*t)*.34+hiss(600,4700)*.33)*wind + punch*(tone(70+250*np.exp(-np.maximum(t-.128,0)*22))*1.15+hiss(100,910)*.91+hiss(2200,3800)*.17))
# Low impact, flame flecks.
write('burst',.71,click(0,.14,.003)*(1.3*tone(56+181*np.exp(-t*32))+hiss(35,225)*.96+hiss(300,4600)*.54)+hiss(80,380)*click(.055,.226,.026)*.54+hiss(2300,6200)*sum(click(d,.025,.001) for d in [.014,.135,.21,.29])*.23,.69)
# Stepped discharge and delayed thunder.
snaps=sum(click(d,.024,.0004) for d in [.0,.027,.087,.14,.18])
write('bolt',.83,(hiss(900,7300)*.73+tone(1178+11800*(t%.035))*.44+tone(430+t*620)*.44)*snaps + (tone(58+160*np.exp(-t*11))*.99+hiss(73,880)*.80)*click(.055,.18,.009)+tone(1540+135*np.sin(45*t))*.15*click(.11,.15))
# Wind crescent: a harp-like overtone and two quick, counter-sweeping gusts.
write('gale',.59,(hiss(610,4100)*.87+tone(1490-3190*t)*.26)*click(0,.081,.029)+(hiss(135,1230)*.88 + tone(756*np.exp(-t*6))*1.04)*click(.067,.133,.016)+.26*tone(1919)*click(.085,.13),.66)
