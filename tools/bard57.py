"""The Reed Ferry — original solo lute in D Dorian. Python + numpy + ffmpeg."""
from pathlib import Path
import subprocess
import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / 'assets/audio/bard57/reed_ferry.ogg'
# Six eighths per bar; upper case starts at A3, lower at A4. X = C#4.
PITCH = dict(zip('ABCDEFGabcdefgX', [57,59,60,62,64,65,67,69,71,72,74,76,77,79,61]))
# Bass, tenor, alto. Open fifth at the close.
GRIPS = {'d': (50,57,53), 'C': (48,55,52), 'G': (43,50,59),
         'a': (45,52,60), 'F': (41,48,57), 'e': (40,52,55),
         'A': (45,52,61), 'D': (50,57,62)}
# (dotted-quarter pulse, touch, harmony, melody, right-hand figures)
STRAINS = [
    (68, .81, 'dCGadGAd', 'D-Fa-G E--DC- B-DBG- A---AG F-EDFA B-CD-G E-DX-E D----A', '01200130'),
    (74, .90, 'dCFGdaAd', 'D-Fa-G E-DCDE F-ac-a b-aGFE F-ED-A C-BA-C E-FEDX D---EF', '12321230'),
    (79, .98, 'FCGdaGAd', 'a-cf-e d-cG-a b-dG-b a--FGa c-baGE B-DG-B A-XE-X D--EFG', '32313231'),
    (82, 1.0, 'FCGedaAd', 'a-cfac e-dc-G b-defd e-bG-E F-aD-F E-CA-C E-GFEX D-----', '23231324'),
    (62, .68, 'dCaGeaAd', 'A--D-- C---BA A-CE-- D---B- G--E-D C--BA- X---E- D-----', '40404014'),
    (71, .82, 'GdFCGeAd', 'B-DG-A F--EDA C-Fa-G E-DCDE D-GB-d e--b-G E-FEDX D---AG', '01230132'),
    (78, .98, 'dCFGdaAd', 'D-FaGa G-ECDE F-acfa b-aGFE F-DAdc c-ba-G E-GFEX D--EFG', '32133231'),
    (72, .89, 'FCGddGAD', 'a-cf-e d-cG-E G-Bd-b a--GF- D-Fa-G B-DG-F E-DX-- D-----', '32121034'),
]
# Digits index the chord grip; stagger simultaneous thumb/finger strokes.
FIGURES = ['0-1-2-', '012-1-', '0-121-', '01-02-', '0--1--']


def pluck(rng, midi, length, strength):
    """Damped string modes, a sympathetic course and a short nail transient."""
    t = np.arange(round((length + .11) * RATE)) / RATE
    hz = 440 * 2 ** ((midi - 69 + rng.uniform(-.018, .018)) / 12)
    edge = rng.uniform(.12, .22)
    wave = np.zeros_like(t)
    # Gut bass courses have a lighter octave string. The chanterelle is single.
    mate = (2 if midi < 51 else 1) * rng.uniform(1.0015, 1.0033)
    for n in range(1, min(34, int(12000 / hz) + 1)):
        f = hz * n * (1 + .000009 * n*n)
        amp = np.sin(np.pi * n * edge) / (n ** 1.31 * np.sin(np.pi * edge))
        decay = np.exp(-t * (2.05 + f / 650 + .042*n*n))
        phase = 2*np.pi*f*(t + .00014*(1 - np.exp(-55*t)))
        partial = np.sin(phase)
        if midi < 69 and f*mate < 13000:
            partial += .42*np.sin(phase*mate - f*.009)
        wave += amp * decay * partial
    wave += .22*rng.normal(size=len(t))*np.exp(-220*t)
    wave *= (1 - np.exp(-1250*t))*np.exp(-55*np.maximum(0, t-length))
    return strength * rng.uniform(.93, 1.06) * wave


def render():
    rng = np.random.default_rng(570)
    mix = np.zeros(RATE*150)
    start = .025
    for section, (pulse, touch, chords, tune, hand) in enumerate(STRAINS):
        for bar, (chord, line, figure) in enumerate(zip(chords, tune.split(), hand, strict=True)):
            assert len(line) == 6
            beat = 20 / pulse * (1.08 if bar == 7 else rng.uniform(.985, 1.015))
            if section == 7 and bar >= 6:
                beat *= 1.24
            dynamics = touch * (1 + .09*np.sin(bar*np.pi/4))
            for voice, pattern in enumerate((FIGURES[int(figure)], line)):
                for i, symbol in enumerate(pattern):
                    if symbol == '-':
                        continue
                    offset = i*beat + rng.uniform(-.009, .009) + voice*.016
                    at = round((start + offset)*RATE)
                    if voice:
                        pitch = PITCH[symbol]
                        sustain = 1 + len(pattern[i+1:]) - len(pattern[i+1:].lstrip('-'))
                        length = sustain*beat - .025
                        gain = 1 if i in (0,3) else .82
                    else:
                        pitch = GRIPS[chord][int(symbol)]
                        length = min(6-i, 5 if symbol == '0' else 2.7)*beat
                        gain = .72 if symbol == '0' else .47
                    sound = pluck(rng, pitch, length, gain*dynamics)
                    mix[at:at+len(sound)] += sound
            start += 6*beat
    mix = mix[:round(start*RATE)]
    # Short resonant wooden bowl response and diffuse early reflections.
    t = np.arange(RATE//2)/RATE
    body = np.zeros_like(t)
    for f, width, gain in [(122,29,.53),(251,44,.64),(465,67,.40),(831,115,.28),(1910,310,.28)]:
        body += gain*width*2*np.pi/RATE*np.sin(2*np.pi*f*t)*np.exp(-np.pi*width*t)
    body[0] = .67
    body += rng.normal(size=len(t))*.0045*np.exp(-13*t)*(t > .014)
    size = len(mix)+len(body)
    result = np.fft.irfft(np.fft.rfft(mix,size)*np.fft.rfft(body,size),size)[:len(mix)]
    result[-RATE//2:] *= np.linspace(1,0,RATE//2)
    return .79*np.tanh(result/(6*np.std(result)))


if __name__ == '__main__':
    OUT.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(RATE),'-ac','1',
                    '-i','pipe:0','-c:a','libvorbis','-q:a','6',str(OUT)],
                   input=render().astype('<f4').tobytes(), check=True)
