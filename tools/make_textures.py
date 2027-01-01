"""Paints every texture in assets/textures. Needs numpy and pillow.

Run: python tools/make_textures.py
The look is a mid-2000s shooter: photo-like surfaces with the light, dirt and wear painted in.
Drawn shapes use small coordinates (a 128-unit tile) and are painted U times larger.
In window textures, alpha 0.5 marks the glass that lights up at night.
"""
import re, os
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)
U = 4
S = 128 * U


def rng(seed):
    return np.random.default_rng(seed)


def noise(seed, scale=8, octaves=4, w=S, h=S):
    """Tileable value noise in 0..1. Two octaves more than asked for, to fill the larger pictures."""
    r = rng(seed)
    out, amp, total = np.zeros((h, w)), 1.0, 0.0
    for o in range(octaves + 2):
        n = min(scale * 2 ** o, w, h)
        g = r.random((n, n))
        ys, xs = np.arange(h) * n / h, np.arange(w) * n / w
        y0, x0 = ys.astype(int), xs.astype(int)
        fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        y1, x1 = (y0 + 1) % n, (x0 + 1) % n
        out += amp * ((g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx) * (1 - fy)
                      + (g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx) * fy)
        total += amp
        amp *= 0.55
    return out / total


def solid(color, w=S, h=S):
    return np.ones((h, w, 3)) * np.array(color, float)


def shade(img, amount):
    return img * amount[..., None]


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    """Gaussian blur that wraps round the edges."""
    h, w = a.shape
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2)), (h, w))


def relief(height, k, d=2):
    """Light from the top left across a height map, plus darker hollows."""
    slope = height - np.roll(height, (d, d), (0, 1))
    return np.clip(1 + slope * k, 0.45, 1.6) * np.clip(1 + (height - blur(height, 10)) * k * 0.3, 0.6, 1.3)


def grit(img, seed, amount=0.12, scale=8):
    h, w = img.shape[:2]
    n = noise(seed, scale, 4, w, h)
    fine = blur(rng(seed + 1).standard_normal((h, w)), 0.6)
    return shade(img, (1 + (n - 0.5) * 2.2 * amount) * (1 + fine * amount * 0.22))


def save(name, img, alpha=None):
    im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"), "RGB")
    if alpha is not None:
        im.putalpha(Image.fromarray(np.clip(alpha * 255, 0, 255).astype("uint8"), "L"))
    im.save(os.path.join(OUT, name + ".webp"), quality=90, method=5, exact=True)


class Brush:
    """ImageDraw in small coordinates."""
    def __init__(self, im, k=U):
        self.d, self.k = ImageDraw.Draw(im), k

    def flat(self, p):
        return [v for q in p for v in (q if isinstance(q, (tuple, list)) else (q,))]

    def box(self, p):
        a, b, c, d = self.flat(p)
        return (a * self.k, b * self.k, max((c + 1) * self.k - 1, a * self.k), max((d + 1) * self.k - 1, b * self.k))

    def wide(self, kw):
        kw["width"] = int(kw.get("width", 1) * self.k)
        return kw

    def rectangle(self, p, **kw): self.d.rectangle(self.box(p), **self.wide(kw))
    def ellipse(self, p, **kw): self.d.ellipse(self.box(p), **self.wide(kw))
    def arc(self, p, a, b, **kw): self.d.arc(self.box(p), a, b, **self.wide(kw))
    def chord(self, p, a, b, **kw): self.d.chord(self.box(p), a, b, **self.wide(kw))
    def pieslice(self, p, a, b, **kw): self.d.pieslice(self.box(p), a, b, **self.wide(kw))
    def polygon(self, p, **kw): self.d.polygon([v * self.k for v in self.flat(p)], **self.wide(kw))
    def line(self, p, **kw): self.d.line([(v + 0.5) * self.k for v in self.flat(p)], joint="curve", **self.wide(kw))
    def point(self, p, **kw): self.ellipse((p[0], p[1], p[0], p[1]), **kw)
    def text(self, p, t, **kw): self.d.text((p[0] * self.k, p[1] * self.k), t, **kw)
    def textlength(self, t, **kw): return self.d.textlength(t, **kw) / self.k


