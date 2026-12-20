"""Original struck-glass sounds for the four resonators. No samples used."""
from math import sin, pi, exp
from pathlib import Path
from struct import pack
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[1]/'game'/'audio'

def render(name, tones):
    with wave.open(str(OUT / (name + '.wav')), 'wb') as stream:
        stream.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        samples = []
        for i in range(int(RATE * 1.55)):
            value = 0
            for start, pitch, gain in tones:
                t = i/RATE - start
                if t <= 0:
                    continue
                base = 2*pi*t*pitch
                value += (sin(base) + .38*sin(2.004*base)*exp(-3*t) +
                          .19*sin(4.17*base)*exp(-10*t)) * gain * (1-exp(-245*t))*exp(-4.4*t)
            samples.append(pack('<h', round(value * min(1, (1.55 - i/RATE)*8) * 11500)))
        stream.writeframes(b''.join(samples))

if __name__ == '__main__':
    render('moon', [(0, 587, .66), (.118, 880, .61), (.24, 1319, .48)])
    render('reprise', [(i*.033, 1175*2**(-i/4), .46) for i in range(8)] + [(.26, 146.8, .76)])
