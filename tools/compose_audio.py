"""Synthesize Fallprint's original 128 BPM stems and one-shot material cues."""
import array
import math
import random
import wave
from pathlib import Path

DEST = Path(__file__).resolve().parents[1] / "audio"
DEST.mkdir(exist_ok=True)
RATE = 24000
TAU = math.tau
BEAT = 60 / 128


def wav(name, frames):
    with wave.open(str(DEST / (name + ".wav")), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        f.writeframes(array.array("h", (round(max(-1, min(1, sample)) * 32767) for sample in frames)).tobytes())


def hz(semitones):
    return 440 * 2 ** ((semitones - 69) / 12)


bassline = (38, 38, 34, 41, 38, 43, 36, 34)
scale = (0, 7, 12, 3, 14, 7, 10, 3)
rng = random.Random(2046)
bed, rhythm, tension = [], [], []
for i in range(int(32 * BEAT * RATE)):
    t = i / RATE
    b = t / BEAT
    nb = int(b)
    bar = (nb // 4) % 8
    root = bassline[bar]
    local = (b - nb) * BEAT
    beat_env = min(local * 75, 1) * math.exp(-local * 7)
    pad = 0
    for note in (root, root + 7, root + 15):
        pad += math.sin(TAU * hz(note) * t) * (.018 if note == root else .009)
    fade = min(1, t * 9, (32 * BEAT - t) * 9)
    noise = rng.uniform(-1, 1)
    base = .065 * math.sin(TAU * hz(root) * local) * beat_env + pad * fade
    kick = math.sin(TAU * (47 * local + 4 * (1 - math.exp(-local * 35)))) * math.exp(-local * 25) * min(1, local * 420)
    base += .061 * kick if nb % 4 in (0, 2) else .031 * noise * math.exp(-local * 55) * min(1, local * 340)
    bed.append(base)
    q = int(b * 2)
    pluck_t = (b * 2 - q) * BEAT / 2
    note = root + 24 + scale[(q + bar) % 8]
    f0 = hz(note)
    impulse = min(1, pluck_t * 360) * math.exp(-pluck_t * 25)
    rhythm.append(.052 * impulse * (math.sin(TAU * f0 * pluck_t) + .23 * math.sin(TAU * f0 * pluck_t * 2)))
    chime = math.sin(TAU * hz(root + 31) * local) + .23 * math.sin(TAU * hz(root + 42) * local)
    tension.append(.022 * min(local * 140, 1) * math.exp(-local * 10) * chime + noise * .037 * math.exp(-pluck_t * 71) * min(1, pluck_t * 420))
wav("bed", bed)
wav("drive", rhythm)
wav("surge", tension)

CUES = {
    "jump": (.085, [(265, 142, .17)], .08), "normal": (.105, [(340, 214, .17), (508, 416, .05)], .09),
    "feather": (.24, [(840, 1060, .14), (1400, 1510, .04)], .01), "slam": (.22, [(121, 54, .22), (315, 84, .08)], .11),
    "dash": (.21, [(154, 630, .12), (213, 379, .05)], .11), "echo": (.21, [(560, 210, .13), (814, 269, .08)], .03),
    "crack": (.13, [(334, 128, .07)], .20), "wave": (.36, [(98, 189, .18), (147, 381, .05)], .06),
    "up": (.49, [(191, 410, .12), (285, 617, .095), (383, 803, .05)], .02),
    "fire": (.16, [(211, 106, .11), (562, 199, .07)], .12),
    "death": (.29, [(184, 35, .19), (682, 80, .10)], .14), "flood": (.27, [(120, 27, .24)], .04),
    "retry": (.08, [(480, 244, .09)], .05), "clear": (.52, [(294, 294, .13), (440, 440, .09), (587, 587, .07)], .0),
    "menu": (.085, [(535, 675, .085)], .01),
}
for name, (duration, tones, noise_level) in CUES.items():
    frames = []
    for i in range(round(duration * RATE)):
        t = i / RATE
        env = min(1, t * 250) * (1 - t / duration) ** 2
        value = sum(level * math.sin(TAU * (start * t + (end - start) * t * t / (duration * 2))) for start, end, level in tones)
        frames.append(env * (value + noise_level * rng.uniform(-1, 1) * math.exp(-t * 32)))
    wav(name, frames)
