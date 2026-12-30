"""Synthesises every sound in assets/sounds as crunchy 8-bit-ish 22 kHz mono. Needs numpy.

Run: python tools/make_sounds.py
Names ending in _loop are played on repeat by the game.
"""
import os
import wave
import numpy as np

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
os.makedirs(OUT, exist_ok=True)
R = 22050
rnd = np.random.default_rng(3)


def t(sec): return np.arange(int(R * sec)) / R
def white(sec): return rnd.uniform(-1, 1, int(R * sec))
def env(sec, decay, attack=0.004): x = t(sec); return np.minimum(x / attack, 1) * np.exp(-x * decay)
def sweep(sec, f0, f1, shape=1.0): x = t(sec); f = f0 + (f1 - f0) * (x / sec) ** shape; return np.cumsum(f) / R * 2 * np.pi


def band(x, lo, hi):
    """Circular band-pass, so filtered noise loops without a click."""
    f = np.fft.rfft(x); hz = np.fft.rfftfreq(len(x), 1 / R)
    f *= 1 / (1 + (hz / hi) ** 6) * (1 - 1 / (1 + (hz / max(lo, 1)) ** 6))
    y = np.fft.irfft(f, len(x)); return y / (np.abs(y).max() + 1e-9)


def add(a, b, at=0.0):
    i = int(at * R); n = max(len(a), i + len(b)); out = np.zeros(n); out[:len(a)] += a; out[i:i + len(b)] += b; return out


def save(name, x, vol=0.8):
    x = x / (np.abs(x).max() + 1e-9) * vol
    x = np.round(x * 160) / 160
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32000).astype("<i2").tobytes())


def voice(sec, f0, f1, formants, rough=0.0):
    ph = sweep(sec, f0, f1); src = 2 * ((ph / (2 * np.pi)) % 1) - 1
    src = src * (1 + rough * np.sin(2 * np.pi * 37 * t(sec))) + white(sec) * 0.08
    return sum(band(src, f * 0.85, f * 1.18) * g for f, g in formants)


# Impacts and movement
save("swing", band(white(.22), 500, 2600) * np.sin(np.pi * t(.22) / .22) ** 2, .5)
save("hit", np.sin(sweep(.18, 190, 60)) * env(.18, 22) + band(white(.18), 300, 2400) * env(.18, 50) * .8)
save("slap", band(white(.16), 900, 6000) * env(.16, 45) + np.sin(sweep(.16, 420, 160)) * env(.16, 40) * .5)
save("clang", sum(np.sin(2 * np.pi * f * t(.5)) * env(.5, d) for f, d in ((523, 9), (1187, 12), (1731, 14), (2690, 20))) + band(white(.5), 1000, 5000) * env(.5, 60))
save("step", band(white(.09), 120, 900) * env(.09, 55), .35)
save("jump", band(white(.12), 200, 1400) * env(.12, 25), .4)
save("splat", band(white(.3), 200, 1500) * env(.3, 16) + np.sin(sweep(.3, 260, 70)) * env(.3, 20))
# Kitchen
x = band(white(2.0), 2500, 9000) * .5
for _ in range(90):
    i = rnd.integers(0, len(x) - 400); x[i:i + 300] += rnd.uniform(-1, 1, 300) * np.exp(-np.arange(300) / 40) * rnd.uniform(.4, 1.4)
save("sizzle_loop", x, .5)
x = np.zeros(2 * R)
for _ in range(46):
    s = rnd.uniform(.04, .1); f = rnd.uniform(180, 520); b = np.sin(sweep(s, f, f * 1.9)) * np.sin(np.pi * t(s) / s); i = rnd.integers(0, len(x) - len(b)); x[i:i + len(b)] += b
