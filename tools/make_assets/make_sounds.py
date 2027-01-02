"""Makes every sound in assets/sounds out of the Essentials Series by NOX SOUND (CC0, in online_resources).

Run: python tools/make_assets/make_sounds.py [name ...]      Needs numpy and ffmpeg.

A sound is a list of takes: gun_1.wav, gun_2.wav ... The game picks another one each time and shifts its pitch a little.
Voices come from four people: ouch_m1_1.wav is the first man, ouch_f2_1.wav the second woman.
Names ending in _loop are played on repeat and have one take.
The pack has no bells, no farts and no music. Those are still made here, with the pack for everything that is struck.
"""
import glob
import multiprocessing
import os
import subprocess
import sys
import unicodedata
import wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(HERE, "..", "..", "online_resources", "Essentials_Series_NOX_SOUND")
OUT = os.path.join(HERE, "..", "..", "assets", "sounds")
R = 32000
ONLY = sys.argv[1:]
rnd = np.random.default_rng(3)
FILES = {}
for folder, _, names in os.walk(PACK):
    for n in names:
        if n.endswith(".wav"):
            FILES[unicodedata.normalize("NFKD", n[:-4])] = os.path.join(folder, n)
if not FILES:
    sys.exit("The sound pack is not in " + PACK)


# --- Tools ----------------------------------------------------------------

def t(sec): return np.arange(int(R * sec)) / R
def white(sec): return rnd.uniform(-1, 1, int(R * sec))
def env(sec, decay, attack=0.003): x = t(sec); return np.minimum(x / attack, 1) * np.exp(-x * decay)


def band(x, lo=0, hi=1e6):
    """Circular band-pass."""
    f = np.fft.rfft(x); hz = np.fft.rfftfreq(len(x), 1 / R)
    return np.fft.irfft(f / (1 + (hz / hi) ** 6) * (1 - 1 / (1 + (hz / max(lo, 1)) ** 6)), len(x))


