"""Generate the Phase 4.2 score and cues as PCM sources. Requires NumPy.
Run from the repo root. Convert tmp/score42/first_snow.wav to Ogg Vorbis
and copy droplet.wav and seal.wav to game/audio to replace the audio.
"""
from pathlib import Path
import wave
import numpy as np

folder = Path("tmp/score42")
folder.mkdir(parents=True, exist_ok=True)
sr=44100
def track(name, length, notes, loop=False):
    n=int(length*sr)
    out=np.zeros((n,2))
    for i,(at,m,d,v) in enumerate(notes):
        t=np.arange(int(sr*d))/sr
        f=440*2**((m-69)/12)
        p=2*np.pi*f*t+.014*np.sin(t*31)
        env=(1-np.exp(-t*(22 if m<60 else 140)))*np.exp(-4*t/d)*np.minimum(1,(d-t)*8)
        tone=(np.sin(p)+.30*np.sin(2.001*p)*np.exp(-t*2)+.12*np.sin(3.013*p)*np.exp(-t*5)+.18*np.sin(p*1.003))*env*v
        for delay,gain in [(0,1),(.29,.22),(.57,.09)]:
            idx=int((at+delay)*sr)+np.arange(len(t))
            if not loop: idx=idx[idx<n]
            pan=.5+.22*np.sin(i*3.45+delay*8)
            out[idx%n]+=tone[:len(idx),None]*np.array([pan,1-pan])*gain
    with wave.open(str(folder / (name+".wav")),'wb') as f:
        f.setparams((2,2,sr,0,'NONE',''))
        f.writeframes((out*26000/np.max(np.abs(out))).astype('<i2').tobytes())
notes=[]
for i,(bass,mel) in enumerate(zip([50,45,47,43,50,40,43,45,47,42,43,38,40,43,45,38],
 [[74,76,81],[78,76],[71,74,76],[69],[74,81,86],[83,81],[78,76,74],[76],[81,83,86],[88,86],[83,81,78],[74],[76,78,81],[79,76,74],[69,73,76],[74]])):
    notes += [(i*3,bass,5,.55),(i*3+.75,bass+7,3,.34),(i*3+1.5,bass+12,3,.28)]
    notes += [(i*3+a,m,3,.45) for a,m in zip([0,1.125,1.5],mel)]
track('first_snow',48,notes,True)
track('droplet',1.6,[(0,86,.8,.6),(.14,93,1.4,.45)])
track('seal',2.8,[(0,62,2,.6),(.12,69,2,.55),(.28,74,2,.4),(.5,78,2,.4),(.74,81,2,.35)])
