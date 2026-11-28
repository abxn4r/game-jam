"""Placeholder SFX + music for RIGBOT: NOCLIP, synthesized so the game has sound before
the team's own recordings exist. Everything here is generated (no third-party audio).
Run:  python tools/gen_sfx.py   (writes into assets/audio/)
"""
import os
import wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
MUS = os.path.join(ROOT, "assets", "audio", "music")
os.makedirs(SFX, exist_ok=True)
os.makedirs(MUS, exist_ok=True)
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, a=0.005, d=None, curve=4.0):
    x = np.ones(n)
    na = max(1, int(SR * a))
    x[:na] = np.linspace(0, 1, na)
    tail = np.linspace(0, 1, n - na)
    x[na:] = (1 - tail) ** curve if d is None else np.exp(-tail * (n - na) / SR / d)
    return x


def sweep(f0, f1, sec, shape="sine"):
    tt = t(sec)
    f = f0 * (f1 / f0) ** (tt / sec)
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return np.sign(np.sin(ph))
    if shape == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    return np.sin(ph)


def noise(sec):
    return rng.uniform(-1, 1, int(SR * sec))


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def save(name, x, folder=SFX, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = np.clip(x / m * peak, -1, 1)
    with wave.open(os.path.join(folder, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


# --- rubber bounce: a fast pitch drop "boing" with a little wobble
for i, (f0, f1) in enumerate([(420, 140), (520, 170), (360, 120), (610, 210)]):
    sec = 0.22
    tt = t(sec)
    wob = 1 + 0.06 * np.sin(2 * np.pi * 28 * tt)
    x = sweep(f0, f1, sec) * wob * env(len(tt), 0.002, curve=3)
    save(f"bounce_{i}", x + 0.15 * sweep(f0 * 2, f1 * 2, sec) * env(len(tt), 0.002, curve=6))

# --- body hit: low thump + click
x = mix(sweep(160, 50, 0.25) * env(int(SR * 0.25), 0.001, curve=5), lowpass(noise(0.06), 3000) * env(int(SR * 0.06), 0.0005, curve=3) * 0.7)
save("hit_thump", x)

# --- wall slam: thump + bright crack
crack = highpass(noise(0.12), 1500) * env(int(SR * 0.12), 0.0005, curve=6)
save("wall_slam", mix(sweep(120, 40, 0.35) * env(int(SR * 0.35), 0.001, curve=4), crack * 0.8))

# --- slam whoosh
w = lowpass(noise(0.32), 2200) * np.sin(np.linspace(0, np.pi, int(SR * 0.32))) ** 2
save("slam_whoosh", mix(w, 0.3 * sweep(200, 700, 0.32, "tri") * env(int(SR * 0.32), 0.05, curve=2)))

# --- squeak (cat-toy squeak): short square-ish chirp, pitched in Godot per cat
sq = sweep(900, 1500, 0.09, "tri") * env(int(SR * 0.09), 0.004, curve=1.5)
save("squeak", mix(sq, np.concatenate([np.zeros(int(SR * 0.07)), sweep(1500, 1100, 0.08, "tri") * env(int(SR * 0.08), 0.003, curve=2)]) * 0.8))

# --- noclip: reversed falling whoosh with a glitch stutter
fall = lowpass(noise(0.7), 1800) * env(int(SR * 0.7), 0.01, curve=2) + 0.4 * sweep(900, 80, 0.7) * env(int(SR * 0.7), 0.01, curve=2)
rev = fall[::-1]
stut = np.concatenate([rev[: int(SR * 0.05)]] * 3 + [rev])
save("noclip", stut)

# --- respawn drop "plop"
save("respawn", sweep(300, 900, 0.12, "tri") * env(int(SR * 0.12), 0.002, curve=2))

# --- shockwave: deep boom + rising tail
boom = sweep(90, 30, 0.9) * env(int(SR * 0.9), 0.002, curve=3)
save("shockwave", mix(boom, lowpass(noise(0.9), 900) * env(int(SR * 0.9), 0.002, curve=2) * 0.6))

# --- airhorn buzzer (round end)
tt = t(0.75)
horn = sum(np.sign(np.sin(2 * np.pi * f * tt)) * a for f, a in [(233, 1), (277, 0.7), (349, 0.5)])
save("buzzer", lowpass(horn, 2500) * env(len(tt), 0.01, curve=0.6))

# --- countdown beeps
save("beep", np.sin(2 * np.pi * 880 * t(0.12)) * env(int(SR * 0.12), 0.002, curve=1.5))
save("beep_go", np.sin(2 * np.pi * 1320 * t(0.35)) * env(int(SR * 0.35), 0.002, curve=1.2))

# --- card slam: thud + paper flap
save("card_slam", mix(sweep(140, 60, 0.2) * env(int(SR * 0.2), 0.001, curve=5), highpass(noise(0.08), 2500) * env(int(SR * 0.08), 0.001, curve=4) * 0.6))

# --- aura ding (score)
tt = t(0.5)
ding = (np.sin(2 * np.pi * 1047 * tt) + 0.6 * np.sin(2 * np.pi * 1568 * tt)) * env(len(tt), 0.002, d=0.12)
save("aura_ding", ding)

# --- static burst (Rigbot / VHS)
save("static", highpass(noise(0.4), 400) * env(int(SR * 0.4), 0.005, curve=1.2))

# --- TV babble: Rigbot "talking" when a voice line isn't recorded yet
def babble(sec):
    tt = t(sec)
    syll = (np.sin(2 * np.pi * 7.5 * tt + rng.uniform(0, 6)) > -0.2).astype(float)
    syll = lowpass(syll, 40)
    pitch = 140 + 40 * np.sin(2 * np.pi * 1.7 * tt) + 25 * rng.uniform(-1, 1)
    ph = 2 * np.pi * np.cumsum(pitch) / SR
    buzz = np.sign(np.sin(ph)) * 0.6 + np.sin(ph * 2) * 0.4
    form = lowpass(buzz, 1400) - lowpass(buzz, 300) * 0.5
    return form * syll * env(len(tt), 0.01, curve=0.3) + 0.08 * highpass(noise(sec), 2000)
for i in range(3):
    save(f"tv_babble_{i}", babble(1.6 + 0.4 * i))

# --- fluorescent hum loop (1 s, seamless: integer cycles of 60/120 Hz)
tt = t(1.0)
hum = np.sin(2 * np.pi * 120 * tt) + 0.4 * np.sin(2 * np.pi * 240 * tt) + 0.2 * np.sin(2 * np.pi * 360 * tt)
save("hum_loop", hum, peak=0.5)

# --- crowd "ooh" (filtered noise swell)
oo = lowpass(noise(1.1), 700) * np.sin(np.linspace(0, np.pi, int(SR * 1.1)))
save("crowd_ooh", oo)

# --- elevator music: 4 bars, 100 bpm, seamless loop (Imaj7 - vi7 - ii7 - V7 in C)
BPM = 100
beat = 60 / BPM
bars = 4
total = bars * 4 * beat
n = int(SR * total)
out = np.zeros(n)
chords = [[60, 64, 67, 71], [57, 60, 64, 67], [62, 65, 69, 72], [55, 59, 62, 65]]
bass = [36, 33, 38, 31]
mel = [76, 74, 72, 71, 69, 71, 72, 74, 77, 76, 74, 72, 71, 72, 74, 71]
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
def note(m, start, dur, amp, kind="sine"):
    i0 = int(SR * start)
    k = int(SR * dur)
    tt = np.arange(k) / SR
    if kind == "epiano":
        x = (np.sin(2 * np.pi * hz(m) * tt) + 0.3 * np.sin(4 * np.pi * hz(m) * tt)) * np.exp(-tt * 2.5)
    elif kind == "bass":
        x = np.sin(2 * np.pi * hz(m) * tt) * np.exp(-tt * 3)
    else:
        x = np.sin(2 * np.pi * hz(m) * tt) * np.exp(-tt * 4) * (1 + 0.003 * np.sin(2 * np.pi * 5 * tt))
    x *= np.minimum(1, np.arange(k) / 200)
    end = min(n, i0 + k)
    out[i0:end] += amp * x[: end - i0]
for b in range(bars):
    for beat_i in (0, 2):
        for m in chords[b]:
            note(m, (b * 4 + beat_i) * beat, beat * 2, 0.12, "epiano")
    note(bass[b], b * 4 * beat, beat * 1.5, 0.35, "bass")
    note(bass[b] + 7, (b * 4 + 2) * beat, beat * 1.5, 0.28, "bass")
for i, m in enumerate(mel):
    note(m, i * beat, beat * 0.9, 0.16, "sine")
save("elevator_loop", out, MUS, peak=0.7)
print("wrote", len(os.listdir(SFX)), "sfx and", len(os.listdir(MUS)), "music files")