save("bubble_loop", x, .5)
wob = 1 + .3 * np.sin(2 * np.pi * 7 * t(1.0)); save("pour_loop", band(white(1.0), 600, 3000) * wob, .45)
save("place", band(white(.12), 1500, 7000) * env(.12, 30) + np.sin(sweep(.12, 300, 180)) * env(.12, 40) * .6, .6)
save("flip", band(white(.2), 1800, 8000) * env(.2, 16), .55)
save("squirt", band(white(.24), 400, 1900) * (1 + .7 * np.sin(2 * np.pi * 45 * t(.24))) * env(.24, 9), .5)
save("dump", add(band(white(.7), 200, 2200) * env(.7, 5), np.sin(sweep(.3, 240, 60)) * env(.3, 12), .05))
# Feedback
ding = lambda f, s=.35, d=9: (np.sin(2 * np.pi * f * t(s)) + .4 * np.sin(2 * np.pi * f * 2.76 * t(s))) * env(s, d)
save("ready", ding(1568, .3, 12), .5)
save("cash", add(add(band(white(.08), 1500, 7000) * env(.08, 40), ding(1976, .5, 8), .06), ding(2637, .5, 8), .13), .6)
save("bad", add(np.sign(np.sin(2 * np.pi * 155 * t(.16))) * env(.16, 5), np.sign(np.sin(2 * np.pi * 116 * t(.26))) * env(.26, 6), .16), .35)
save("pickup", add(ding(784, .2, 14), ding(1175, .3, 11), .07), .5)
save("powerup", add(add(add(ding(523, .3), ding(659, .3), .08), ding(784, .3), .16), ding(1047, .5, 7), .24), .55)
save("tick", band(white(.03), 1500, 6000) * env(.03, 120), .3)
save("alert", add(ding(880, .3, 7), ding(698, .4, 7), .18), .55)
x = np.zeros(1)
for i, f in enumerate((523, 523, 523, 659, 784, 659, 784, 1047)): x = add(x, (np.sign(np.sin(2 * np.pi * f * t(.4))) * .3 + ding(f, .4, 4)) * env(.4, 5), i * .14)
save("win", x, .6)
# People
save("vomit", add(voice(.55, 170, 90, ((500, 1), (900, .7)), .9) * env(.55, 2, .05), band(white(.6), 250, 1700) * env(.6, 5) * .8, .3))
save("scream", voice(.7, 520, 380, ((900, 1), (1400, .8), (2800, .5)), .3) * env(.7, 3, .03), .55)
save("ouch", voice(.22, 260, 150, ((650, 1), (1100, .7)), .3) * env(.22, 9, .01), .6)
save("die", voice(.8, 240, 70, ((600, 1), (1000, .6)), .6) * env(.8, 3, .02), .7)
save("groan", voice(1.1, 95, 70, ((450, 1), (800, .5)), 1) * np.sin(np.pi * t(1.1) / 1.1), .6)
save("yum", add(voice(.2, 190, 230, ((300, 1), (900, .3))) * env(.2, 6, .03), voice(.3, 240, 180, ((400, 1), (1000, .4))) * env(.3, 6, .03), .2), .45)
save("piss_loop", band(white(1.0), 1400, 5200) * (1 + .4 * np.sin(2 * np.pi * 11 * t(1.0))), .35)
x = np.zeros(int(.75 * R)); ph = np.cumsum(70 + 45 * band(white(.75), 2, 14)) / R
x = np.sign(np.sin(2 * np.pi * ph)) * .5 * (0.6 + .4 * band(white(.75), 5, 30)) + band(white(.75), 150, 1300) * .7
save("squelch", band(x, 60, 1800) * np.minimum(t(.75) * 30, 1) * np.exp(-t(.75) * 2.4) * (1 + .6 * np.sin(2 * np.pi * 19 * t(.75))), .8)
x = np.tanh(2.5 * (band(white(1.1), 60, 1400) * env(1.1, 7, .002) + np.sin(sweep(1.1, 170, 30)) * env(1.1, 9, .002)))
for k in range(12): x = add(x, band(white(.12), 250, 2200) * env(.12, 35) * rnd.uniform(.15, .5), rnd.uniform(.15, .85))
save("burst", x, .95)
save("gurgle", sum(np.sin(sweep(1.0, f, f * .7) + 6 * np.sin(2 * np.pi * r2 * t(1.0))) for f, r2 in ((90, 9), (140, 13), (200, 7))) * np.sin(np.pi * t(1.0)), .5)
# Weapons and abilities
save("gun", band(white(.4), 150, 6000) * env(.4, 16, .001) + np.sin(sweep(.4, 180, 40)) * env(.4, 18, .001))
save("empty", band(white(.05), 2500, 8000) * env(.05, 90), .4)
save("rocket", band(white(.9), 200, 2600) * env(.9, 4, .02), .7)
save("explode", np.tanh(3 * (band(white(1.7), 30, 900) * env(1.7, 3, .002) + np.sin(sweep(1.7, 90, 24)) * env(1.7, 4, .002))), .95)
save("whip", add(band(white(.2), 800, 4000) * np.sin(np.pi * t(.2) / .2) ** 3 * .5, band(white(.12), 1500, 9000) * env(.12, 50, .001), .15), .7)
save("boing", np.sin(sweep(.4, 130, 360, .5) + 5 * np.sin(2 * np.pi * 16 * t(.4))) * env(.4, 7), .7)
save("gas_loop", band(white(1.0), 90, 420) * (1 + .8 * np.sign(np.sin(2 * np.pi * 31 * t(1.0)))) + band(white(1.0), 1500, 4000) * .15, .5)
save("shake", band(white(.12), 1500, 5000) * np.sin(np.pi * t(.12) / .12), .4)
save("spray", band(white(.8), 900, 7000) * env(.8, 4, .01), .6)
save("beep", np.sign(np.sin(2 * np.pi * 1400 * t(.07))) * env(.07, 10), .35)
x = t(4.0); save("plane", (np.sin(sweep(4.0, 1500, 380) + 3 * np.sin(2 * np.pi * 7 * x)) * .5 + band(white(4.0), 100, 900) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 19 * x))) * .7) * (x / 4.0) ** 1.2, .8)  # a falling whistle and a propeller
save("fuse_loop", band(white(1.0), 3000, 9000) * (1 + .5 * np.sin(2 * np.pi * 23 * t(1.0))), .3)
x = np.sign(np.sin(2 * np.pi * 42 * t(1.0))) * .3 + np.sin(2 * np.pi * 84 * t(1.0)) * .5 + band(white(1.0), 80, 500) * .4; save("engine_loop", x, .5)
# Ambience: a murmuring crowd by day, crickets by night
x = band(white(8.0), 150, 700) * .25
for _ in range(110):
    s = rnd.uniform(.12, .35); f = rnd.uniform(100, 230); v = voice(s, f, f * rnd.uniform(.8, 1.2), ((rnd.uniform(400, 750), 1), (rnd.uniform(900, 1900), .4))) * np.sin(np.pi * t(s) / s) * rnd.uniform(.1, .5)
    i = rnd.integers(0, len(x) - len(v)); x[i:i + len(v)] += v