_read = {}
def clip(name, semi=0.0, start=0.0, sec=None):
    """A recording from the pack, moved by so many semitones (12 is an octave). Times are in the original."""
    rate = int(round(R / 2 ** (semi / 12)))
    key = (name, rate, start, sec)
    if key not in _read:
        cut = (["-ss", str(start)] if start else []) + (["-t", str(sec)] if sec else [])
        raw = subprocess.run(["ffmpeg", "-v", "error", *cut, "-i", FILES[name], "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        _read[key] = np.frombuffer(raw, "<f4").astype(float)
    return _read[key].copy()


def trim(x, floor=0.03, lead=0.004):
    """Off with the silence at both ends."""
    n = R // 200; e = np.sqrt(np.convolve(x * x, np.ones(n) / n, "same")); on = np.where(e > e.max() * floor)[0]
    return x[max(on[0] - int(lead * R), 0):on[-1] + 1]


def even(x): return x / (np.abs(x).max() + 1e-9)
def hit(name, semi=0.0, lo=0, hi=1e6):
    x = even(band(trim(clip(name, semi)), lo, hi)); n = min(int(.03 * R), len(x) // 4); x[-n:] *= np.linspace(1, 0, n)  # or it ends in a click
    return x
def short(x, sec, fade=0.05): x = x[:int(sec * R)].copy(); n = min(int(fade * R), len(x)); x[-n:] *= np.linspace(1, 0, n) ** 1.5; return x


def mix(*layers):
    """Layers are (sound, loudness, seconds from the start)."""
    out = np.zeros(max(int(l[2] * R if len(l) > 2 else 0) + len(l[0]) for l in layers))
    for l in layers:
        i = int(l[2] * R) if len(l) > 2 else 0
        out[i:i + len(l[0])] += l[0] * l[1]
    return out


def around(x, sec, other=1.0):
    """Goes round without a seam: the end fades into the start."""
    n = int(sec * R); m = min(int(other * R), len(x) - n); y = x[:n].copy(); up = np.sin(np.linspace(0, np.pi / 2, m))
    y[:m] = y[:m] * up + x[n:n + m] * np.sqrt(1 - up ** 2)
    return y


def events(name, count, sec, semi=0.0, gap=0.5):
    """The loudest moments of a long recording."""
    x = clip(name, semi); n = int(.02 * R); e = np.sqrt(np.convolve(x * x, np.ones(n) / n, "same")); out = []
    for _ in range(count):
        i = int(np.argmax(e)); a = max(i - int(sec * .35 * R), 0); y = x[a:a + int(sec * R)].copy()
        e[max(i - int(gap * R), 0):i + int(gap * R)] = 0
        y *= np.minimum(1, np.minimum(np.arange(len(y)), np.arange(len(y))[::-1]) / (.03 * R)); out.append(even(y))
    return out


def heard(x, loop):
    """How loud it seems, in dB: A-weighted, over the loudest tenth of a second."""
    x = np.concatenate([x, np.zeros(R // 5)]); f2 = (np.fft.rfftfreq(len(x), 1 / R) + 1e-9) ** 2
    a = 12194 ** 2 * f2 * f2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2)) * 1.2589
    y = np.fft.irfft(np.fft.rfft(x) * a, len(x)) ** 2; n = R // 10
    return 10 * np.log10((y[:-R // 5].mean() if loop else np.convolve(y, np.ones(n) / n, "valid").max()) + 1e-12)


jobs = []
def save(*job):
    if not ONLY or job[0] in ONLY or job[0].rsplit("_", 1)[0] in ONLY:
        jobs.append(job)


def write(number):
    """Every take ends up as loud as the next one."""
    global rnd
    name, takes, loud = jobs[number]; made = []
    rnd = np.random.default_rng(sum(map(ord, name)))  # the same again next time
    loop = name.endswith("_loop")
    takes = takes() if callable(takes) else takes
    for old in glob.glob(os.path.join(OUT, name + ".wav")) + ([] if loop else glob.glob(os.path.join(OUT, name + "_[0-9]*.wav"))):
        os.remove(old)
    for i, x in enumerate(takes):
        x = band(np.concatenate([x, np.zeros(0 if loop else R // 50)]), 35)
        if not loop:
            n = min(int(.012 * R), len(x) // 4); x[-n:] *= np.linspace(1, 0, n); x[:32] *= np.linspace(0, 1, 32)
        x = even(x); want = loud
        for _ in range(4):  # rounding off the peaks makes it a little softer again
            x = x * 10 ** ((want - heard(x, loop)) / 20); big = np.abs(x) > .6
            x[big] = np.sign(x[big]) * (.6 + .37 * np.tanh((np.abs(x[big]) - .6) / .37))
        file = name if loop else "%s_%d" % (name, i + 1)
        with wave.open(os.path.join(OUT, file + ".wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32000).astype("<i2").tobytes())
        made.append((file, round(len(x) / R, 2), round(heard(x, loop), 1), round(np.abs(x).max(), 2)))
    return made


def bell(f, sec=.9, d=6, soft=1.0):
    return sum(np.sin(2 * np.pi * f * r * t(sec) + i) * env(sec, d * k) * g for i, (r, g, k) in enumerate(((1, 1, 1), (2.0, .35 * soft, 1.5), (2.76, .22 * soft, 2.2), (5.4, .1 * soft, 4))))


WHO = {"m1": "Voice_Male_V1_", "m2": "Voice_Male_V2_", "f1": "Voice_Female_V1_", "f2": "Voice_Female_V2_"}
def said(who, what, semi=0.0): return hit(WHO[who] + what, semi)
def voices(name, loud, table, then=lambda x, i, who: x, semi=0.0):
    """Table: per person, a list of "Kind:numbers"."""
    for who, kinds in table.items():
        def takes(who=who, kinds=kinds):
            out = []
            for k in kinds.split():
                kind, numbers = k.split(":")
                for n in numbers.split(","):
                    out.append(then(said(who, "%s_Mono_%02d" % (kind, int(n)), semi), len(out), who))
            return out
        save("%s_%s" % (name, who), takes, loud)


def foot(kind, n, semi=0.0, lo=0, hi=1e6): return hit("Footsteps_%s_%02d" % (kind, n), semi, lo, hi)
def truck(kind, n, semi=0.0, lo=0, hi=1e6): return hit("Vehicle_Truck_%s_%02d" % (kind, n), semi, lo, hi)
def car(kind, semi=0.0, lo=0, hi=1e6): return hit("Vehicle_Car_" + kind, semi, lo, hi)
def noise(name, sec, decay, semi=0.0, lo=0, hi=1e6, at=2.0, attack=.004): return even(band(clip(name, semi, at, sec * 2 ** (semi / 12) + .1)[:int(sec * R)], lo, hi)[:int(sec * R)]) * env(sec, decay, attack)

FALLS = next(n for n in FILES if n.startswith("Ambiance_Waterfall_Ribeira"))
SPRING = "Ambiance_Hot_Spring_Furnas_Caldeiras_Loop_Stereo_%02d"
FIRE = "Ambiance_Fire_Big_Loop_Mono"
CAMP = "Ambiance_Firecamp_Small_Loop_Mono"
STREAM = "Ambiance_Stream_Light_Skaftafell_Loop_Stereo_01"
BROOK = "Ambiance_Stream_Light_Skaftafell_Loop_Stereo_02"  # gurgles the most
COAT = "Cloth_Winter_Coat_Throw_Moderate_Stereo"
FALLS_BIG = "Ambiance_Waterfall_Strong_Loop_Stereo"

# --- Moving about and hitting things ---------------------------------------
save("step", lambda: [short(foot("Rock_Walk", i, s), .3) for i, s in zip(range(1, 10), (0, -1, 1, 0, -2, 0, 1, -1, 0))] + [short(foot("Rock_Run", i, -1), .3) for i in (2, 3, 7, 9)], -27)
save("swing", lambda: [band(x, 250, 7000) for x in events(COAT, 6, .3, 5)], -18.5)
save("boing", lambda: [mix((x, .7), (short(foot("MetalV2_Jump_Land", i, 4), .6, .3), .6, .1)) for i, x in zip((1, 2, 3), events(COAT, 3, .36, 1))], -17)
save("slap", lambda: [mix((foot("Mud_Jump_Land", m, 2, 150), .7), (foot("Wood_Jump_Land", w, s), 1), (short(foot("Rock_Jump_Land", r, 5, 400), .12), .5)) for m, w, r, s in ((3, 1, 1, 0), (5, 2, 2, -2), (2, 1, 4, 2), (1, 2, 5, 1), (3, 2, 6, -4))], -18)
save("clang", lambda: [mix((foot(k, i, s), 1), (truck("Back_Door_Closing_Exterior_Mono", b, 3), .5)) for k, i, s, b in (("MetalV1_Jump_Land", 1, 3, 1), ("MetalV2_Jump_Land", 1, 5, 2), ("MetalV1_Jump_Land", 3, 6, 4), ("MetalV2_Jump_Land", 3, 2, 5), ("MetalV1_Jump_Land", 4, 1, 3))], -14.5)
save("splat", lambda: [mix((foot("Mud_Jump_Land", i, s), 1), (short(foot("Water_Jump_Light", w, -5), .4, .25), .35, .01)) for i, s, w in ((1, 0, 1), (2, -2, 2), (3, 1, 3), (4, -1, 4), (5, -3, 6), (3, -5, 2))], -19)
save("squelch", lambda: [mix((foot("Mud_Jump_Land", a, -5), 1), (foot("Mud_Walk", b, -3, 120), .7, .12), (foot("Mud_Walk", c, -7, 120), .8, .3), (foot("Mud_Run", 5, -4, 120), .5, .46)) for a, b, c in ((1, 1, 2), (3, 3, 6), (4, 8, 1), (5, 2, 8))], -17.5)

# --- Cooking ---------------------------------------------------------------
def crackle(sec):
    x = band(clip(CAMP), 900); x = np.tile(even(x), 2); a = even(band(clip(FALLS, 0, 3, sec + 2), 2500))
    n = int((sec + 1) * R); return x[:n] * 1.0 + a[:n] * .16
save("sizzle_loop", lambda: [around(crackle(7.5), 7.5)], -24.5)
def lay(*layers):
    """Long sounds on top of each other, as (sound, loudness), as far as the shortest one goes."""
    n = min(len(x) for x, _ in layers); return sum(even(x[:n]) * g for x, g in layers)
save("bubble_loop", lambda: [around(lay((np.tanh(4 * even(band(clip(BROOK, -4, 1, 9), 120, 2600))), 1), (np.tanh(4 * even(band(clip(BROOK, -7, 11, 8), 90, 1800))), .8), (band(clip(SPRING % 2, 2, 4, 14), 100, 3000), .3)), 9)], -23)
save("place", lambda: [mix((short(foot("Wood_Run", i, s), .2), 1), (short(foot("Tile_Run", j, 4), .15), .5)) for i, j, s in ((1, 1, 2), (3, 2, 4), (6, 5, 0), (5, 6, 3))], -20)
save("flip", lambda: [mix((short(foot("MetalV2_Run", i, 7, 300), .18), .8), (noise(FALLS, .32, 11, 0, 2500, 12000, a), .4, .05)) for i, a in ((1, 2), (5, 4), (11, 6), (12, 8))], -18)
save("squirt", lambda: [mix((short(foot("WaterV1_Walk", i, s), .35, .15), 1), (short(foot("Mud_Walk", m, 5), .25), .7)) for i, s, m in ((1, -3, 1), (4, -5, 2), (5, -7, 6), (8, -6, 8))], -20)
save("dump", lambda: [mix((truck("Trunk_Closing_Mono", a, 2), .8), (foot("Mud_Jump_Land", b, -3), .9, .1), (foot("Mud_Jump_Land", c, -6), .6, .28)) for a, b, c in ((2, 1, 3), (3, 3, 5), (8, 5, 1))], -17)
save("dig", lambda: [mix((even(p), .8), (car("Keys_Mono_%02d" % k, -3), .25, .1), (foot("Leaves_Walk", l, -2), .8, .22), (short(foot("MetalV1_Run", m, 5), .25), .3, .4)) for p, k, l, m in zip(events("Cloth_Coat_PickUp_Stereo", 4, .6), (1, 2, 4, 5), (1, 2, 3, 4), (3, 8, 9, 14))], -17.5)
save("pickup", lambda: [mix((hit("Backpack_Small_Polyester_PickUp_Stereo", s), .9), (car("Button_Mono_02", s), .3, .1)) for s in (2, 4, 6)], -17)
save("ready", lambda: [mix((bell(1318.5 * 2 ** (s / 12), .8, 7, .7), .55), (short(foot("Tile_Run", i, 7, 500), .15), .6)) for s, i in ((0, 1), (0, 2), (2, 5))], -16)
save("cash", lambda: [mix((car("Glove_Box_Interior_Mono_%02d" % i, 3), .8), (car("Keys_Mono_%02d" % k, 2), .9, .08), (car("Keys_Mono_%02d" % j, 5), .6, .2), (bell(1760, .7, 8, .6), .22, .06), (bell(2349, .7, 8, .6), .2, .14)) for i, k, j in ((1, 1, 3), (2, 4, 2), (3, 2, 1))], -14)
save("tick", lambda: [car("Button_Mono_02", s) for s in (0, 2)], -26)
save("bad", lambda: [mix((noise(FALLS, .7, 6, s, 1500, 12000, a), .7), (foot("Wood_Jump_Land", 1, -5), .8)) for s, a in ((0, 1), (-2, 5), (2, 9))], -18.5)
save("burn", lambda: [noise(FALLS, .4, 9, s, 1800, 14000, a) for s, a in ((3, 1), (1, 6))], -18)
save("steam", lambda: [noise(FALLS, 2.2, 1.6, 2, 1200, 14000, 3, .1)], -13)
save("shake", lambda: [band(short(foot("WaterV1_Walk", i, 4), .16), 300) for i in (1, 4, 6, 8)], -20)
save("spray", lambda: [mix((noise(FALLS, .9, 4.5, s, 900, 12000, a, .01), 1), (short(foot("Water_Jump_Light", w, 3), .7, .4), .6)) for s, a, w in ((3, 2, 3), (1, 7, 4), (5, 11, 2))], -14)
save("splash", lambda: [foot("Water_Jump_Light", i, s) for i, s in ((1, -2), (3, -1), (4, 0), (6, -3))], -16)
save("plop", lambda: [short(foot("Water_Jump_Light", i, s, 0, 5000), .55, .3) for i, s in ((5, -2), (4, -5), (6, -4), (5, -5))], -17)

# --- News ------------------------------------------------------------------
def tune(notes, step, sec=1.0, d=5): return mix(*[(bell(440 * 2 ** ((n - 69) / 12), sec, d, .6), .6, i * step) for i, n in enumerate(notes)])
save("powerup", lambda: [tune((72, 76, 79, 84), .07)], -17)
save("alert", lambda: [tune((81, 77), .17, .9, 5)], -16)
save("beep", lambda: [car("Button_Mono_03", 9)], -15)

# --- People ----------------------------------------------------------------
voices("ouch", -17.5, {"m1": "Hit_Short:1,2,4,5,7,9,11", "m2": "Hit_Short:1,2,3,4,5,6,8", "f1": "Hit_Short:1,3,6,9,12,15,18,22", "f2": "Hit_Short:1,3,4,5,6,7,10"})
voices("grunt", -21, {"m1": "Attack_Short:2,4,6,7,9", "m2": "Attack_Short:1,2,4,7,10", "f1": "Attack:2,4,7,9", "f2": "Attack:1,2,4,5,8"})
voices("die", -16.5, {"m1": "Pain:1,3,7,11 Hit:1", "m2": "Pain:1,3 Hit:1,2,5", "f1": "Pain:5,8 Hit:1,2,3", "f2": "Pain:1,2,5 Hit:1"})
voices("scream", -14.5, {"m1": "Pain:2,4,18,20", "m2": "Pain:2,4 Hit:6,8", "f1": "Pain:4,7 Surprise_Vowel:3,8", "f2": "Attack:3,9 Pain:1,4"})
voices("groan", -20.5, {"m1": "Effort:4,14,15", "m2": "Effort:5,7,9,12", "f1": "Effort:7,9 Pain:6", "f2": "Effort:5,6 Pain:5"}, semi=-6)
voices("yum", -19.5, {"m1": "Nod:1,3 Reflexion_Mouth_Close:4,5 Laugh_Short:5,7", "m2": "Nod:2,3,5 Reflexion_Mouth_Close:2,4 Laugh_Short:5,8", "f1": "Nod:4,7 Reflexion_Mouth_Close:3,8,10 Laugh_Short:7,15", "f2": "Reflexion_Mouth_Close:2,4,6 Laugh_Short:2,3,5"})
voices("strain", -18.5, {"m1": "Effort:1,5,9,14", "m2": "Effort:3,4,5,11", "f1": "Effort:1,2,4,9", "f2": "Effort:2,5,6"}, semi=-1)
voices("relief", -18.5, {"m1": "Reflexion_Mouth_Open:2,4 Reflexion_Mouth_Close:3", "m2": "Sigh:5 Reflexion_Mouth_Open:4,5", "f1": "Sigh:5,8 Reflexion_Mouth_Open:5", "f2": "Reflexion_Mouth_Open:1,3,4"}, semi=-1)
def retch(x, i, who):
    a = i % 4
    return mix((np.tanh(x * 2.2), .8), (foot("Mud_Jump_Land", (1, 3, 4, 5)[a], -4), .9, .28), (foot("WaterV2_Walk", a + 1, -5, 80, 6000), .8, .3), (foot("Mud_Walk", a + 1, -6, 100), .6, .62))
voices("vomit", -17.5, {"m1": "Cough_Multiple_Important:1,2 Cough_Multiple:3", "m2": "Cough_Multiple:2,3,5", "f1": "Cough_Multiple:3,4,7", "f2": "Cough_Multiple:4,5,6"}, retch, -4)

# --- Bodies ----------------------------------------------------------------
save("gurgle", lambda: [np.tanh(3 * even(band(clip(BROOK, p, a, 1.6), 70, 1500)))[:int(1.1 * R)] * np.sin(np.pi * t(1.1) / 1.1) ** .7 for p, a in ((-10, 3), (-12, 7), (-9, 12), (-14, 17))], -23)
def fart(sec, low, high, wet, seed):
    g = np.random.default_rng(seed); x = np.zeros(int(sec * R)); at = 0.0  # lips that open whenever the pressure gets too much
    while at < sec - .05:
        u = at / sec; f = low + (high - low) * np.sin(np.pi * u) ** 1.5; gap = g.normal(1, .16) / f; n = int(.03 * R); i = int(at * R); k = np.arange(min(n, len(x) - i)) / R
        x[i:i + len(k)] += (np.sin(2 * np.pi * 210 * k) + .6 * np.sin(2 * np.pi * 480 * k) + .35 * np.sin(2 * np.pi * 1150 * k) + g.normal(0, .5, len(k))) * np.exp(-k * 170) * g.uniform(.55, 1)
        at += max(gap, .003) * (3 if g.random() < .025 else 1)
    x = even(band(x, 60, 2600)) * np.minimum(t(sec)[:len(x)] * 30, 1) * np.clip((sec - t(sec)[:len(x)]) * 7, 0, 1)
    return mix((x, 1), (foot("Mud_Walk", 1 + seed % 8, -3, 150), wet, sec * .45), (foot("Mud_Jump_Land", 1 + seed % 5, -2, 150), wet, sec * .8))
save("fart", lambda: [fart(.9, 55, 105, .3, 1), fart(1.2, 48, 80, .5, 2), fart(.5, 80, 150, .15, 3), fart(1.0, 60, 125, .6, 4), fart(.7, 45, 70, .4, 7)], -19.5)
save("burst", lambda: [mix((truck("Trunk_Closing_Stereo", a, -4), .8), (foot("Mud_Jump_Land", b, -7), 1), (foot("Water_Jump_Light", c, -6), .7, .02), *[(foot("Mud_Walk", 1 + (i * 3 + b) % 8, rnd.uniform(-5, 3)), rnd.uniform(.25, .6), .2 + i * .11 + rnd.uniform(0, .06)) for i in range(7)]) for a, b, c in ((1, 1, 2), (3, 3, 1), (4, 5, 3), (5, 4, 6))], -13)
save("piss_loop", lambda: [around(lay((np.tanh(3 * even(band(clip(STREAM, 3, 5, 9), 500, 11000))), 1), (band(clip("Ambiance_Waterfall_Calm_Loop_Stereo", 5, 3, 10), 900, 9000), .35)), 5)], -21.5)
save("puke_loop", lambda: [around(lay((np.tanh(4 * even(band(clip(BROOK, -9, 2, 5), 80, 2600))), 1), (band(clip(SPRING % 1, -2, 12, 8), 80, 2600), .4)), 5)], -19)
save("gas_loop", lambda: [around(lay((band(clip("Vehicle_Truck_Idle_Exterior_Front_Loop_Stereo_01", -5, 2, 5), 50, 700), 1), (band(clip(FALLS, 0, 2, 8), 1500, 8000), .1)), 5)], -26)

# --- Bangs -----------------------------------------------------------------
save("gun", lambda: [mix((short(white(.12), .12) * env(.12, 55, .0005), .7), (short(foot("Rock_Jump_Land", i, 2), .3), 1), (car("Trunk_Close_Impact_Mono", s), .9), (car("Hand_Brake_Mono_01", 3), .25, .1), (truck("Trunk_Closing_Stereo", 6, -7, 0, 1800), .4, .03)) for i, s in ((1, 0), (4, 1), (6, -1))], -14)
save("rocket", lambda: [mix((noise(FIRE, 1.1, 3, 7, 60, 4000, 1, .02), .8), (noise(FALLS, 1.1, 4, -5, 200, 6000, 4, .02), .8), (car("Trunk_Close_Impact_Mono", -2), .7))], -14.5)
def boom(a, b, w):
    x = mix((truck("Trunk_Closing_Stereo", a, -12), 1), (truck("Trunk_Closing_Stereo", b, -5), .7), (foot("Rock_Jump_Land", w, -7), .8), (noise(FALLS_BIG, 2.0, 2.6, -7, 30, 3000, 4), .7), (noise(FIRE, 2.0, 2.0, 0, 200, 9000, 2, .1), .35, .1), *[(foot("Gravel_Walk", 1 + i, -2), .18, .5 + .16 * i) for i in range(6)])
    return np.tanh(even(x) * 3.2)
save("explode", lambda: [boom(6, 4, 1), boom(4, 1, 4), boom(1, 5, 6)], -12.5)
save("slam", lambda: [np.tanh(2.2 * even(mix((truck("Trunk_Closing_Stereo", a, -9), 1), (foot("Rock_Jump_Land", b, -9), .9), (foot("Gravel_Walk", c, -3), .3, .2)))) for a, b, c in ((6, 2, 1), (3, 5, 4))], -15)
save("parry", lambda: [mix((foot("MetalV1_Jump_Land", i, s, 300), 1), (bell(1870, .5, 9, 1.6), .25)) for i, s in ((2, 9), (4, 7))], -15)
save("whip", lambda: [mix((x, .7), (short(foot("Rock_Jump_Land", i, 12, 800), .12), 1, .16)) for i, x in zip((1, 4), events(COAT, 2, .3, 9))], -17)
save("spin", lambda: [mix(*[(x, .5 + .1 * i, .2 * i) for i, x in enumerate(events(COAT, 6, .32, 2))])], -20)
def dive():
    x = clip("Vehicle_Truck_Drive_Exterior_Loop_Stereo_01", 0, 0, 7); u = t(4.0) / 4.0
    at = np.cumsum(1.75 - .9 * u); prop = np.interp(at, np.arange(len(x)), x)
    return (even(prop) + np.sin(2 * np.pi * np.cumsum(1300 - 850 * u) / R + 1.5 * np.sin(2 * np.pi * 6 * t(4.0))) * .12) * u ** 1.2
save("plane", lambda: [dive()], -15)

# --- The street ------------------------------------------------------------
save("horn", lambda: [mix((car("Horn_Exterior_Mono", s), 1)) for s in (0, -3, 2)] + [mix((car("Horn_Exterior_Mono", s), 1), (car("Horn_Exterior_Mono", s), 1, .4)) for s in (-1, -5)], -12)
save("engine_loop", lambda: [around(clip("Vehicle_Truck_Idle_Exterior_Front_Loop_Stereo_02", 0, 2, 9), 6)], -25)
save("car_loop", lambda: [around(clip("Vehicle_Car_Drive_Exterior_Loop_Mono", 0, 0, 13), 10)], -25)
save("wind_loop", lambda: [around(even(clip("Ambiance_Wind_Calm_Loop_Stereo", 5, 0, 20)), 9)], -22.5)
voices("chat", -23, {"m1": "Reflexion_Mouth_Close:1,2,3,6 Nod:2,4", "m2": "Reflexion_Mouth_Close:1,3 Nod:1,4", "f1": "Reflexion_Mouth_Close:1,2,5,7,9 Nod:1,2", "f2": "Reflexion_Mouth_Close:1,3,5,7 Reflexion_Mouth_Open:1,2"})
voices("laugh", -20, {"m1": "Laugh_Short:1,2,3,4", "m2": "Laugh_Short:1,2,3,4,6", "f1": "Laugh_Short:1,3,5,9,12", "f2": "Laugh_Short:1,2,3,4,5"})
def babble(sec):
    """People talking, none of whom says anything, over traffic some streets away."""
    x = np.zeros(int(sec * R)); talk = [n for n in FILES if n.startswith("Voice_") and ("Reflexion" in n or "Nod" in n)]; laugh = [n for n in FILES if "Laugh_Short" in n]
    talk.sort(); laugh.sort()
    for i in range(int(sec * 14)):
        name = laugh[rnd.integers(len(laugh))] if i % 23 == 0 else talk[rnd.integers(len(talk))]
        y = band(hit(name, int(rnd.integers(-3, 4))), 150, rnd.uniform(1200, 3200)) * rnd.uniform(.2, .6) ** 1.5; j = rnd.integers(len(x)); k = (j + np.arange(len(y))) % len(x); x[k] += y
    for d, g in ((.037, .35), (.071, .28), (.113, .2), (.19, .12)):  # house fronts on both sides
        x += np.roll(x, int(d * R)) * g
    road = around(clip("Vehicle_Truck_Drive_Exterior_Loop_Stereo_01", -4), 6); road = np.tile(road, int(np.ceil(sec / 6)))[:len(x)]
    air = around(clip(FALLS_BIG, -7, 0, 20), sec, 2.0)[:len(x)]
    return even(x) + .16 * even(band(road, 40, 500)) + .1 * even(band(air, 60, 700))
save("crowd_loop", lambda: [babble(24.0)], -27.5)
save("night_loop", lambda: [around(lay((band(clip("Ambiance_Night_Loop_Stereo", 0, 0, 22), 60, 7000), 1), (band(clip("Ambiance_Cicadas_Loop_Stereo", -7, 0, 15), 1500, 5000), .05), (band(clip(FALLS_BIG, -7, 0, 15), 50, 400), .25)), 20)], -23.5)

# --- Music: a silly minor-key market groove for plucked strings and whatever was lying around, 16 bars ---------
beat = 60 / 112; bars = 16; length = bars * 4 * beat
def string(n, sec, bright, d):
    """A plucked string: a burst of noise going round and round in a loop that dulls it."""
    f = 440 * 2 ** ((n - 69) / 12); p = R / f; k = int(p); frac = p - k; g = np.random.default_rng(n); line = band(g.uniform(-1, 1, k + 1), 0, bright); out = np.zeros(int(sec * R)); prev = 0.0
    for i in range(len(out)):
        j = i % (k + 1); a = line[j]; b = line[(j + 1) % (k + 1)]; y = a * (1 - frac) + b * frac; out[i] = a; line[j] = (.5 * y + .5 * prev) * d; prev = y
    return even(out) * np.clip((sec - t(sec)[:len(out)]) * 12, 0, 1)
def groove():
    song = np.zeros(int(length * R) + 2 * R); had = {}
    def put(x, at, g): i = int(at * R); song[i:i + len(x)] += x * g
    def play(n, sec, bright, d):
        if (n, bright) not in had: had[n, bright] = string(n, sec, bright, d)
        return had[n, bright]
    kick = short(foot("Wood_Jump_Land", 1, -9, 0, 900), .3, .15); snare = mix((short(foot("Tile_Run", 1, 2), .2), 1), (car("Button_Mono_02", 0), .3)); shaker = short(car("Keys_Mono_03", 5, 3000), .09); pan = short(foot("MetalV2_Run", 5, 8, 400), .3, .2)
    roots = [45, 45, 46, 45, 50, 50, 52, 45] * 2
    A = [69, None, 70, 73, 74, None, 73, 70, 69, None, 67, 69, 70, 69, None, None]
    B = [76, None, 74, 73, 74, 73, 70, None, 69, 70, 73, 70, 69, None, 64, None]
    for b in range(bars):
        base = b * 4 * beat
        for i, off in enumerate((0, .75, 1.5, 2, 3, 3.5)): put(play(roots[b] + (12 if i in (2, 5) else 0), .5, 1200, .994), base + off * beat, .55)
        for off in (0, 1.5, 2.5): put(kick, base + off * beat, .8)
        for off in (1, 3): put(snare, base + off * beat, .32)
        for off in np.arange(.5, 4, 1): put(shaker, base + off * beat, .16)
        if b % 4 == 3: put(pan, base + 3.5 * beat, .3)
        mel = (A if b % 4 < 2 else B) if b >= 4 else (A if b >= 2 else [])
        for i, n in enumerate(mel[:8] if b % 2 == 0 else mel[8:]):
            if n:
                put(play(n, .8, 5000, .996), base + i * .5 * beat, .4)
                if b >= 12: put(play(n + 12, .6, 6000, .995), base + i * .5 * beat + .012, .18)
    n = int(length * R); song[:len(song) - n] += song[n:]
    return song[:n]
save("music_loop", lambda: [groove()], -28)
save("win", lambda: [mix((tune((72, 72, 72, 76, 79, 76, 79, 84), .14, 1.1, 4), 1), (foot("MetalV2_Jump_Land", 1, 7), .25, .98), (hit("Voice_Male_V2_Laugh_Long_Mono_05"), .35, 1.0), (hit("Voice_Female_V1_Laugh_Long_Mono_06"), .3, 1.1))], -14)

with multiprocessing.get_context("fork").Pool(min(4, os.cpu_count())) as pool:
    for made in pool.imap(write, range(len(jobs)), chunksize=1):
        for m in made: print("%-16s %6.2f s  %6.1f dB  peak %.2f" % m)
print(len(os.listdir(OUT)), "files")
