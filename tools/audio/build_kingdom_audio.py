"""Rebuild the original CC0 temporary score and cues. Python standard library only.

Each region has its own written motif, harmony, tempo and instrumentation.
No external recordings, model samples or copyrighted melodies are used.
Output: mono PCM16, 22050 Hz; engine imports music as looped WAV streams.
"""
from pathlib import Path
import math
import random
import wave
from array import array

RATE = 22050
ROOT = Path(__file__).resolve().parents[2] / 'assets/audio'
ROOT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
SCORES = {
    'forest': (92, [60, 67, 64, 71, 69, 64, 62, 67], [48, 53, 45, 55], 'wood'),
    'burrow': (76, [57, 64, 60, 59, 55, 60, 64, 62], [45, 41, 48, 43], 'bell'),
    'village': (100, [62, 69, 65, 67, 72, 69, 64, 65], [50, 46, 53, 48], 'wood'),
    'subboss': (112, [57, 58, 64, 60, 57, 67, 63, 58], [45, 46, 41, 40], 'dark'),
    'houses': (84, [64, 67, 72, 71, 69, 67, 62, 64], [48, 45, 53, 55], 'soft'),
    'secret': (72, [69, 76, 72, 79, 74, 71, 67, 72], [45, 48, 41, 43], 'bell'),
    'statues': (108, [50, 57, 53, 56, 60, 57, 51, 53], [38, 41, 39, 36], 'dark'),
    'king': (120, [45, 52, 48, 51, 57, 53, 46, 52], [33, 34, 41, 40], 'dark'),
}


def write(name, samples):
    peak = max(0.001, max(abs(v) for v in samples))
    pcm = array('h', (int(max(-1, min(1, v / peak * .75)) * 32767) for v in samples))
    folder = 'ambience' if name.startswith('amb_') else ('music' if name in SCORES else 'sfx/kingdom')
    destination = ROOT / folder / (name + '.wav')
    destination.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(destination), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())


def note(samples, start, duration, midi, volume, instrument):
    frequency = 440 * 2 ** ((midi - 69) / 12)
    n = int(duration * RATE)
    offset = int(start * RATE)
    for i in range(n):
        t = i / RATE
        phase = TAU * frequency * t
        attack = min(1, t / .014)
        release = min(1, (duration - t) / .12)
        if instrument == 'pad':
            value = math.sin(phase) + .18 * math.sin(phase * 2.003)
            envelope = min(1, t / .3) * release
        else:
            harmonic = {'wood': 3, 'bell': 2.76, 'dark': 2, 'soft': 2}.get(instrument, 2)
            value = math.sin(phase) + .24 * math.sin(phase * harmonic) * math.exp(-t * 5)
            envelope = attack * release * math.exp(-t * (2.3 if instrument != 'soft' else 1.4))
        samples[(offset + i) % len(samples)] += value * envelope * volume


def music(name, config):
    bpm, motif, basses, instrument = config
    beat = 60 / bpm
    total = beat * 64
    samples = array('f', [0]) * int(total * RATE)
    for bar in range(16):
        root = basses[bar % 4]
        start = bar * 4 * beat
        note(samples, start, beat * 3.8, root, .18, 'pad')
        note(samples, start, beat * 3.8, root + 7, .07, 'pad')
        for step in range(4):
            midi = motif[(bar * 3 + step) % len(motif)] + (12 if bar >= 8 and step == 3 else 0)
            note(samples, start + step * beat, beat * 1.6, midi, .13, instrument)
            if instrument == 'dark':
                note(samples, start + step * beat + beat / 2, beat * .4, root + 12, .08, 'wood')
        if instrument == 'dark':
            for step in [0, 2]:
                note(samples, start + step * beat, .3, 25, .2, 'dark')
    write(name, samples)


def ambience(name, index):
    random.seed(300 + index)
    n = RATE * 12
    samples = array('f', [0]) * n
    low = 0
    for i in range(n):
        t = i / RATE
        low = low * .98 + random.uniform(-1, 1) * .02
        samples[i] = low * .3 + math.sin(TAU * (43 + index * 3) * t) * .008
    # Soft drips, wind or domestic timber. Edge envelope avoids loop clicks.
    for event in range(8):
        note(samples, event * 1.4, .25, (84 + event % 4) if index == 0 else (52 + index + event % 5), .007, 'bell')
    for i in range(1000):
        samples[i] *= i / 1000
        samples[-1-i] *= i / 1000
    write('amb_' + name, samples)


def cue(name, notes, duration=.45, style='bell'):
    samples = array('f', [0]) * int(RATE * duration)
    for i, midi in enumerate(notes):
        note(samples, i * duration / (len(notes) + 1), duration / 2, midi, .25, style)
    write(name, samples)


if __name__ == '__main__':
    for index, (name, config) in enumerate(SCORES.items()):
        music(name, config)
        ambience(name, index)
    for name, notes, style in [
        ('heal', [72, 76, 79], 'soft'), ('collect', [76, 83], 'bell'),
        ('chest', [55, 62, 67, 74], 'wood'), ('upgrade', [60, 67, 72, 79], 'bell'),
        ('blocked', [91, 79], 'bell'), ('hit_stone', [40, 73], 'dark'),
        ('hit_root', [42, 49], 'wood'), ('hit_fur', [38, 45], 'soft'),
        ('dash', [67, 55, 43], 'soft'), ('crawl', [32, 38], 'wood'),
        ('stomp', [24, 31, 19], 'dark'), ('roll', [36, 40], 'wood'),
        ('fall', [72, 60, 48, 36], 'soft'), ('transition', [55, 62, 69], 'soft'),
    ]:
        cue(name, notes, .6 if name in ('stomp', 'upgrade', 'transition') else .35, style)
    print('8 scores, 8 ambiences and 14 cues generated.')