save("crowd_loop", x, .4)
x = band(white(4.0), 200, 900) * .06
for c, f in ((0.0, 4100), (.37, 4450)):
    for k in range(4):
        for j in range(3):
            b = np.sin(2 * np.pi * f * t(.05)) * np.sin(np.pi * t(.05) / .05) * .5; i = int((c + k + j * .07) * R); x[i:i + len(b)] += b
save("night_loop", x, .3)

# Music: a silly minor-key market groove, 16 bars, plucked lead over bass and hand drum.
beat = 60 / 112; bars = 16; length = bars * 4 * beat; song = np.zeros(int(length * R) + R)
def put(x, at):
    i = int(at * R); song[i:i + len(x)] += x[:len(song) - i]
def note(n): return 440 * 2 ** ((n - 69) / 12)
def pluck(n, s=.45): f = note(n); return (np.sin(2 * np.pi * f * t(s)) + .5 * np.sign(np.sin(2 * np.pi * f * t(s))) * .5 + .3 * np.sin(4 * np.pi * f * t(s))) * env(s, 7)
def bass(n): f = note(n); return (2 * np.abs(2 * ((f * t(.32)) % 1) - 1) - 1) * env(.32, 6) * 1.3
roots = [45, 45, 46, 45, 50, 50, 52, 45] * 2
A = [69, None, 70, 73, 74, None, 73, 70, 69, None, 67, 69, 70, 69, None, None]
B = [76, None, 74, 73, 74, 73, 70, None, 69, 70, 73, 70, 69, None, 64, None]
for b in range(bars):
    base = b * 4 * beat
    for i, off in enumerate((0, .75, 1.5, 2, 3, 3.5)): put(bass(roots[b] + (12 if i in (2, 5) else 0) - 12 + 12) * .55, base + off * beat)
    for off in (0, 1.5, 2.5): put(np.sin(sweep(.16, 150, 60)) * env(.16, 20) * .9, base + off * beat)
    for off in (1, 3, 3.5): put(band(white(.08), 1200, 5000) * env(.08, 45) * .4, base + off * beat)
    for off in np.arange(.5, 4, 1): put(band(white(.03), 5000, 10000) * env(.03, 100) * .16, base + off * beat)
    mel = (A if b % 4 < 2 else B) if b >= 4 else (A if b >= 2 else [])
    half = mel[:8] if b % 2 == 0 else mel[8:]
    for i, n in enumerate(half):
        if n: put(pluck(n + (0 if b < 12 else 12)) * .34, base + i * .5 * beat)