def blocks(bw, bh, gap, seed, w=S, h=S, wobble=3.0):
    """Courses of bricks or slabs: height map, one random number per block, and distance to the edge."""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x = x + (noise(seed + 50, 16, 2, w, h) - 0.5) * wobble
    y = y + (noise(seed + 51, 16, 2, w, h) - 0.5) * wobble
    row = np.floor(y / bh).astype(int)
    sx = (x + (row % 2) * bw / 2) % w
    col = np.floor(sx / bw).astype(int)
    tone = rng(seed).random((h // bh, w // bw))[row % (h // bh), col % (w // bw)]
    ex, ey = sx % bw, y % bh
    edge = np.minimum(np.minimum(ex, bw - ex), np.minimum(ey, bh - ey))
    chip = noise(seed + 52, 24, 3, w, h) * gap * 1.6
    return step(gap * 0.5, gap * 1.5, edge - chip + gap * 0.8), tone, edge


def cracks(seed, scale, width):
    n = np.abs(noise(seed, scale, 4) - 0.5)
    return (1 - step(0, width, n)) * step(0.42, 0.6, noise(seed + 1, 4, 2))


def stains(seed, scale=4, sharp=5.0, at=0.58):
    return np.clip((noise(seed, scale, 4) - at) * sharp, 0, 1)


# --- World surfaces ------------------------------------------------------

def world():
    y, x = np.mgrid[0:S, 0:S].astype(float)
    down = y / S

    face, tone, _ = blocks(128, 64, 7, 1)
    rough = noise(2, 32, 3)
    clay = shade(mix(solid((148, 82, 62)), solid((176, 112, 82)), tone * 1.1), 0.78 + 0.3 * tone + (rough - 0.5) * 0.5)
    clay = mix(clay, solid((74, 52, 46)), (tone > 0.86) * 0.6)
    brick = mix(shade(solid((158, 148, 132)), 0.75 + rough * 0.4), clay, face)
    brick = shade(brick, relief(face * 0.6 + rough * 0.25, 1.1))
    brick = grit(mix(brick, solid((70, 58, 48)), stains(3) * 0.4), 4, 0.1)
    save("brick", brick)

    face, tone, _ = blocks(256, 128, 6, 5, wobble=5)
    rough = noise(6, 24, 4)
    stone = shade(mix(solid((178, 158, 126)), solid((158, 142, 118)), tone), 0.8 + 0.12 * tone + (rough - 0.5) * 0.5)
    stone = mix(shade(solid((112, 98, 78)), 0.7 + rough * 0.5), stone, face)
    stone = shade(stone, relief(face * 0.6 + rough * 0.45, 1.0))
    save("stone", grit(mix(stone, solid((92, 80, 62)), stains(7) * 0.4), 8, 0.08))

    # Cobbles: tileable Voronoi cells with rounded tops.
    r = rng(5)
    cells = 9
    pts = [((i + 0.5 + r.uniform(-.3, .3)) * S / cells, (j + 0.5 + r.uniform(-.3, .3)) * S / cells) for i in range(cells) for j in range(cells)]
    wx, wy = x + (noise(9, 16, 2) - 0.5) * 14, y + (noise(10, 16, 2) - 0.5) * 14
    near, second, which = np.full((S, S), 1e9), np.full((S, S), 1e9), np.zeros((S, S), int)
    for i, (px, py) in enumerate(pts):
        dx, dy = np.abs(wx - px), np.abs(wy - py)
        d = np.hypot(np.minimum(dx, S - dx), np.minimum(dy, S - dy))
        closer = d < near
        second = np.where(closer, near, np.minimum(second, d))
        near, which = np.where(closer, d, near), np.where(closer, i, which)
    dome = step(3, 26, second - near)
    tone = r.random(len(pts))[which]
    rough = noise(11, 32, 3)
    cob = mix(solid((138, 126, 108)), solid((112, 105, 98)), tone * 1.2)
    cob = shade(cob, (0.8 + 0.28 * tone) * (0.85 + rough * 0.35))
    cob = mix(shade(solid((84, 72, 56)), 0.6 + rough * 0.7), cob, step(0.05, 0.4, dome))
    save("cobble", grit(shade(cob, relief(dome + rough * 0.25, 0.9, 3)), 12, 0.08))

    rough = noise(13, 12, 5)
    peb = noise(14, 64, 2)
    dirt = mix(solid((168, 138, 98)), solid((128, 102, 70)), step(0.35, 0.65, noise(15, 4, 4)))
    dirt = mix(dirt, solid((186, 172, 148)), (peb > 0.72) * 0.7)
    save("dirt", grit(shade(dirt, relief(rough * 0.9 + (peb > 0.72) * 0.15, 1.6)), 16, 0.12))

    def slab(name, bw, bh, base, seed):
        face, tone, edge = blocks(bw, bh, 4, seed, wobble=1.5)
        rough = noise(seed + 2, 40, 3)
        img = shade(solid(base), 0.9 + 0.1 * tone + (rough - 0.5) * 0.3)
        img = mix(img, solid(np.array(base) * 0.62), stains(seed + 3, 5, 4.0) * 0.55)
        gum = noise(seed + 4, 28, 1) > 0.86
        img = mix(img, solid((74, 70, 66)), gum * 0.5)
        img = mix(shade(solid((92, 82, 66)), 0.6 + rough * 0.6), img, face)
        crack = cracks(seed + 5, 5, 0.012)
        img = shade(img, (1 - crack * 0.5) * relief(face * 0.5 + rough * 0.2 - crack * 0.3, 0.9) * (0.9 + 0.1 * step(0, 30, edge)))
        save(name, grit(img, seed + 6, 0.08))
    slab("paving", 128, 128, (154, 141, 120), 20)
    slab("sidewalk", 256, 128, (150, 145, 134), 30)

    stonesy = noise(90, 128, 1)
    road = shade(solid((104, 101, 98)), 0.72 + stonesy * 0.42 + (noise(91, 6, 4) - 0.5) * 0.45)
    road = mix(road, solid((62, 59, 58)), stains(92, 3, 7.0, 0.6) * 0.65)
    road = mix(road, solid((128, 122, 112)), stains(93, 4, 5.0, 0.62) * 0.5)
    tar = cracks(94, 4, 0.02)
    road = mix(road, solid((38, 36, 36)), tar * 0.85)
    save("asphalt", grit(shade(road, relief(stonesy * 0.5, 0.9, 1)), 95, 0.07))

    # Grass: thousands of blades over dry soil.
    lawn = mix(solid((92, 104, 48)), solid((140, 126, 74)), (noise(96, 5, 4) - 0.42) * 4)
    im = Image.fromarray(np.clip(shade(lawn, 0.55 + 0.3 * noise(97, 32, 3)), 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    r = rng(98)
    for _ in range(15000):
        px, py, ln, lean = r.integers(0, S), r.integers(0, S), r.integers(6, 17), r.integers(-5, 6)
        c = tuple(int(v) for v in lawn[py, px] * r.uniform(0.7, 1.4))
        for ox in (0, -S if px > S - 8 else S if px < 8 else 0):
            for oy in (0, S if py < 18 else 0):
                d.line((px + ox, py + oy, px + ox + lean, py + oy - ln), fill=c)
    save("grass", grit(np.array(im, float), 99, 0.1))

    # Plaster is near white so buildings can tint it; one version has fallen off the brick.
    trowel = noise(40, 10, 5)
    plaster = shade(solid((228, 221, 208)), 0.94 + (noise(41, 3, 4) - 0.5) * 0.3)
    plaster = shade(plaster, relief(trowel * 0.6 + noise(42, 90, 1) * 0.2, 0.9))
    runs = noise(43, 40, 2)[0][None, :] * (0.35 + 0.65 * noise(44, 6, 3))
    plaster = mix(plaster, solid((142, 122, 96)), np.clip(runs - 0.4, 0, 1) * 1.5)
    crack = cracks(45, 4, 0.007)
    plaster = shade(plaster, 1 - crack * 0.4)
    save("plaster", grit(plaster, 46, 0.05))
    hole = noise(47, 3, 4)
    cover = 1 - step(0.585, 0.6, hole)
    peeled = mix(brick * 1.05, plaster, cover)
    save("plaster_peeled", grit(shade(peeled, relief(cover, 0.7, 4)), 48, 0.05))

    def planks(count, seed, base=(168, 122, 78)):
        pw = S // count
        idx = (x // pw).astype(int)
        r = rng(seed)
        shift = r.random(count)[idx]
        warp = noise(seed + 1, 4, 3)
        # Growth rings: long stripes that bend around knots.
        ring = np.sin((x % pw) * 0.16 + warp * 34 + shift * 50 + np.sin(y * 2 * np.pi / S + shift * 9) * 3)
        fibre = blur(rng(seed + 2).standard_normal((S, S)), 0.7)
        fibre = np.mean([np.roll(fibre, k * 3, 0) for k in range(-7, 8)], axis=0)
        img = mix(solid(base), solid(np.array(base) * 0.66), step(-0.2, 1.0, ring) * 0.55)
        img = shade(img, (0.8 + 0.34 * shift) * (1 + fibre * 0.32))
        edge = np.minimum(x % pw, pw - x % pw)
        img = shade(img, 0.3 + 0.7 * step(0, 5, edge))
        img = shade(img, 1 + 0.14 * ((x % pw > 5) & (x % pw < 9)))
        img = mix(img, solid((92, 84, 74)), stains(seed + 3, 5, 4.0) * 0.45)
        for i in range(count):
            for ny in (26, S - 30):
                q = np.hypot(x - (i + 0.5) * pw, y - ny)
                img = mix(img, solid((58, 50, 44)), 1 - step(4, 6.5, q))
                img = shade(img, 1 - 0.3 * np.exp(-((x - (i + 0.5) * pw) / 5) ** 2) * (y > ny) * np.exp(-(y - ny) / 40))
        return img
    wood = planks(8, 60)
    save("wood", grit(wood, 64, 0.08))

    fine = planks(4, 66, (184, 142, 94))
    crate = np.rot90(fine).copy() * 0.86
    frame, bar = np.zeros((S, S)), np.abs(x - y) < 38
    inner = (x > 56) & (x < S - 56) & (y > 56) & (y < S - 56)
    crate[bar] = np.roll(fine, 70, 1)[bar] * 1.04
    lift = np.where(inner, bar * 0.6, 1.0)
    side = (np.minimum(y, S - y) < 56)
    crate[~inner] = np.where(side[..., None], np.rot90(fine, 1), fine)[~inner]
    ao = blur(lift, 9)
    crate = shade(crate, np.clip(1 - (ao - lift) * 0.9, 0.35, 1.0) * relief(blur(lift, 1.2), 0.45, 3))
    for cx in (28, S - 28):
        for cy in (28, S - 28):
            for o in (-11, 11):
                crate = mix(crate, solid((70, 62, 56)), 1 - step(4, 6, np.hypot(x - cx - o, y - cy)))
    save("crate", grit(crate, 68, 0.08))

    wave = np.sin(x * 2 * np.pi / 64)
    metal = shade(solid((172, 176, 180)), 0.82 + 0.2 * wave + 0.1 * np.maximum(wave, 0) ** 6)
    rust = noise(70, 4, 5) + np.linspace(-0.1, 0.12, S)[:, None]
    rusty = shade(mix(solid((122, 68, 38)), solid((158, 98, 58)), noise(71, 24, 4)), 0.84 + 0.2 * wave)
    metal = mix(metal, rusty, (rust - 0.56) * 9)
    drip = np.clip(noise(72, 48, 2)[0][None, :] - 0.55, 0, 1) * down
    save("corrugated", grit(mix(metal, solid((104, 62, 40)), drip * 2.2), 73, 0.07))

    brushed = blur(rng(74).standard_normal((S, S)), 0.6)
    brushed = np.mean([np.roll(brushed, k * 3, 1) for k in range(-12, 13)], axis=0)
    plate = shade(solid((192, 194, 197)), 0.95 + brushed * 0.28 + (noise(75, 4, 4) - 0.5) * 0.2)
    scratch = Image.new("L", (S, S), 0); d = ImageDraw.Draw(scratch); r = rng(76)
    for _ in range(70):
        px, py, a, ln = r.integers(0, S), r.integers(0, S), r.uniform(-.5, .5), r.integers(15, 120)
        d.line((px, py, px + np.cos(a) * ln, py + np.sin(a) * ln), fill=int(r.integers(60, 200)))
    plate = shade(plate, 1 + np.array(scratch, float) / 255 * 0.22)
    chips = (noise(77, 6, 5) - 0.655) * 16
    plate = mix(plate, solid((118, 74, 48)), chips)
    save("metal", grit(plate, 78, 0.05))

    tw, th = 64, 64
    row = np.floor(y / th); tx, ty = (x + (row % 2) * tw / 2) % tw, y % th
    tone = rng(79).random((S // th, S // tw + 1))[row.astype(int), ((x + (row % 2) * tw / 2) // tw).astype(int) % (S // tw)]
    hump = np.sin((tx + 0.5) / tw * np.pi)
    roof = mix(solid((184, 98, 66)), solid((146, 78, 56)), tone * 1.2)
    roof = shade(roof, (0.5 + 0.55 * hump) * (0.82 + 0.25 * tone) * (0.55 + 0.45 * step(0, 14, ty)) * (1 + 0.15 * step(50, 60, ty)))
    roof = mix(roof, solid((96, 98, 72)), stains(80, 8, 5.0, 0.6) * 0.45)
    save("roof", grit(roof, 81, 0.12))

    def fabric(base, seed, fold=0.07):
        thread = 0.95 + 0.05 * np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2)
        crease = noise(seed, 5, 3)
        return shade(base, thread * relief(crease, 1.5, 5) * (1 - fold + fold * np.sin(x * 2 * np.pi / 64 + crease * 4)))
    band = step(-0.06, 0.06, np.sin(x * 2 * np.pi / 128))
    stripes = mix(solid((152, 152, 150)), solid((238, 231, 214)), band)
    stripes = mix(stripes, solid((120, 104, 84)), stains(82, 4, 4.0) * 0.35)
    save("stripes", grit(fabric(stripes, 83), 84, 0.05))
    save("cloth", grit(fabric(solid((218, 213, 204)), 85, 0.03), 86, 0.06))
    save("detail", shade(solid((128, 128, 128)), 1 + (noise(103, 24, 4) - 0.5) * 0.7 + blur(rng(104).standard_normal((S, S)), 0.8) * 0.3))
    save("grain", grit(solid((228, 228, 227)), 87, 0.06))
    save("rubber", grit(shade(solid((48, 46, 46)), relief(noise(88, 10, 4), 1.4)), 89, 0.14))

    rug = Image.new("RGB", (S, S), (142, 36, 36)); d = Brush(rug)
    for inset, color in ((6, (212, 172, 92)), (11, (36, 52, 88)), (22, (212, 172, 92)), (25, (142, 36, 36))):
        d.rectangle((inset, inset, 127 - inset, 127 - inset), fill=color)
    for a in range(39, 100, 25):
        for b in range(39, 100, 25):
            for q, color in ((10, (212, 172, 92)), (6, (36, 52, 88))):
                d.polygon([(a - q, b), (a, b - q), (a + q, b), (a, b + q)], fill=color)
    save("rug", grit(fabric(np.array(rug, float), 100, 0.02), 101, 0.12))

    ripple = noise(102, 6, 3)
    web = 1 - step(0, 0.05, np.abs(ripple - 0.5))
    save("water", mix(mix(solid((44, 92, 104)), solid((84, 140, 142)), ripple), solid((186, 218, 214)), web * 0.55))

    # Rotten mush: peelings, stalks, bones and slime trodden into wet earth.
    rot = noise(110, 7, 4)
    trash = mix(solid((74, 58, 36)), solid((104, 98, 44)), step(0.45, 0.7, rot))
    trash = mix(trash, solid((128, 62, 38)), step(0.6, 0.72, noise(109, 9, 3)) * 0.8)
    im = Image.fromarray(np.clip(shade(trash, relief(noise(113, 14, 4), 2.4, 4)), 0, 255).astype("uint8"))
    r = rng(112)
    for k in range(260):
        px, py, turn, long = r.integers(0, S), r.integers(0, S), r.uniform(0, 6.28), r.integers(14, 52)
        kind = k % 5
        c = np.array([(150, 156, 62), (176, 88, 40), (196, 168, 86), (206, 196, 164), (92, 108, 46)][kind]) * r.uniform(.6, 1)
        bend, wide = r.uniform(-1.2, 1.2), [11, 13, 8, 6, 16][kind]
        line = [(px + np.cos(turn + bend * t) * long * t, py + np.sin(turn + bend * t) * long * t) for t in np.linspace(0, 1, 8)]
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if not (-80 < px + ox < S + 80 and -80 < py + oy < S + 80):
                    continue
                d = ImageDraw.Draw(im)
                for lift, tone, size in ((3, .28, wide + 3), (0, .8, wide), (-2, 1.2, wide * .45)):
                    for n, (u, v) in enumerate(line):
                        h = size / 2 * (1 - .6 * abs(n / 3.5 - 1))
                        d.ellipse((u + ox - h, v + oy + lift - h, u + ox + h, v + oy + lift + h), fill=tuple(int(min(255, q * tone)) for q in c))
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    save("trash", grit(shade(np.array(im, float), relief(noise(113, 12, 4), 1.4)), 114, 0.12))

    # Palm frond: leaflets along a rib.
    a = Image.new("L", (S, S), 0); d = Brush(a)
    for i in range(34):
        fy = 4 + i * 3.6
        reach = 60 * np.sin(np.clip((fy + 8) / 140, 0, 1) * np.pi) ** 0.6
        for side in (-1, 1):
            d.polygon([(64, fy - 1), (64 + side * reach, fy + 9), (64, fy + 4.2)], fill=255)
    d.rectangle((62.5, 0, 64.5, 127), fill=255)
    leaf = mix(solid((78, 104, 44)), solid((132, 134, 70)), noise(115, 6, 4) * 1.1 - 0.1)
    leaf = shade(leaf, 0.8 + 0.3 * np.abs(np.sin((y - np.abs(x - 256) * 0.16) * 2 * np.pi / 14.4)))
    leaf = mix(leaf, solid((158, 150, 92)), 1 - step(3, 8, np.abs(x - 256)))
    save("leaf", grit(leaf, 116, 0.12), np.array(a, float) / 255)

    ember = noise(117, 12, 4)
    lump = noise(118, 14, 3)
    coal = shade(solid((52, 44, 42)), relief(lump, 2.6, 4))
    coal = mix(coal, solid((150, 142, 136)), stains(119, 14, 5.0, 0.6) * 0.5)
    save("coals", mix(coal, mix(solid((214, 52, 12)), solid((255, 178, 70)), (ember - 0.6) * 5), (ember - 0.5) * 7))
    save("food", grit(shade(solid((234, 229, 219)), relief(noise(120, 14, 4), 1.1, 3)), 121, 0.13, 12))
    oil = noise(122, 10, 2)
    broth = shade(solid((222, 220, 216)), 0.9 + (noise(123, 5, 3) - 0.5) * 0.3)
    save("broth", mix(broth, solid((255, 255, 250)), step(0.62, 0.66, oil) * (1 - step(0.68, 0.74, oil)) * 0.8 + step(0.62, 0.7, oil) * 0.25))

    yy, xx = np.mgrid[0:128, 0:128]
    rad = np.hypot(xx - 63.5, yy - 63.5) / 64
    puff = np.clip((1 - rad) * 1.5 + (noise(124, 5, 3, 128, 128) - 0.5) * 0.9, 0, 1) * step(1.0, 0.7, rad)
    save("puff", shade(solid((255, 255, 255), 128, 128), 0.85 + 0.3 * noise(125, 5, 3, 128, 128)), puff * 0.85)
    save("blob", solid((0, 0, 0), 128, 128), np.clip(1 - rad, 0, 1) ** 1.2 * 0.8)
    # Splats: a ragged pool with flung droplets, and one that has run down a wall.
    for i in range(4):
        r = rng(200 + i)
        im = Image.new("L", (256, 256), 0); d = Brush(im, 4)
        cy, core = (32, 10) if i < 3 else (20, 8)
        for _ in range(9):
            a, q, s = r.uniform(0, 6.28), r.uniform(0, core), r.uniform(5, 10)
            px, py = 32 + np.cos(a) * q, cy + np.sin(a) * q; d.ellipse((px - s, py - s, px + s, py + s), fill=255)
        for _ in range(26 if i < 3 else 9):
            a, q, s = r.uniform(0, 6.28), r.uniform(14, 28), r.uniform(.2, 2.2)
            px, py = 32 + np.cos(a) * q, cy + 2 * (i == 3) + np.sin(a) * q * (1 if i < 3 else .6); d.ellipse((px - s, py - s, px + s, py + s), fill=255)
            if r.random() < .5:
                n = np.array((-np.sin(a), np.cos(a))); m = np.array((32, cy)) + np.array((np.cos(a), np.sin(a))) * 9
                d.polygon([tuple(m + n * 2.6), (px, py), tuple(m - n * 2.6)], fill=255)
        if i == 3:
            for _ in range(8):
                px, ln, w = r.integers(18, 46), r.integers(12, 38), r.uniform(.4, 1.6)
                d.rectangle((px - w, 20, px + w, 20 + ln), fill=255); d.ellipse((px - w - .6, 18 + ln, px + w + .6, 22 + ln), fill=255)
        m = np.array(im.filter(ImageFilter.GaussianBlur(3)), float) / 255
        m = step(0.38, 0.56, m + (noise(210 + i, 16, 3, 256, 256) - 0.5) * 0.3)
        thick = np.array(Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(9)), float) / 255
        wet = relief(thick * 0.8 + noise(220 + i, 8, 3, 256, 256) * 0.35, 3.2, 3)
        shine = np.clip(wet - 1.14, 0, 1) * 500
        save("splat%d" % i, shade(solid((235, 235, 235), 256, 256), (1.12 - thick * 0.42) * wet) + shine[..., None], m)


# --- Openings and signs --------------------------------------------------

def font(size, name="Impact"):
    for path in ("/System/Library/Fonts/Supplemental/%s.ttf" % name, "C:/Windows/Fonts/%s.ttf" % name.lower(), "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(path, int(size * U))
        except OSError:
            pass
    return ImageFont.load_default()


def canvas(w, h, color):
    im = Image.new("RGB", (w * U, h * U), color)
    return im, Brush(im)


def weather(im, seed, amount=0.1, dirt=0.35):
    """Softens a drawing and lets sun, rain and dust at it."""
    img = np.array(im.filter(ImageFilter.GaussianBlur(0.8)), float)
    h, w = img.shape[:2]
    img = shade(img, 1 + (noise(seed + 300, 6, 4, w, h) - 0.5) * 0.28)
    runs = noise(seed + 301, 32, 3, w, h)[0][None, :] * np.linspace(0.3, 1, h)[:, None]
    img = mix(img, solid((96, 80, 60), w, h), np.clip(runs - 0.4, 0, 1) * dirt * 2.5)
    worn = (noise(seed + 302, 10, 5, w, h) - 0.69) * 14
    return grit(mix(img, solid((176, 164, 146), w, h), worn * 0.6), seed + 303, amount * 0.6)


def openings():
    for name, shutter in (("window_green", (62, 104, 88)), ("window_blue", (70, 96, 132)), ("window_red", (140, 66, 50))):
        im, d = canvas(128, 128, (186, 170, 142))
        d.rectangle((0, 116, 127, 127), fill=(206, 192, 166)); d.line((0, 127, 127, 127), fill=(94, 82, 66))
        for x0 in (2, 96):
            d.rectangle((x0, 6, x0 + 29, 115), fill=tuple(int(c * .55) for c in shutter))
            for y0 in range(10, 112, 6):
                d.rectangle((x0 + 3, y0, x0 + 26, y0 + 3), fill=shutter)
                d.line((x0 + 3, y0, x0 + 26, y0), fill=tuple(min(255, int(c * 1.35)) for c in shutter))
        d.rectangle((33, 4, 94, 115), fill=(92, 70, 48))
        a = Image.new("L", (S, S), 255); da = Brush(a)
        for x0 in (37, 66):
            for y0 in (9, 45, 81):
                d.rectangle((x0, y0, x0 + 24, y0 + 30), fill=(40, 48, 56))
                d.polygon([(x0, y0 + 30), (x0, y0 + 14), (x0 + 14, y0), (x0 + 22, y0)], fill=(66, 80, 90))
                da.rectangle((x0, y0, x0 + 24, y0 + 30), fill=128)
        save(name, weather(im, 40, 0.1), np.array(a) / 255.0)

    # A New York sash window: two panes that slide, stone above and below.
    im, d = canvas(128, 128, (62, 52, 44))
    a = Image.new("L", (S, S), 255); da = Brush(a)
    d.rectangle((8, 6, 119, 121), fill=(206, 198, 180)); d.rectangle((14, 12, 113, 118), fill=(120, 112, 98))
    for y0, y1 in ((16, 63), (70, 114)):
        d.rectangle((20, y0, 107, y1), fill=(40, 50, 58)); da.rectangle((20, y0, 107, y1), fill=128)
        d.polygon([(20, y1), (20, y1 - 18), (62, y0), (90, y0)], fill=(68, 84, 94))
        d.rectangle((62, y0, 65, y1), fill=(196, 188, 170)); da.rectangle((62, y0, 65, y1), fill=255)
    d.rectangle((20, 16, 107, 30), fill=(196, 180, 140)); da.rectangle((20, 16, 107, 30), fill=170)  # a blind
    d.rectangle((14, 63, 113, 70), fill=(214, 206, 188))
    save("window_sash", weather(im, 46, 0.1), np.array(a) / 255.0)

    # A whole wall of offices, for the towers behind. Somebody always works late, but not everybody.
    im, d = canvas(128, 128, (128, 120, 110))
    a = Image.new("L", (S, S), 255); da = Brush(a); r = rng(47)
    for x0 in range(4, 128, 16):
        d.rectangle((x0 - 4, 0, x0 - 2, 127), fill=(148, 140, 128))
        for y0 in range(3, 128, 16):
            d.rectangle((x0, y0, x0 + 9, y0 + 10), fill=(52, 62, 72)); d.line((x0, y0, x0 + 9, y0), fill=(80, 74, 68))
            da.rectangle((x0, y0, x0 + 9, y0 + 10), fill=128 if r.random() < 0.45 else 250)
    save("window_tower", weather(im, 47, 0.1), np.array(a) / 255.0)

    for name, base in (("door_wood", (112, 72, 42)), ("door_green", (54, 88, 72))):
        im, d = canvas(64, 128, (150, 134, 108))
        d.rectangle((5, 5, 58, 127), fill=tuple(int(c * .5) for c in base)); d.rectangle((7, 7, 56, 127), fill=base)
        for box in ((12, 14, 29, 56), (34, 14, 51, 56), (12, 66, 29, 118), (34, 66, 51, 118)):
            d.rectangle(box, fill=tuple(int(c * .72) for c in base)); d.line((box[0], box[3], box[2], box[3]), fill=tuple(min(255, int(c * 1.4)) for c in base))
        d.ellipse((48, 60, 53, 65), fill=(206, 172, 82))
        save(name, weather(im, 41, 0.14))

    im, d = canvas(128, 128, (120, 126, 128))
    for y0 in range(0, 128, 8):
        d.rectangle((0, y0, 127, y0 + 1), fill=(70, 74, 76)); d.line((0, y0 + 3, 127, y0 + 3), fill=(160, 166, 168))
    fnt = font(30)
    d.text((16, 40), "WAR", font=fnt, fill=(168, 52, 48)); d.text((58, 66), "n FOOD", font=font(18), fill=(48, 78, 126))
    d.rectangle((54, 116, 74, 121), fill=(40, 40, 42))
    save("shutter", weather(im, 42, 0.14))

    # Shop front: big lit pane over a tiled skirt.
    im, d = canvas(128, 128, (92, 66, 44))
    a = Image.new("L", (S, S), 255); da = Brush(a)
    for x0 in (6, 68):
        d.rectangle((x0, 8, x0 + 54, 84), fill=(52, 62, 66)); da.rectangle((x0, 8, x0 + 54, 84), fill=128)
        d.polygon([(x0, 60), (x0 + 40, 8), (x0 + 52, 8), (x0, 76)], fill=(78, 94, 98))
        for i in range(4):
            c = [(178, 72, 44), (194, 158, 66), (94, 122, 68), (198, 190, 168)][(i + x0) % 4]
            d.rectangle((x0 + 4 + i * 12, 66 - i % 2 * 7, x0 + 12 + i * 12, 84), fill=c); da.rectangle((x0 + 4 + i * 12, 66 - i % 2 * 7, x0 + 12 + i * 12, 84), fill=150)
    for ty in range(92, 128, 12):
        for tx in range(0, 128, 12):
            d.rectangle((tx, ty, tx + 10, ty + 10), fill=(62, 104, 110) if (tx + ty) // 12 % 2 else (188, 180, 158))
    save("shopfront", weather(im, 43, 0.1), np.array(a) / 255.0)


def signs():
    def sign(name, text, bg, fg, edge, w=256, h=64, size=46, sub=None):
        im, d = canvas(w, h, edge)
        d.rectangle((4, 4, w - 5, h - 5), fill=bg)
        f = font(size)
        while d.textlength(text, font=f) > w - 20:
            size -= 1; f = font(size)
        ty = h / 2 - (7 if sub else 0)
        d.text((w / 2 + 2, ty + 2), text, font=f, fill=tuple(int(c * (0.8 if sum(bg) > 450 else 0.35)) for c in bg), anchor="mm")
        d.text((w / 2, ty), text, font=f, fill=fg, anchor="mm")
        if sub:
            d.text((w / 2, h - 12), sub, font=font(12), fill=fg, anchor="mm")
        save(name, weather(im, 44, 0.13))
    sign("sign_hotdog", "FRANK'S HOT DOGS", (178, 34, 28), (250, 214, 92), (240, 226, 196), sub="100% BEEF (PROBABLY)")
    sign("sign_noodle", "SLAPPY NOODLES", (34, 92, 74), (246, 232, 196), (214, 168, 70), sub="FRESH-ISH BROTH DAILY")
    sign("sign_naan", "NAAN STOP CURRY", (214, 124, 28), (74, 28, 22), (90, 34, 26), sub="ONE NAAN, NO QUESTIONS")
    sign("sign_taco", "TITO'S TACOS", (246, 196, 52), (178, 30, 24), (20, 104, 62), sub="MEAT OF THE DAY. DO NOT ASK WHICH DAY")
    sign("sign_closed", "CLOSED BY HEALTH DEPT", (232, 226, 206), (176, 28, 28), (176, 28, 28))
    sign("sign_scraps", "TRASH", (52, 82, 54), (220, 220, 200), (30, 50, 34), 128, 32, 24)
    sign("sign_truck", "PREMIUM FOODS", (236, 232, 220), (28, 92, 54), (28, 92, 54), sub="DO NOT ROB")
    for i, (t, bg, fg) in enumerate((("DELI", (188, 34, 30), (250, 226, 90)), ("$1 PIZZA", (226, 214, 190), (178, 28, 24)), ("LAUNDROMAT", (32, 84, 150), (240, 240, 232)),
                                     ("PAWN SHOP", (232, 186, 44), (30, 26, 24)), ("BODEGA", (40, 104, 62), (246, 236, 196)), ("THEATER", (54, 22, 40), (252, 206, 104)))):
        sign("sign_shop%d" % i, t, bg, fg, fg, 128, 32, 24)
    sign("sign_street", "STOMACH ST", (24, 96, 58), (240, 240, 232), (240, 240, 232), 128, 32, 22)
    im, d = canvas(256, 64, (22, 22, 24))
    d.rectangle((0, 5, 255, 7), fill=(232, 232, 226))
    d.text((78, 37), "SUBWAY", font=font(30, "Arial Bold"), fill=(240, 240, 234), anchor="mm")
    for x0, t, c in ((168, "4", (32, 128, 66)), (200, "8", (30, 82, 160)), (232, "U", (222, 112, 34))):
        d.ellipse((x0 - 13, 24, x0 + 13, 50), fill=c); d.text((x0, 37), t, font=font(19, "Arial Bold"), fill=(250, 250, 244), anchor="mm")
    save("sign_subway", weather(im, 45, 0.1))
    for i, (big, small, bg, fg) in enumerate((("VOTE", "FOR LUNCH", (178, 54, 40), (244, 226, 180)), ("LOST", "MY APPETITE", (226, 214, 182), (44, 40, 40)),
                                             ("EAT", "AT YOUR OWN RISK", (44, 78, 98), (240, 202, 96)), ("WANTED", "FOOD CRITIC", (204, 176, 122), (74, 40, 24)))):
        im, d = canvas(64, 96, bg)
        d.rectangle((3, 3, 60, 92), outline=fg)
        d.text((32, 20), big, font=font(22 if len(big) < 5 else 17), fill=fg, anchor="mm")
        d.ellipse((18, 34, 46, 62), fill=fg); d.ellipse((24, 42, 29, 48), fill=bg); d.ellipse((35, 42, 40, 48), fill=bg); d.arc((24, 48, 40, 60), 200, 340, fill=bg, width=2)
        d.text((32, 78), small, font=font(9), fill=fg, anchor="mm")
        save("poster%d" % i, weather(im, 50 + i, 0.18))


# --- People --------------------------------------------------------------
# Heads and torsos are wrapped around: the front is the middle of the picture.

SKINS = {"pale": (232, 190, 158), "tan": (206, 154, 112), "olive": (186, 140, 98), "brown": (142, 96, 64), "dark": (98, 66, 46), "dead": (134, 158, 112)}


def head(name, skin, hair, style="short", brows=None, stache=False, beard=False, age=False, dead=False):
    """A face painted in soft layers, the way skins were made from photographs."""
    w, h, cx = 128 * U, 96 * U, 64
    seed = sum(map(ord, name)) * 7
    r = rng(seed)
    base = np.array(SKINS[skin], float)
    hair, brows = np.array(hair, float), np.array(brows or hair, float)
    img = shade(solid(base, w, h), 0.96 + (noise(seed, 8, 5, w, h) - 0.5) * 0.18)
    y, x = np.mgrid[0:h, 0:w] / U

    def lay(draw, color, strength=1.0, soft=2.0):
        nonlocal img
        m = Image.new("L", (w, h), 0)
        draw(Brush(m))
        if soft:
            m = m.filter(ImageFilter.GaussianBlur(soft * U))
        img = mix(img, solid(np.clip(np.array(color, float), 0, 255), w, h), np.array(m, float) / 255 * strength)

    def oval(a, b, c, e): return lambda d: d.ellipse((cx + a, b, cx + c, e), fill=255)
    red, dark, light = base * (1.04, .78, .72), base * (.56, .46, .42), np.minimum(base * 1.18 + 8, 255)
    if dead:
        red, dark = base * (.8, .85, .7), base * (.4, .42, .4)
    # Planes of the face first: temples, cheekbones, jaw, brow.
    for s in (-1, 1):
        def side(a, b, c, e): return oval(*((a, b, c, e) if s > 0 else (-c, b, -a, e)))
        lay(side(17, 30, 30, 92), dark, 0.42, 4)
        lay(side(7, 54, 18, 68), red, 0.4, 3); lay(side(9, 51, 18, 58), light, 0.4, 2)
        lay(side(2.5, 39, 14, 53), dark, 0.62, 2); lay(side(3, 34, 13, 39), light, 0.3, 1.4)
        lay(side(5, 51, 12, 53.5), dark, 0.5 if age or dead else 0.28, 0.8)
        # Eye: white, iris, lids.
        ex = cx + s * 8
        lay(lambda d: d.polygon([(ex - 4.7, 46.6), (ex - 2, 44), (ex + 2, 44), (ex + 4.7, 46.6), (ex + 2, 49), (ex - 2, 49)], fill=255), (226, 218, 206) if not dead else (206, 200, 140), 1, 0.25)
        lay(lambda d: d.ellipse((ex - 2.1, 43.6, ex + 1.9, 48.8), fill=255), [(74, 50, 32), (62, 84, 104), (56, 42, 30)][seed % 3] if not dead else (168, 60, 40), 1, 0.2)
        lay(lambda d: d.ellipse((ex - 1.1, 45, ex + .8, 47.6), fill=255), (12, 10, 10), 1, 0.15)
        lay(lambda d: d.ellipse((ex - 1.5, 44.4, ex - .9, 45.2), fill=255), (250, 250, 250), 1, 0.1)
        lay(lambda d: d.line((ex - 5, 46.2, ex - 2, 43.4, ex + 2, 43.4, ex + 5, 46.2), fill=255, width=1.1), dark * 0.55, 0.95, 0.3)
        lay(lambda d: d.line((ex - 4.5, 47, ex - 1.8, 49.2, ex + 1.8, 49.2, ex + 4.5, 47), fill=255, width=.6), dark, 0.6, 0.4)
        lay(lambda d: d.line((ex - 5, 43, ex, 41, ex + 5, 43), fill=255, width=.6), dark, 0.55, 0.5)
        # Nose wing, nostril and the fold down to the mouth.
        lay(side(2.6, 58, 6, 64), dark, 0.42, 1.2); lay(side(1.1, 62.6, 3.8, 64.6), dark * 0.4, 0.9, 0.5)
        lay(lambda d: d.line((cx + s * 6, 61, cx + s * 11, 72), fill=255, width=1.4), dark, 0.6 if age else 0.3, 1.0)
        lay(side(8.5, 71.5, 11, 74.5), dark, 0.5, 0.9)
    lay(oval(-1.6, 44, 1.6, 61), light, 0.55, 1.2); lay(oval(-3, 57, 3, 62.5), red, 0.35, 1.2); lay(oval(-2, 57.5, 1, 60), light, 0.4, 0.8)
    lay(oval(-14, 20, 14, 34), light, 0.35, 4)
    lay(oval(-7, 64.6, 7, 68), dark, 0.22, 1.2)
    lip = base * ((.86, .56, .52) if not dead else (.62, .6, .55))
    lay(lambda d: d.polygon([(cx - 9.5, 72.6), (cx - 3, 70.2), (cx, 71), (cx + 3, 70.2), (cx + 9.5, 72.6), (cx, 73.4)], fill=255), lip * 0.85, 0.85, 0.5)
    lay(lambda d: d.polygon([(cx - 9, 72.8), (cx + 9, 72.8), (cx + 4, 77), (cx - 4, 77)], fill=255), lip * 1.12, 0.75, 0.7)
    lay(lambda d: d.line((cx - 9.5, 72.8, cx, 73.3, cx + 9.5, 72.8), fill=255, width=.8), dark * 0.4, 0.95, 0.3)
    lay(oval(-5, 77.6, 5, 80), dark, 0.42, 1.1); lay(oval(-6, 80.5, 6, 88), light, 0.35, 2)
    img = mix(img, solid(dark, w, h), step(84, 97, y) * 0.6)
    if age:
        for yy in (24, 28.5, 33):
            lay(lambda d: d.line((cx - 15, yy + 1, cx - 6, yy, cx + 6, yy + .4, cx + 15, yy + 1.2), fill=255, width=.7), dark, 0.55, 0.5)
    pores = blur(r.standard_normal((h, w)), 1.0)
    img = shade(img, 1 + pores * 0.07)
    if skin in ("pale", "tan", "olive"):  # five o'clock shadow
        jaw = np.exp(-((x - cx) / 27) ** 4) * step(63, 72, y)
        img = mix(img, solid(hair * 0.6 + 26, w, h), jaw * (0.2 + 0.3 * (r.random((h, w)) > 0.6)) * (0.2 if style == "long" else 0.55))

    im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)

    def strands(inside, colour, count, run, spread, thick=1):
        for _ in range(count):
            px, py = r.uniform(0, 128), r.uniform(-4, 96)
            if inside(px, py):
                c = tuple(int(v) for v in np.clip(colour * r.uniform(.55, 1.5) + r.uniform(0, 14), 0, 255))
                dx, dy = run(px, py)
                dx += r.uniform(-spread, spread)
                d.line((px * U, py * U, (px + dx) * U, (py + dy) * U), fill=c, width=thick)

    def fill(inside, colour):
        nonlocal im, d
        ys, xs = np.mgrid[0:h, 0:w] / U
        m = Image.fromarray((np.vectorize(inside)(xs, ys) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(3))
        im.paste(tuple(int(v) for v in colour * 0.7), (0, 0), m)
        d = ImageDraw.Draw(im)

    if beard:
        area = lambda a, b: (abs(a - cx) < 33 and b > 60 + 9 * np.exp(-((a - cx) / 14) ** 2) + (abs(a - cx) > 24) * -8) and not (abs(a - cx) < 8 and 70.5 < b < 76.5)
        fill(area, hair); strands(area, hair, 9000, lambda a, b: ((a - cx) * .04, 4), 1.0)
    if stache:
        area = lambda a, b: abs(a - cx) < 11.5 and 65.5 + abs(a - cx) * .12 < b < 71 + abs(a - cx) * .32
        fill(area, hair); strands(area, hair, 9000, lambda a, b: (np.sign(a - cx) * 2.4, 2.4), .6)
    strands(lambda a, b: 3.5 < abs(a - cx) < 14 and abs(b - 38.6 - abs(abs(a - cx) - 9) * .22) < 1.3, brows, 9000, lambda a, b: (np.sign(a - cx) * 2.4, -.5), .4, 2)
    if style != "bald":
        line = {"short": 22, "long": 23, "buzz": 20}[style]
        low = 96 if style == "long" else 60
        def area(a, b):
            q = abs(a - cx)
            front = line + 3 * np.sin(a * .9) * .4 - (q / 24) ** 2 * 3
            return b < front if q < 26 else (b < low if q > 35 else b < 42 + (q - 26) * 1.6)
        fill(area, hair)
        if style == "buzz":
            strands(area, hair, 26000, lambda a, b: (.3, .9), .3)
        else:
            strands(area, hair, 16000, lambda a, b: ((a - cx) * .06, 8 if style == "long" else 5), 1.3)
    save("head_" + name, grit(np.array(im.filter(ImageFilter.GaussianBlur(0.6)), float), 61, 0.05))


def torso(name, base, kind="tee", accent=(240, 236, 224), dirt=0.0):
    w = h = S
    y, x = np.mgrid[0:h, 0:w] / U
    img = solid(base, w, h)
    if kind == "stripes": img[(y.astype(int) // 9) % 2 == 0] = accent
    if kind == "plaid":
        img[(x.astype(int) % 21) < 5] *= 0.7; img[(y.astype(int) % 21) < 5] *= 0.7; img[(x.astype(int) % 21) == 12] = accent
    im = Image.fromarray(np.clip(img, 0, 255).astype("uint8")); d = Brush(im)
    dk = tuple(int(c * .55) for c in base)
    if kind in ("shirt", "plaid"):
        d.polygon([(52, 0), (76, 0), (64, 18)], fill=(206, 160, 128)); d.line((64, 16, 64, 127), fill=dk, width=2)
        for by in range(26, 124, 18): d.ellipse((60, by, 63, by + 3), fill=(238, 234, 220))
        d.polygon([(50, 0), (56, 0), (64, 18), (58, 20)], fill=tuple(min(255, int(c * 1.2)) for c in base)); d.polygon([(78, 0), (72, 0), (64, 18), (70, 20)], fill=tuple(min(255, int(c * 1.2)) for c in base))
    if kind == "suit":
        d.polygon([(48, 0), (80, 0), (64, 62)], fill=(232, 230, 222)); d.polygon([(61, 6), (67, 6), (69, 48), (64, 56), (59, 48)], fill=accent)
        d.line((48, 0, 64, 62), fill=dk, width=3); d.line((80, 0, 64, 62), fill=dk, width=3); d.line((64, 62, 64, 127), fill=dk, width=2); d.rectangle((78, 34, 90, 37), fill=(232, 230, 222))
    if kind == "jersey":
        d.rectangle((0, 34, 127, 52), fill=accent); d.rectangle((0, 40, 127, 46), fill=(196, 34, 28))
        d.polygon([(48, 0), (80, 0), (64, 20)], fill=(188, 142, 102)); d.line((47, 0, 64, 21, 81, 0), fill=accent, width=3)
        d.text((64, 70), "TITO", font=font(17), fill=accent, anchor="mm"); d.text((64, 94), "10", font=font(30), fill=accent, anchor="mm")
    if kind == "apron":
        d.polygon([(46, 14), (82, 14), (90, 44), (96, 127), (32, 127), (38, 44)], fill=accent)
        d.line((46, 14, 42, 0), fill=accent, width=3); d.line((82, 14, 86, 0), fill=accent, width=3); d.rectangle((50, 78, 78, 102), outline=tuple(int(c * .7) for c in accent))
        d.rectangle((0, 62, 34, 66), fill=accent); d.rectangle((94, 62, 128, 66), fill=accent)
    if kind == "hivis":
        d.rectangle((0, 50, 127, 60), fill=(226, 226, 214)); d.rectangle((0, 90, 127, 100), fill=(226, 226, 214))
    if kind == "bomb":
        d.rectangle((40, 0, 88, 127), outline=dk, width=2); d.line((64, 0, 64, 127), fill=dk, width=2)
        for by in (26, 58, 90): d.ellipse((54, by, 60, by + 6), fill=(206, 176, 96)); d.ellipse((68, by, 74, by + 6), fill=(206, 176, 96))
    # Creases, a weave, and shadow under the arms and at the hem.
    out = np.array(im.filter(ImageFilter.GaussianBlur(0.9)), float)
    seed = sum(map(ord, name)) * 3
    crease = noise(seed, 3, 3) * 0.7 + 0.3 * np.sin(x * 0.17 + noise(seed + 1, 3, 2) * 12 + y * 0.06) * step(30, 110, y)
    out = shade(out, relief(blur(crease, 4), 3.4, 7) * (0.96 + 0.04 * np.sin(x * U * 1.6) * np.sin(y * U * 1.6)))
    out = shade(out, 1 - 0.3 * np.exp(-((np.abs(x - 64) - 32) / 9) ** 2))
    if dirt: out = mix(out, solid((116, 70, 28), w, h), (noise(int(dirt * 100), 6, 4, w, h) - (0.68 - dirt * 0.12)) * 8 * (x > 34) * (x < 94))
    d2 = np.clip((y - 112) / 16, 0, 1); out = shade(out, 1 - d2 * 0.35)
    save("torso_" + name, grit(out, 71, 0.08))


def people():
    head("frank", "pale", (112, 62, 30), "bald", stache=True, age=True)
    head("noodle", "tan", (26, 22, 22), "short")
    head("naan", "brown", (24, 18, 16), "short", stache=True)
    head("tito", "olive", (34, 26, 22), "short", stache=True)
    head("inspector", "pale", (64, 58, 54), "short", age=True)
    head("bomber", "pale", (30, 26, 28), "short", beard=True)
    torso("frank", (196, 44, 36), "apron", (236, 230, 214), 0.35)
    torso("noodle", (232, 228, 216), "apron", (44, 104, 84), 0.2)
    torso("naan", (70, 92, 138), "apron", (222, 146, 48), 0.5)
    torso("tito", (24, 108, 62), "jersey", (246, 240, 224))
    torso("inspector", (62, 64, 74), "suit", (158, 32, 36)); torso("bomber", (52, 46, 44), "bomb")
    for name, c in (("denim", (66, 84, 118)), ("khaki", (150, 128, 90)), ("black", (54, 52, 56)), ("brown", (98, 72, 50))):
        w, h = 64 * U, 128 * U
        y, x = np.mgrid[0:h, 0:w] / U
        crease = noise(80 + len(name), 4, 3, w, h) + 0.1 * np.sin(y * 0.2 + noise(83, 3, 2, w, h) * 14)
        img = shade(solid(c, w, h), relief(crease, 2.4, 5) * (0.94 + 0.06 * np.sin((x + y) * U * 0.9)))
        img = mix(img, solid(np.array(c) * 1.45, w, h), np.exp(-((y - 60) / 34) ** 2) * noise(84, 5, 4, w, h) * (0.5 if name == "denim" else 0.2))
        img = shade(img, (1 - 0.4 * np.exp(-((x - 32) / .7) ** 2)) * (1 - 0.3 * np.exp(-((y - 120) / 2) ** 2)))
        save("pants_" + name, grit(img, 81, 0.08))
    im, d = canvas(64, 64, (236, 232, 226))
    for i in range(4):
        for j in range(4):
            hx, hy = i * 16 + (8 if j % 2 else 0) + 4, j * 16 + 6
            d.ellipse((hx - 3, hy - 2, hx, hy + 1), fill=(204, 40, 52)); d.ellipse((hx, hy - 2, hx + 3, hy + 1), fill=(204, 40, 52)); d.polygon([(hx - 2.8, hy + .6), (hx + 3.8, hy + .6), (hx + .5, hy + 5)], fill=(204, 40, 52))
    save("boxers", grit(np.array(im, float), 88, 0.06))
    w = 64 * U
    flesh = shade(solid((236, 232, 228), w, w), 0.97 + (noise(85, 6, 5, w, w) - 0.5) * 0.2)
    flesh = mix(flesh, solid((228, 188, 178), w, w), (noise(86, 5, 3, w, w) - 0.45) * 1.6)
    save("skin", shade(flesh, relief(noise(87, 40, 2, w, w), 0.5, 1)))


# --- Icons ---------------------------------------------------------------

def icons():
    def icon(name, draw, bubble=True):
        im = Image.new("RGBA", (384, 384), (0, 0, 0, 0)); d = Brush(im, 8)
        if bubble: d.rectangle((2, 2, 45, 45), fill=(250, 246, 232, 255), outline=(30, 26, 24, 255), width=2)
        draw(d); im.resize((96, 96), Image.LANCZOS).save(os.path.join(OUT, "icon_%s.webp" % name), lossless=True)
    K = (30, 26, 24)
    def bottle(c): return lambda d: (d.polygon([(18, 18), (30, 18), (33, 40), (15, 40)], fill=c, outline=K), d.polygon([(21, 18), (24, 7), (27, 18)], fill=c, outline=K), d.rectangle((17, 26, 31, 33), fill=(250, 246, 232)))
    icon("ketchup", bottle((206, 34, 28))); icon("mustard", bottle((240, 190, 30)))
    icon("scallion", lambda d: [d.line((15 + i * 6, 38, 21 + i * 6, 11), fill=(58, 148, 54), width=4) or d.line((15 + i * 6, 38, 16 + i * 6, 32), fill=(238, 240, 220), width=4) for i in range(3)])
    icon("egg", lambda d: (d.ellipse((9, 12, 39, 37), fill=(255, 255, 255), outline=K), d.ellipse((17, 17, 31, 31), fill=(246, 164, 30))))
    icon("curry", lambda d: (d.pieslice((8, 10, 40, 42), 0, 180, fill=(120, 74, 44), outline=K), d.ellipse((8, 20, 40, 32), fill=(224, 134, 26), outline=K)))
    icon("chutney", lambda d: (d.pieslice((8, 10, 40, 42), 0, 180, fill=(196, 190, 176), outline=K), d.ellipse((8, 20, 40, 32), fill=(86, 156, 58), outline=K)))
    icon("salsa", lambda d: (d.pieslice((8, 10, 40, 42), 0, 180, fill=(92, 88, 84), outline=K), d.ellipse((8, 20, 40, 32), fill=(208, 38, 24), outline=K), d.rectangle((16, 23, 19, 26), fill=(250, 240, 220)), d.rectangle((26, 26, 29, 29), fill=(80, 160, 50)), d.rectangle((31, 22, 34, 25), fill=(250, 240, 220))))
    icon("lime", lambda d: (d.ellipse((10, 10, 38, 38), fill=(66, 146, 40), outline=K), d.ellipse((14, 14, 34, 34), fill=(214, 240, 160)), [d.line((24, 24, 24 + int(11 * np.cos(a)), 24 + int(11 * np.sin(a))), fill=(110, 184, 60), width=2) for a in np.arange(0, 6.28, 1.047)]))
    icon("plain", lambda d: (d.line((14, 24, 34, 24), fill=(120, 110, 100), width=4)))
    def face(c, mouth, brow=0): return lambda d: (d.polygon([(8, 3), (39, 3), (44, 8), (44, 39), (39, 44), (8, 44), (3, 39), (3, 8)], fill=c, outline=K, width=2), d.ellipse((14, 16, 19, 23), fill=K), d.ellipse((29, 16, 34, 23), fill=K), brow and (d.line((11, 10, 20, 15), fill=K, width=3), d.line((37, 10, 28, 15), fill=K, width=3)), mouth(d))
    icon("happy", face((250, 206, 60), lambda d: d.chord((13, 20, 35, 38), 0, 180, fill=K)), False)
    icon("meh", face((236, 206, 130), lambda d: d.line((15, 32, 33, 32), fill=K, width=3)), False)
    icon("angry", face((226, 82, 48), lambda d: d.arc((14, 28, 34, 42), 200, 340, fill=K, width=3), 1), False)
    icon("sick", face((126, 178, 70), lambda d: (d.ellipse((17, 27, 31, 39), fill=(70, 100, 30), outline=K))), False)
    icon("scared", face((240, 226, 190), lambda d: d.ellipse((19, 27, 29, 40), fill=K)), False)
    icon("skull", lambda d: (d.ellipse((8, 5, 40, 34), fill=(240, 236, 224), outline=K, width=2), d.rectangle((16, 30, 32, 41), fill=(240, 236, 224), outline=K), d.ellipse((13, 15, 22, 25), fill=K), d.ellipse((26, 15, 35, 25), fill=K), d.line((21, 34, 21, 40), fill=K), d.line((27, 34, 27, 40), fill=K)), False)
    bubble = lambda d: (d.polygon([(6, 6), (42, 6), (42, 32), (24, 32), (15, 43), (15, 32), (6, 32)], fill=(250, 246, 232), outline=K, width=2))
    icon("talk", lambda d: (bubble(d), [d.ellipse((x - 3, 16, x + 3, 22), fill=K) for x in (14, 24, 34)]), False)
    icon("music", lambda d: (d.rectangle((17, 9, 21, 36), fill=(250, 200, 60), outline=K), d.rectangle((33, 6, 37, 32), fill=(250, 200, 60), outline=K), d.polygon([(17, 9), (37, 5), (37, 13), (17, 17)], fill=(250, 200, 60), outline=K), d.ellipse((8, 31, 22, 42), fill=(250, 200, 60), outline=K, width=2), d.ellipse((24, 27, 38, 38), fill=(250, 200, 60), outline=K, width=2)), False)
    icon("target", lambda d: [d.ellipse((24 - r, 24 - r, 24 + r, 24 + r), fill=c, outline=K if r == 21 else None, width=2) for r, c in ((21, (214, 34, 28)), (15, (250, 246, 232)), (9, (214, 34, 28)), (3, (250, 246, 232)))], False)
    icon("fast", lambda d: d.polygon([(27, 6), (12, 26), (22, 26), (18, 42), (36, 20), (26, 20)], fill=(240, 120, 30), outline=K))
    icon("storage", lambda d: (d.rectangle((10, 14, 38, 37), fill=(178, 128, 76), outline=K), d.line((10, 14, 38, 37), fill=K, width=2), d.line((38, 14, 10, 37), fill=K, width=2)))
    icon("price", lambda d: (d.ellipse((8, 8, 40, 40), fill=(244, 196, 50), outline=K), d.text((24, 24), "$", font=font(52), fill=K, anchor="mm")))
    icon("pistol", lambda d: (d.rectangle((9, 15, 39, 23), fill=(70, 72, 78), outline=K), d.polygon([(13, 23), (22, 23), (19, 37), (10, 37)], fill=(98, 66, 42), outline=K)))
    icon("rocket", lambda d: (d.rectangle((6, 20, 34, 28), fill=(82, 96, 62), outline=K), d.polygon([(34, 16), (44, 24), (34, 32)], fill=(190, 60, 40), outline=K), d.rectangle((16, 28, 20, 37), fill=K)))
    icon("mine", lambda d: (d.ellipse((7, 18, 41, 36), fill=(82, 90, 60), outline=K, width=2), d.ellipse((18, 14, 30, 24), fill=(196, 44, 36), outline=K)))

    ability_icons()


def ability_icons():
    """Dark tiles for the augments, in the colour of their tier. Which tier that is comes from scripts/augments.gd."""
    K = (24, 18, 16); W = (250, 244, 226); SK = (240, 196, 160); BR = (112, 70, 42); RED = (206, 44, 34); NOOD = (250, 214, 120)
    BACK = {"BRONZE": ((92, 52, 28), (224, 142, 84)), "SILVER": ((66, 76, 92), (206, 218, 236)), "GOLD": ((116, 78, 12), (255, 206, 66)), "cook": ((84, 40, 20), (222, 116, 62))}
    def icon(name, kind, draw):
        im = Image.new("RGBA", (384, 384), (0, 0, 0, 0)); d = Brush(im, 8)
        dark, light = BACK[kind]
        d.polygon([(5, 1), (43, 1), (47, 5), (47, 43), (43, 47), (5, 47), (1, 43), (1, 5)], fill=dark, outline=K, width=2)
        for i in range(12):  # rays from the middle
            if i % 2: d.polygon([(24, 24)] + [(24 + 21 * np.cos(a), 24 + 21 * np.sin(a)) for a in (i * np.pi / 6, (i + 1) * np.pi / 6)], fill=tuple(int(c * 1.22) for c in dark))
        draw(d)
        d.polygon([(5, 2), (43, 2), (46, 5), (46, 43), (43, 46), (5, 46), (2, 43), (2, 5)], outline=light, width=2)
        shape = Image.new("L", im.size, 0); ImageDraw.Draw(shape).polygon([v * 8 for q in [(5, 1), (43, 1), (47, 5), (47, 43), (43, 47), (5, 47), (1, 43), (1, 5)] for v in q], fill=255)
        im.putalpha(shape)
        im.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, "icon_%s.webp" % name), lossless=True)
    def thick(d, points, color, width, edge=2):
        for c, w in ((K, width + edge), (color, width)):
            for a, b in zip(points, points[1:]): d.line((*a, *b), fill=c, width=w)
            for x, y in points: d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=c)
    def star(x, y, big, small, n, turn=0.0):
        return [(x + (small if i % 2 else big) * np.cos(turn + i * np.pi / n), y + (small if i % 2 else big) * np.sin(turn + i * np.pi / n)) for i in range(n * 2)]
    def man(d, x, y, color, k=1.0):  # a little figure, to show what happens to people
        thick(d, [(x, y), (x, y + 8 * k)], color, 4 * k); d.ellipse((x - 3 * k, y - 9 * k, x + 3 * k, y - 3 * k), fill=color, outline=K)
        thick(d, [(x, y + 8 * k), (x - 3 * k, y + 14 * k)], color, 2.4 * k); thick(d, [(x, y + 8 * k), (x + 3 * k, y + 14 * k)], color, 2.4 * k)

    def slap(d):
        for i in range(3): d.arc((8 + i * 3, 10 + i * 3, 46 - i * 2, 48 - i * 2), 195, 265, fill=W, width=1)
        thick(d, [(11, 39), (20, 28), (28, 20), (37, 14)], (214, 92, 52), 9)
        d.line((16, 31, 33, 14), fill=(250, 160, 110), width=2); d.polygon(star(36, 13, 9, 4, 6), fill=(255, 226, 90), outline=K)
    def smash(d):
        d.polygon(star(24, 38, 20, 11, 9, 0.2), fill=(250, 180, 60), outline=K)
        d.polygon([(17, 8), (31, 8), (31, 20), (38, 20), (24, 36), (10, 20), (17, 20)], fill=W, outline=K, width=2)
        d.line((8, 41, 40, 41), fill=K, width=2); d.line((14, 41, 10, 45), fill=K, width=1); d.line((33, 41, 38, 45), fill=K, width=1)
    def plane(d):  # a hot dog with wings, coming down
        BUN = (238, 176, 92)
        d.polygon([(20, 20), (9, 5), (17, 5), (32, 16)], fill=RED, outline=K); d.polygon([(27, 29), (42, 41), (43, 33), (33, 18)], fill=RED, outline=K)
        d.polygon([(34, 14), (32, 4), (37, 4), (41, 10)], fill=RED, outline=K); d.polygon([(34, 14), (44, 16), (44, 11), (38, 7)], fill=RED, outline=K)
        thick(d, [(15, 29), (32, 12)], BUN, 13); thick(d, [(19, 34), (36, 17)], BUN, 11); thick(d, [(12, 36), (38, 10)], (206, 82, 44), 8)
        zig = [(14 + i * 3.1 + (1.6 if i % 2 else -1.6), 34 - i * 3.1 + (1.6 if i % 2 else -1.6)) for i in range(8)]
        for a, b in zip(zig, zig[1:]): d.line((*a, *b), fill=(255, 216, 50), width=2)
        d.line((5, 34, 14, 43), fill=W, width=3)
    def hook(d):
        thick(d, [(7, 8), (13, 12), (18, 9), (24, 14), (29, 12), (32, 19)], NOOD, 3)
        thick(d, [(32, 19), (32, 33), (28, 39), (21, 39), (17, 33)], (206, 212, 220), 4); d.polygon([(12, 34), (18, 24), (22, 34)], fill=(206, 212, 220), outline=K)
    def spin(d):
        for i in range(6):
            a = i * np.pi / 3; pts = [(24 + r * np.cos(a + r * 0.075), 24 + r * np.sin(a + r * 0.075)) for r in range(2, 20, 3)]
            thick(d, pts, NOOD if i % 2 else (236, 178, 80), 3)
        d.ellipse((20, 20, 28, 28), fill=W, outline=K)
    def steam(d):
        d.rectangle((3, 3, 45, 19), fill=(226, 228, 224)); d.rectangle((3, 29, 45, 45), fill=(226, 228, 224))
        for x in (6, 15, 24, 33, 42): d.ellipse((x - 6, 13, x + 6, 22), fill=(226, 228, 224)); d.ellipse((x - 6, 26, x + 6, 35), fill=(226, 228, 224))
        for x in (12, 24, 36): d.line((x, 11, x + 2, 7), fill=(160, 164, 164), width=2); d.line((x - 2, 41, x, 37), fill=(160, 164, 164), width=2)
        d.rectangle((22, 22, 26, 27), fill=RED); d.line((14, 24, 34, 24), fill=RED, width=1)
    def curry(d):
        d.ellipse((5, 30, 43, 44), fill=(222, 122, 22), outline=K, width=2); d.ellipse((12, 33, 32, 40), fill=(250, 170, 50))
        for x, y, r in ((24, 12, 7), (13, 20, 4), (35, 21, 4)): d.polygon([(x, y - r * 1.7), (x + r, y), (x - r, y)], fill=(240, 140, 30), outline=K); d.pieslice((x - r, y - r, x + r, y + r), 0, 180, fill=(240, 140, 30), outline=K)
        for x in (15, 26, 35): d.ellipse((x, 34, x + 3, 37), fill=K)
    def jet(d):
        for x, y, r in ((13, 38, 7), (24, 41, 7), (34, 37, 7), (18, 31, 5), (29, 31, 5)): d.ellipse((x - r, y - r, x + r, y + r), fill=(150, 196, 60), outline=(70, 100, 24))
        d.ellipse((13, 12, 24, 28), fill=(84, 112, 176), outline=K); d.ellipse((23, 12, 34, 28), fill=(84, 112, 176), outline=K); d.rectangle((14, 11, 33, 15), fill=BR, outline=K); d.polygon([(24, 3), (30, 10), (18, 10)], fill=W, outline=K)
    def vomit(d):
        d.ellipse((3, 8, 25, 32), fill=(150, 190, 80), outline=K, width=2); d.line((9, 14, 14, 17), fill=K, width=2); d.line((21, 13, 16, 17), fill=K, width=2)
        d.polygon([(18, 21), (46, 12), (46, 39), (18, 28)], fill=(140, 150, 36), outline=K); d.polygon([(20, 23), (46, 19), (46, 28), (20, 26)], fill=(196, 206, 70))
        for x, y in ((30, 21), (38, 31), (41, 18), (33, 28)): d.rectangle((x, y, x + 3, y + 3), fill=(236, 120, 36))
    def shaker(d):
        for x, y in ((9, 8), (18, 4), (4, 17)): d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(240, 60, 30), outline=K)
        d.polygon([(20, 17), (31, 13), (39, 38), (24, 43)], fill=(206, 34, 26), outline=K, width=2); d.polygon([(23, 25), (34, 21), (37, 31), (26, 35)], fill=(255, 220, 90), outline=K)
        d.polygon([(20, 17), (31, 13), (25, 6), (17, 9)], fill=(40, 130, 70), outline=K)
        for s in (0, 1): d.arc((5 + s * 30, 20, 15 + s * 30, 36), 100 if s == 0 else 280, 260 if s == 0 else 440, fill=W, width=2)
    def slide(d):
        d.ellipse((4, 34, 44, 45), fill=(232, 186, 60), outline=K, width=2); d.ellipse((10, 36, 26, 41), fill=(255, 226, 130))
        for y, x in ((13, 4), (21, 2), (29, 6)): thick(d, [(x + 2, y), (x + 11, y)], (250, 220, 120), 2)
        thick(d, [(20, 30), (27, 22), (37, 33)], W, 5); d.ellipse((21, 7, 32, 18), fill=SK, outline=K); thick(d, [(27, 22), (38, 17)], W, 3)
    def relieve(d):
        pts = [(9 + i * 3.4, 15 - 1.6 * i + 0.27 * i * i + (0 if i < 3 else 0.0)) for i in range(10)]
        thick(d, pts, (250, 220, 60), 5); d.ellipse((30, 33, 46, 43), fill=(250, 220, 60), outline=K)
        d.rectangle((3, 7, 11, 22), fill=(70, 96, 150), outline=K); d.line((11, 14, 16, 13), fill=SK, width=4)
    def pan(d):
        for x in (16, 24, 32): d.polygon([(x, 34), (x + 5, 41), (x, 45), (x - 5, 41)], fill=(250, 140, 40), outline=K)
        d.pieslice((8, 12, 40, 40), 0, 180, fill=(74, 78, 86), outline=K, width=2); d.rectangle((38, 24, 46, 28), fill=BR, outline=K)
        for x in (17, 24, 31): d.arc((x - 3, 8, x + 3, 15), 90, 270, fill=W, width=2); d.arc((x - 3, 14, x + 3, 21), 270, 450, fill=W, width=2)
    def fat(d):
        d.ellipse((9, 14, 39, 43), fill=W, outline=K, width=2); d.ellipse((18, 4, 30, 16), fill=SK, outline=K); d.line((24, 27, 24, 31), fill=K, width=2)
        thick(d, [(3, 24), (8, 27)], W, 2); thick(d, [(45, 24), (40, 27)], W, 2)
    def broth(d):
        d.pieslice((6, 10, 42, 44), 0, 180, fill=(70, 74, 84), outline=K, width=2); d.ellipse((6, 21, 42, 33), fill=(200, 110, 50), outline=K)
        thick(d, [(17, 26), (31, 11)], W, 4); d.ellipse((28, 5, 34, 11), fill=W, outline=K); d.ellipse((32, 9, 38, 15), fill=W, outline=K)
    def rise(d):
        thick(d, [(24, 44), (24, 24)], (130, 176, 90), 9); d.rectangle((15, 14, 33, 27), fill=(130, 176, 90), outline=K)
        for i in range(4): thick(d, [(17 + i * 4.6, 15), (15 + i * 6, 5 + abs(i - 1.5) * 2)], (130, 176, 90), 3)
        d.pieslice((4, 34, 44, 56), 180, 360, fill=BR, outline=K)
    def spicy(d):  # a chilli that somebody has tried to stop with a shield
        d.polygon([(24, 4), (42, 10), (39, 32), (24, 45), (9, 32), (6, 10)], fill=W, outline=K, width=2)
        thick(d, [(18, 14), (20, 22), (25, 29), (33, 33)], RED, 7); d.line((19, 14, 21, 22, 26, 28), fill=(250, 130, 90), width=2); thick(d, [(18, 13), (15, 8)], (60, 140, 50), 3)
    GOLDY = (255, 206, 66); STEEL = (190, 200, 212); GRN = (92, 190, 80); BLUE = (84, 140, 220); CRATE = (196, 140, 80); GREY = (112, 104, 100); PINK = (240, 160, 160); BUN = (238, 176, 92); SAUS = (206, 82, 44)
    def box(d, x, y, w, h, c=CRATE):
        d.rectangle((x, y, x + w, y + h), fill=c, outline=K, width=2); d.line((x + 2, y + h / 2, x + w - 2, y + h / 2), fill=K, width=1)
    def coin(d, x, y, r):
        d.ellipse((x - r, y - r, x + r, y + r), fill=GOLDY, outline=K, width=2); d.ellipse((x - r * .6, y - r * .6, x + r * .6, y + r * .6), outline=(176, 124, 20), width=1)
        d.line((x, y - r * .4, x, y + r * .4), fill=(140, 92, 10), width=2)
    def arrow(d, x, y, dx, dy, c=W, w=4, head=6):  # from here, this far
        n = (dx * dx + dy * dy) ** .5; ux, uy = dx / n, dy / n; ex, ey = x + dx, y + dy
        thick(d, [(x, y), (ex - ux * head * .6, ey - uy * head * .6)], c, w)
        d.polygon([(ex + ux * 2, ey + uy * 2), (ex - ux * head - uy * head * .9, ey - uy * head + ux * head * .9), (ex - ux * head + uy * head * .9, ey - uy * head - ux * head * .9)], fill=c, outline=K)
    def cart(d, x, y, k=1.0, c=RED):
        d.rectangle((x, y + 10 * k, x + 24 * k, y + 20 * k), fill=c, outline=K, width=2)
        d.polygon([(x - 2 * k, y + 2 * k), (x + 26 * k, y + 2 * k), (x + 23 * k, y - 5 * k), (x + 1 * k, y - 5 * k)], fill=W, outline=K)
        d.line((x + 2 * k, y + 2 * k, x + 2 * k, y + 10 * k), fill=K, width=2); d.line((x + 22 * k, y + 2 * k, x + 22 * k, y + 10 * k), fill=K, width=2)
        for wx in (5, 19): d.ellipse((x + (wx - 4) * k, y + 17 * k, x + (wx + 4) * k, y + 25 * k), fill=(60, 60, 64), outline=K, width=2)
    def clock(d, x, y, r, c=W):
        d.ellipse((x - r, y - r, x + r, y + r), fill=c, outline=K, width=2); d.line((x, y, x, y - r * .65), fill=K, width=2); d.line((x, y, x + r * .5, y + r * .2), fill=K, width=2)
    def dynamite(d, x, y, k=1.0):
        for i in range(3): d.rectangle((x + i * 7 * k, y, x + (i * 7 + 6) * k, y + 19 * k), fill=RED, outline=K)
        d.rectangle((x - 1, y + 7 * k, x + 21 * k, y + 11 * k), fill=(50, 50, 54)); thick(d, [(x + 10 * k, y), (x + 12 * k, y - 5 * k), (x + 17 * k, y - 6 * k)], W, 1.5, 1); d.polygon(star(x + 19 * k, y - 7 * k, 5 * k, 2 * k, 6), fill=GOLDY, outline=K)
    def dog(d, x, y, k=1.0, t=-0.6):
        c, s_ = np.cos(t), np.sin(t); p = lambda u, v: (x + (u * c - v * s_) * k, y + (u * s_ + v * c) * k)
        thick(d, [p(-9, -3), p(9, -3)], BUN, 7 * k); thick(d, [p(-9, 3), p(9, 3)], BUN, 7 * k); thick(d, [p(-12, 0), p(12, 0)], SAUS, 5 * k)
        for i in range(5): d.line((*p(-9 + i * 4, -1.5 if i % 2 else 1.5), *p(-5 + i * 4, 1.5 if i % 2 else -1.5)), fill=(255, 216, 50), width=2)

    def bulk(d): box(d, 7, 24, 18, 17); box(d, 25, 24, 17, 17); box(d, 15, 7, 18, 17)
    def ammo(d):
        for i in range(4): d.rectangle((9 + i * 8, 18, 14 + i * 8, 39), fill=(222, 170, 60), outline=K); d.pieslice((9 + i * 8, 10, 14 + i * 8, 26), 180, 360, fill=(190, 96, 60), outline=K)
    def green(d):
        d.rectangle((5, 20, 43, 30), fill=(230, 180, 60), outline=K, width=2); d.rectangle((13, 21, 35, 29), fill=GRN); arrow(d, 19, 37, -10, 0, W, 2, 5); arrow(d, 29, 37, 10, 0, W, 2, 5); d.rectangle((22, 14, 26, 34), fill=W, outline=K)
    def wheels(d):
        cart(d, 17, 14)
        for i in range(3): thick(d, [(4 + i * 2, 18 + i * 7), (12, 18 + i * 7)], W, 2)
    def lid(d):
        d.pieslice((8, 14, 40, 44), 180, 360, fill=STEEL, outline=K, width=2); d.rectangle((5, 28, 43, 33), fill=STEEL, outline=K, width=2); d.ellipse((21, 8, 27, 15), fill=STEEL, outline=K)
        d.rectangle((18, 27, 30, 39), fill=GOLDY, outline=K, width=2); d.arc((20, 20, 28, 32), 180, 360, fill=K, width=2); d.ellipse((22, 31, 26, 35), fill=K)
    def gift(c):
        def draw(d):
            d.rectangle((10, 22, 38, 42), fill=c, outline=K, width=2); d.rectangle((7, 16, 41, 24), fill=c, outline=K, width=2); d.rectangle((21, 16, 27, 42), fill=RED)
            d.ellipse((13, 7, 24, 16), outline=RED, width=3); d.ellipse((24, 7, 35, 16), outline=RED, width=3); d.polygon([(26, 26), (31, 32), (26, 38), (21, 32)], fill=W, outline=K)
        return draw
    def shoes(d):
        d.polygon([(12, 14), (23, 14), (26, 24), (41, 29), (43, 36), (12, 36)], fill=RED, outline=K, width=2); d.rectangle((12, 36, 43, 40), fill=W, outline=K); d.line((24, 21, 29, 19), fill=W, width=2); d.line((27, 25, 32, 22), fill=W, width=2)
        for i in range(3): thick(d, [(3, 17 + i * 8), (9, 17 + i * 8)], W, 2)
    def digger(d):
        d.polygon([(10, 24), (38, 24), (35, 44), (13, 44)], fill=(96, 110, 104), outline=K, width=2)
        d.ellipse((13, 7, 35, 27), fill=GREY, outline=K); d.polygon([(13, 13), (14, 4), (21, 9)], fill=GREY, outline=K); d.polygon([(35, 13), (34, 4), (27, 9)], fill=GREY, outline=K)
        d.ellipse((14, 13, 23, 20), fill=K); d.ellipse((25, 13, 34, 20), fill=K); d.ellipse((17, 15, 20, 18), fill=W); d.ellipse((28, 15, 31, 18), fill=W); d.ellipse((22, 20, 26, 24), fill=K)
    YEL = (250, 220, 60)
    def drop(d, x, y, r, c=YEL):
        d.polygon([(x, y - r * 2), (x + r, y), (x - r, y)], fill=c, outline=K); d.pieslice((x - r, y - r, x + r, y + r), 0, 180, fill=c, outline=K); d.rectangle((x - r + 1, y - 1.5, x + r - 1, y + .5), fill=c)
    def bladder(d):
        clock(d, 18, 30, 12); drop(d, 34, 20, 8)
        for y in (34, 40): thick(d, [(33, y), (43, y)], W, 2)
    def stream(d):
        thick(d, [(6 + i * 3.2, 34 - 6.2 * i * (1 - i / 10.5)) for i in range(11)], YEL, 4); d.rectangle((3, 28, 9, 44), fill=(70, 96, 150), outline=K)
        for r, c in ((9, RED), (6, W), (3, RED)): d.ellipse((37 - r, 35 - r, 37 + r, 35 + r), fill=c, outline=K if r == 9 else None)
    def burrito(d):
        thick(d, [(14, 33), (31, 16)], (238, 206, 150), 15); d.polygon([(8, 27), (20, 39), (13, 44), (4, 35)], fill=STEEL, outline=K)
        d.ellipse((25, 8, 40, 23), fill=(150, 84, 44), outline=K, width=2); d.ellipse((28, 11, 32, 15), fill=GRN); d.ellipse((33, 14, 37, 18), fill=RED)
        for x in (31, 38): d.arc((x - 3, 28, x + 3, 36), 90, 270, fill=(170, 210, 70), width=2); d.arc((x - 3, 35, x + 3, 43), 270, 450, fill=(170, 210, 70), width=2)
    def till(d):
        cart(d, 4, 19); d.polygon(star(31, 17, 12, 5, 7), fill=(255, 226, 90), outline=K); coin(d, 38, 33, 6); coin(d, 35, 7, 5); coin(d, 42, 20, 4)
    def review(d):
        d.ellipse((4, 6, 44, 35), fill=W, outline=K, width=2); d.polygon([(12, 32), (9, 44), (23, 34)], fill=W, outline=K); d.line((13, 32, 22, 33), fill=W, width=3)
        for i in range(3): d.polygon(star(13 + i * 11, 21, 6, 2.6, 5, -np.pi / 2), fill=RED if i == 0 else (196, 190, 176), outline=K)
    def outbreak(d):
        SICK = (140, 190, 70)
        man(d, 24, 15, SICK, 1.25); man(d, 9, 27, W, 1.0); man(d, 39, 27, W, 1.0); arrow(d, 18, 24, -4, 5, SICK, 2, 5); arrow(d, 30, 24, 4, 5, SICK, 2, 5)
        for x, y in ((14, 8), (34, 8), (24, 40)): d.polygon(star(x, y, 4, 2, 7), fill=SICK, outline=K)
    def thief(d): cart(d, 20, 14, 0.9, BLUE); man(d, 10, 18, (50, 50, 56), 1.3); thick(d, [(10, 23), (20, 25)], (50, 50, 56), 3)
    def bomb(d): dynamite(d, 10, 18, 1.25)
    def slowfood(d): clock(d, 18, 20, 13); coin(d, 33, 35, 8); coin(d, 38, 27, 6)
    def lamp(d):
        d.line((24, 2, 24, 9), fill=K, width=2); d.pieslice((9, 7, 39, 33), 180, 360, fill=RED, outline=K, width=2); d.polygon([(11, 22), (37, 22), (43, 40), (5, 40)], fill=(255, 226, 130)); dog(d, 24, 36, 0.85, 0.0)
    def sticky(d):
        coin(d, 33, 14, 9); thick(d, [(7, 42), (17, 31)], SK, 9); d.ellipse((12, 20, 28, 36), fill=SK, outline=K, width=2)
        for a in ((26, 22), (29, 26), (28, 31)): thick(d, [(22, 28), a], SK, 4)
        for x in (18, 24): d.line((x, 34, x, 41), fill=(150, 220, 90), width=2)
    def megaphone(d):
        d.polygon([(11, 20), (32, 8), (32, 38), (11, 28)], fill=RED, outline=K, width=2); d.rectangle((6, 19, 12, 29), fill=W, outline=K, width=2); d.polygon([(14, 29), (20, 32), (20, 41), (15, 41)], fill=W, outline=K)
        for r in (6, 11): d.arc((30 - r + 4, 23 - r, 30 + r + 4, 23 + r), 305, 55, fill=W, width=2)
    def disguise(d):
        for x in (8, 27): d.ellipse((x, 16, x + 14, 28), fill=(190, 220, 236), outline=K, width=3)
        d.line((21, 21, 28, 21), fill=K, width=3); d.ellipse((19, 22, 30, 35), fill=SK, outline=K); d.polygon([(24, 33), (39, 38), (33, 42), (24, 38), (15, 42), (9, 38)], fill=(70, 44, 26), outline=K)
        thick(d, [(9, 12), (20, 9)], (70, 44, 26), 3); thick(d, [(29, 9), (40, 12)], (70, 44, 26), 3)
    def trap(d):
        dynamite(d, 14, 14, 0.9); d.polygon([(9, 24), (39, 24), (35, 45), (13, 45)], fill=(80, 100, 90), outline=K, width=2)
        for x in (18, 24, 30): d.line((x, 28, x, 41), fill=K, width=1)
        d.rectangle((7, 22, 41, 26), fill=(110, 134, 122), outline=K)
    def rat(d):
        thick(d, [(9, 34), (4, 26), (9, 18), (5, 11)], PINK, 2); d.ellipse((8, 19, 36, 41), fill=GREY, outline=K, width=2); d.polygon([(26, 22), (45, 33), (28, 40)], fill=GREY, outline=K); d.ellipse((24, 14, 33, 24), fill=PINK, outline=K, width=2)
        d.ellipse((34, 27, 37, 30), fill=K); d.ellipse((42, 31, 46, 35), fill=PINK, outline=K); d.line((38, 35, 46, 40), fill=W, width=1); d.line((38, 34, 47, 37), fill=W, width=1)
        for x in (15, 27): d.ellipse((x, 38, x + 7, 43), fill=PINK, outline=K)
    def michelin(d): d.polygon(star(24, 25, 20, 9, 5, -np.pi / 2), fill=(226, 40, 50), outline=K, width=2); d.polygon(star(24, 25, 12, 5.4, 5, -np.pi / 2), fill=(255, 130, 120))
    def roach(d):
        for y, w in ((19, 17), (26, 19), (33, 17)):
            for q in (-1, 1): thick(d, [(24, y), (24 + q * w * .7, y - 2), (24 + q * w, y + 5)], (60, 30, 16), 2)
        d.line((22, 11, 13, 2), fill=K, width=1); d.line((26, 11, 35, 2), fill=K, width=1)
        d.ellipse((15, 13, 33, 44), fill=(130, 64, 30), outline=K, width=2); d.line((24, 19, 24, 43), fill=K, width=1); d.ellipse((17, 8, 31, 19), fill=(96, 46, 22), outline=K, width=2)
    def racket(d):
        d.ellipse((12, 6, 36, 24), fill=(50, 50, 56), outline=K); d.rectangle((6, 17, 42, 22), fill=(50, 50, 56), outline=K); d.rectangle((13, 14, 35, 17), fill=RED); d.pieslice((13, 10, 35, 36), 0, 180, fill=SK, outline=K); d.rectangle((15, 22, 33, 25), fill=K); coin(d, 35, 37, 8); coin(d, 13, 38, 7)
    def snitch(d):
        thick(d, [(12, 12), (12, 22), (18, 32), (28, 38), (37, 38)], (50, 50, 56), 6); d.ellipse((7, 5, 19, 17), fill=(50, 50, 56), outline=W); d.ellipse((32, 31, 44, 43), fill=(50, 50, 56), outline=W)
        d.rectangle((26, 7, 42, 27), fill=W, outline=K, width=2); d.line((30, 17, 33, 21, 38, 12), fill=RED, width=3)
    def kit(d):
        box(d, 9, 25, 30, 18); d.pieslice((8, 2, 40, 34), 180, 360, fill=W, outline=K, width=2)
        for x in (18, 30): d.line((x, 3 + abs(x - 24) * .3, x, 18), fill=RED, width=3)
        d.line((9, 18, 14, 25), fill=K, width=1); d.line((39, 18, 34, 25), fill=K, width=1); d.polygon([(24, 38), (17, 30), (24, 27), (31, 30)], fill=GRN, outline=K)
    def shot(d):
        dog(d, 29, 20, 1.15)
        for i in range(3): thick(d, [(5 + i * 5, 35 + i * 3), (12 + i * 5, 29 + i * 3)], W, 2)
    def oneflip(d):
        thick(d, [(9, 36), (36, 36)], (70, 72, 78), 5); thick(d, [(13, 29), (33, 29)], SAUS, 9); d.line((14, 27, 31, 27), fill=(250, 160, 110), width=2)
        d.arc((12, 6, 34, 26), 180, 350, fill=W, width=3); d.polygon([(30, 14), (38, 13), (35, 21)], fill=W); d.ellipse((19, 9, 29, 20), fill=GOLDY, outline=K); d.line((24, 11, 24, 18), fill=K, width=2)
    def footlong(d): dog(d, 24, 18, 1.35, 0.0); arrow(d, 20, 37, -14, 0, W, 3, 6); arrow(d, 28, 37, 14, 0, W, 3, 6)
    def notdog(d):
        d.ellipse((13, 13, 35, 38), fill=(190, 140, 86), outline=K, width=2); d.ellipse((7, 11, 16, 28), fill=(120, 78, 44), outline=K); d.ellipse((32, 11, 41, 28), fill=(120, 78, 44), outline=K); d.ellipse((18, 20, 21, 24), fill=K); d.ellipse((27, 20, 30, 24), fill=K); d.ellipse((21, 27, 27, 32), fill=K)
        d.ellipse((4, 4, 44, 44), outline=RED, width=4); d.line((10, 10, 38, 38), fill=RED, width=4)
    def endless(d):
        d.pieslice((6, 14, 42, 48), 0, 180, fill=W, outline=K, width=2); d.ellipse((6, 25, 42, 37), fill=(200, 110, 50), outline=K)
        pts = [(24 + 14 * np.cos(a) / (1 + np.sin(a) ** 2), 14 + 16 * np.sin(a) * np.cos(a) / (1 + np.sin(a) ** 2)) for a in np.linspace(0, 2 * np.pi, 30)]; thick(d, pts, NOOD, 3)
    def elastic(d):
        d.polygon([(6, 20), (16, 13), (32, 13), (42, 20), (42, 30), (32, 35), (16, 35), (6, 30)], fill=(250, 226, 170), outline=K, width=2); arrow(d, 21, 24, -13, 0, RED, 3, 6); arrow(d, 27, 24, 13, 0, RED, 3, 6)
    def moreish(d):
        man(d, 20, 18, GRN, 1.4); d.arc((8, 5, 44, 43), 300, 80, fill=W, width=3); d.polygon([(26, 38), (35, 34), (34, 45)], fill=W, outline=K)
    def tuesday(d):
        d.rectangle((8, 10, 40, 42), fill=W, outline=K, width=2); d.rectangle((8, 10, 40, 17), fill=RED, outline=K); d.line((15, 6, 15, 13), fill=K, width=2); d.line((33, 6, 33, 13), fill=K, width=2)
        d.pieslice((13, 21, 35, 47), 180, 360, fill=(245, 196, 80), outline=K, width=2)
        for x in (18, 24, 30): d.ellipse((x - 3, 20, x + 3, 25), fill=GRN if x != 24 else RED, outline=K)
    def mariachi(d):
        d.ellipse((4, 17, 44, 29), fill=(226, 180, 90), outline=K, width=2); d.pieslice((15, 6, 33, 34), 180, 360, fill=(226, 180, 90), outline=K, width=2); d.rectangle((15, 17, 33, 21), fill=RED)
        for x, y in ((13, 40), (31, 42)): d.ellipse((x - 4, y - 3, x + 3, y + 3), fill=W, outline=K); d.line((x + 2, y, x + 2, y - 10), fill=W, width=2); d.line((x + 2, y - 10, x + 8, y - 8), fill=W, width=2)
    pictures = {"bulk": bulk, "ammo": ammo, "green": green, "wheels": wheels, "lid": lid, "lining": gift(STEEL), "shoes": shoes, "digger": digger, "bladder": bladder, "stream": stream, "burrito": burrito, "till": till,
        "thief": thief, "bomb": bomb, "ticket": gift(GOLDY), "slowfood": slowfood, "lamp": lamp, "review": review, "outbreak": outbreak, "sticky": sticky, "megaphone": megaphone,
        "disguise": disguise, "trap": trap, "rat": rat, "star": michelin, "roach": roach, "racket": racket, "snitch": snitch, "kit": kit,
        "shot": shot, "boned": fat, "oneflip": oneflip, "slap": slap, "smash": smash, "plane": plane, "footlong": footlong,
        "notdog": notdog, "meat": broth, "hook": hook, "spin": spin, "steam": steam, "broth": endless, "raise": rise, "elastic": elastic, "curry": curry, "moreish": moreish, "jet": jet, "vomit": vomit,
        "stomach": spicy, "tuesday": tuesday, "shaker": shaker, "slide": slide, "relieve": relieve, "mariachi": mariachi}
    table = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "augments.gd")).read()
    for name, tier in re.findall(r'"id": "(\w+)", "tier": (\w+)', table): icon("aug_" + name, tier, pictures[name])
    icon("all_cook", "cook", pan)
    # The icon of the finished app: the flying hot dog, larger. Not a texture of the game, so it lives elsewhere.
    big = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0)); d = Brush(big, 1024 / 48)
    d.polygon([(8, 3), (40, 3), (45, 8), (45, 40), (40, 45), (8, 45), (3, 40), (3, 8)], fill=(250, 190, 60), outline=K, width=1)
    plane(d); big.save(os.path.join(OUT, "..", "icon.png"))


if __name__ == "__main__":
    with Pool(4) as pool:
        for job in [pool.apply_async(f) for f in (world, openings, signs, people, icons)]:
            job.get()
    print(len(os.listdir(OUT)), "files")