n = int(length * R); song[:len(song) - n] += song[n:]; save("music_loop", song[:n], .55)
# Answering the call of nature
x = np.zeros(int(1.1 * R)); wob = 62 + 38 * band(white(1.1), 1, 11) + 20 * np.sin(2 * np.pi * 3 * t(1.1)); ph = np.cumsum(wob) / R
x = np.tanh(3 * np.sin(2 * np.pi * ph) ** 5) * (0.75 + .25 * band(white(1.1), 10, 40)) + band(white(1.1), 200, 1200) * .15
save("fart", band(x, 50, 1500) * np.minimum(t(1.1) * 40, 1) * np.clip((1.1 - t(1.1)) * 5, 0, 1), .85)
x = add(np.sin(sweep(.16, 240, 720, 2.0)) * env(.16, 16, .01), band(white(.35), 500, 3500) * env(.35, 14) * .7, .03)
save("plop", add(x, np.sin(sweep(.1, 420, 900)) * env(.1, 30, .01) * .5, .16), .85)
x = voice(1.0, 105, 165, ((420, 1), (900, .5), (2300, .15)), .7) * np.sin(np.pi * t(1.0)) ** .5
save("strain", x * (.75 + .25 * np.sin(2 * np.pi * 13 * t(1.0))), .75)
x = voice(.9, 170, 95, ((560, 1), (1000, .6)), .1) * np.sin(np.pi * t(.9)) ** .6
save("relief", x + band(white(.9), 600, 3000) * .12 * np.sin(np.pi * t(.9)), .6)
# Traffic
save("horn", np.tanh(2.2 * sum(np.sin(2 * np.pi * f * t(.55)) for f in (415, 523, 830, 1046)) * .5) * np.minimum(t(.55) * 60, 1) * np.clip((.55 - t(.55)) * 18, 0, 1), .5)
# Chaos
x = band(white(4.0), 60, 480) * (1 + .45 * np.sin(2 * np.pi * .5 * t(4.0))) + band(white(4.0), 500, 1500) * .28 * (1 + .7 * np.sin(2 * np.pi * .75 * t(4.0)))
save("wind_loop", x, .8)
# Abilities
save("slam", np.tanh(2.6 * (np.sin(sweep(.9, 120, 26)) * env(.9, 6, .002) + band(white(.9), 40, 700) * env(.9, 8, .002))) + band(white(.9), 300, 2500) * .25 * env(.9, 7), .95)
save("spin", band(white(1.4), 500, 3800) * np.maximum(np.sin(2 * np.pi * 9 * t(1.4)), 0) ** 2 * np.minimum((1.4 - t(1.4)) * 5, 1), .6)
save("parry", sum(np.sin(2 * np.pi * f * t(.45)) * env(.45, d) for f, d in ((1870, 10), (2790, 13), (4310, 18))) + band(white(.45), 1500, 9000) * env(.45, 45, .001) * 1.5, .7)
save("splash", band(white(.7), 500, 6000) * env(.7, 6, .01) * (1 + .5 * np.sin(2 * np.pi * 17 * t(.7))) + np.sin(sweep(.7, 300, 90)) * env(.7, 14) * .4, .7)
save("burn", band(white(.35), 2500, 9000) * env(.35, 10, .01) * (1 + .6 * np.sin(2 * np.pi * 37 * t(.35))), .5)
save("steam", band(white(2.2), 1800, 9000) * np.minimum(t(2.2) * 8, 1) * np.exp(-t(2.2) * 1.4), .7)
x = band(white(1.0), 180, 1900) * (1 + .7 * np.sin(2 * np.pi * 13 * t(1.0)) + .4 * np.sin(2 * np.pi * 29 * t(1.0))) + voice(1.0, 120, 120, ((480, 1), (900, .7)), .9) * .5
save("puke_loop", x, .7)
print(len(os.listdir(OUT)), "sounds")
