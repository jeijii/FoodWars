"""Paints every texture in assets/textures. Needs numpy and pillow.

Run: python tools/make_textures.py
Everything is drawn small and crushed to a 48-colour palette, like a GoldSrc WAD.
In "alpha" textures: below 0.25 is cut out, 0.25-0.75 is a pane that lights up at night.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)
S = 128


def rng(seed):
    return np.random.default_rng(seed)


def noise(seed, scale=8, octaves=4, w=S, h=S):
    """Tileable value noise in 0..1."""
    r = rng(seed)
    out, amp, total = np.zeros((h, w)), 1.0, 0.0
    for o in range(octaves):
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


def grit(img, seed, amount=0.12, scale=8):
    n = noise(seed, scale, 4, img.shape[1], img.shape[0])
    fine = rng(seed + 1).random(img.shape[:2])
    return shade(img, 1 + (n - 0.5) * 2 * amount * 1.4 + (fine - 0.5) * amount)


def save(name, img, alpha=None, colors=48):
    im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"), "RGB")
    im = im.quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).convert("RGB")
    if alpha is not None:
        im.putalpha(Image.fromarray(np.clip(alpha * 255, 0, 255).astype("uint8"), "L"))
    im.save(os.path.join(OUT, name + ".png"))


def bricks(bw, bh, mortar, seed, base, spread, w=S, h=S):
    y, x = np.mgrid[0:h, 0:w]
    row = y // bh
    sx = (x + (row % 2) * bw // 2) % w
    col = sx // bw
    tone = rng(seed).random((h // bh + 1, w // bw + 1))[row, col]
    img = solid(base, w, h) * (1 + (tone[..., None] - 0.5) * spread)
    ex, ey = sx % bw, y % bh
    img[(ey == mortar) | (ex == mortar)] *= 1.18
    img[(ey == bh - 1) | (ex == bw - 1)] *= 0.75
    gap = (ex < mortar) | (ey < mortar)
    return img, gap


# --- World surfaces ------------------------------------------------------

def world():
    img, gap = bricks(32, 16, 2, 1, (150, 84, 62), 0.45)
    img[gap] = (120, 108, 94)
    brick = grit(img, 2, 0.16)
    save("brick", brick)

    img, gap = bricks(64, 32, 2, 3, (172, 150, 116), 0.22)
    img[gap] = (104, 88, 68)
    save("stone", grit(img, 4, 0.16))

    # Cobbles: tileable Voronoi cells, dark in the gaps and lit from the top left.
    r = rng(5)
    cells = 9
    pts = np.array([((i + 0.5 + r.uniform(-.32, .32)) * S / cells, (j + 0.5 + r.uniform(-.32, .32)) * S / cells)
                    for i in range(cells) for j in range(cells)])
    y, x = np.mgrid[0:S, 0:S]
    dx = np.abs(x[..., None] - pts[:, 0]); dx = np.minimum(dx, S - dx)
    dy = np.abs(y[..., None] - pts[:, 1]); dy = np.minimum(dy, S - dy)
    d = np.sqrt(dx ** 2 + dy ** 2)
    order = np.sort(d, axis=2)
    edge, which = order[..., 1] - order[..., 0], d.argmin(axis=2)
    img = solid((146, 130, 108)) * (0.82 + 0.36 * r.random(len(pts))[which])[..., None]
    img = shade(img, 0.8 + np.clip(edge / 9, 0, 1) * 0.3)
    img[edge < 1.7] = (76, 66, 54)
    save("cobble", grit(img, 6, 0.14))

    dirt = grit(solid((158, 130, 92)), 7, 0.2, 6)
    r = rng(8)
    for _ in range(60):
        px, py = r.integers(0, S, 2)
        dirt[py, px] *= 0.65
        dirt[(py - 1) % S, px] *= 1.25
    save("dirt", dirt)

    img, gap = bricks(32, 32, 1, 9, (164, 150, 128), 0.14)
    img[gap] = (96, 84, 70)
    crack = np.abs(noise(10, 5, 4) - 0.5) < 0.007
    img[crack] *= 0.6
    save("paving", grit(img, 11, 0.13))

    road = grit(solid((92, 90, 88)), 90, 0.16, 6)
    r = rng(91)
    road[r.random((S, S)) > 0.93] *= 1.3
    road[np.abs(noise(92, 4, 4) - 0.5) < 0.006] *= 0.55
    save("asphalt", mix(road, solid((70, 66, 64)), (noise(93, 3, 3) - 0.62) * 6))
    save("grass", grit(mix(solid((104, 122, 58)), solid((142, 128, 76)), (noise(94, 5, 4) - 0.45) * 4), 95, 0.24, 24))
    slab, gap = bricks(64, 32, 2, 96, (176, 168, 152), 0.1)
    slab[gap] = (112, 104, 92)
    save("sidewalk", grit(slab, 97, 0.12))

    # Plaster is near white so buildings can tint it; one version has fallen off the brick.
    plaster = grit(solid((226, 218, 204)), 12, 0.1, 5)
    streak = noise(13, 32, 1)[0][None, :] * np.linspace(1, 0.2, S)[:, None]
    plaster = shade(plaster, 1 - np.clip(streak - 0.55, 0, 1) * 0.55)
    save("plaster", plaster)
    hole = noise(14, 3, 4)
    peeled = mix(plaster, brick * 1.05, (hole > 0.6).astype(float))
    peeled[(hole > 0.585) & (hole <= 0.6)] = (120, 108, 94)
    save("plaster_peeled", peeled)

    y, x = np.mgrid[0:S, 0:S]
    grain = np.sin(x * 0.9 + noise(15, 4, 3) * 26) * 0.07
    tone = rng(16).uniform(0.82, 1.12, 8)[x // 16]
    wood = shade(solid((172, 124, 78)), tone + grain)
    wood[x % 16 == 0] *= 0.5
    wood[x % 16 == 1] *= 1.15
    for i in range(8):
        for ny in (6, 120):
            wood[ny:ny + 2, i * 16 + 7:i * 16 + 9] = (62, 54, 48)
    save("wood", grit(wood, 17, 0.1))

    crate = np.rot90(wood).copy()
    for a, b in ((0, 14), (114, 128)):
        crate[a:b] = wood[a:b] * 0.86
        crate[:, a:b] = np.rot90(wood)[:, a:b] * 0.86
    diag = np.abs(x - y) < 9
    diag &= (x > 13) & (x < 114) & (y > 13) & (y < 114)
    crate[diag] = (wood * 0.95)[diag]
    border = (np.abs(x - y) == 9) & (x > 13) & (x < 114) & (y > 13) & (y < 114)
    crate[border] *= 0.45
    for a in (13, 114):
        crate[a, 13:115] *= 0.45
        crate[13:115, a] *= 0.45
    save("crate", grit(crate, 18, 0.1))

    wave = 0.82 + 0.2 * np.sin(x * 2 * np.pi / 16)
    metal = shade(solid((168, 172, 176)), wave)
    rust = noise(19, 4, 4) + np.linspace(-0.12, 0.12, S)[:, None]
    save("corrugated", grit(mix(metal, shade(solid((132, 78, 44)), wave), (rust - 0.56) * 7), 20, 0.1))
    plate = grit(solid((186, 188, 190)), 21, 0.09, 6)
    r = rng(22)
    for _ in range(26):
        px, py, ln = r.integers(0, S), r.integers(0, S), r.integers(6, 34)
        plate[py, px:px + ln] *= 1.16
    save("metal", mix(plate, solid((128, 80, 50)), (noise(23, 5, 4) - 0.66) * 6))

    tile_y, tile_x = y % 16, (x + (y // 16 % 2) * 8) % 16
    roof = shade(solid((176, 92, 60)), 0.62 + 0.45 * np.sin((tile_x + 0.5) / 16 * np.pi) - (tile_y > 13) * 0.3)
    save("roof", grit(roof, 24, 0.16))

    stripes = np.where(((x // 16) % 2 == 0)[..., None], np.array((236, 228, 208)), np.array((150, 150, 150)))
    folds = 0.94 + 0.06 * np.sin(x * 2 * np.pi / 16)
    save("stripes", grit(shade(stripes.astype(float), folds), 25, 0.07))
    weave = shade(solid((214, 208, 198)), 0.93 + 0.08 * ((x + y) % 4 < 2))
    save("cloth", grit(weave, 26, 0.08))
    save("grain", grit(solid((226, 226, 226)), 27, 0.08))
    save("rubber", grit(solid((44, 42, 42)), 28, 0.2))

    rug = solid((142, 36, 36))
    for inset, color in ((6, (212, 172, 92)), (11, (36, 52, 88)), (22, (212, 172, 92)), (25, (142, 36, 36))):
        rug[inset:S - inset, inset:S - inset] = color
    dia = (np.abs((x % 26) - 13) + np.abs((y % 26) - 13))
    inner = (x > 26) & (x < 102) & (y > 26) & (y < 102)
    rug[inner & (dia < 9)] = (212, 172, 92)
    rug[inner & (dia < 6)] = (36, 52, 88)
    save("rug", grit(rug, 29, 0.16))

    save("water", mix(solid((58, 112, 122)), solid((156, 200, 196)), (np.abs(noise(30, 6, 3) - 0.5) < 0.025).astype(float)))

    trash = grit(solid((70, 64, 56)), 31, 0.3)
    im = Image.fromarray(np.clip(trash, 0, 255).astype("uint8"))
    dr = ImageDraw.Draw(im)
    r = rng(32)
    for _ in range(90):
        px, py, a, b = *r.integers(-4, S, 2), *r.integers(5, 17, 2)
        c = [(210, 204, 188), (168, 44, 36), (58, 92, 52), (194, 154, 56), (58, 74, 108), (122, 84, 50), (34, 34, 36)][r.integers(0, 7)]
        dr.polygon([(px, py), (px + a, py + r.integers(-4, 4)), (px + a, py + b), (px + 2, py + b)], fill=tuple(int(v * r.uniform(.7, 1)) for v in c))
    save("trash", np.array(im, float))

    leaf = grit(solid((92, 122, 52)), 33, 0.35, 16)
    lx = np.abs(x - 64) / 64
    alpha = (lx < 0.25 + 0.7 * np.sin(np.clip(y / S, 0, 1) * np.pi) * (0.55 + 0.45 * ((y + (np.abs(x - 64) // 2)) % 12 > 4))).astype(float)
    leaf[np.abs(x - 64) < 3] = (142, 148, 78)
    save("leaf", leaf, alpha)

    # Hot coals and grill bars.
    coal = mix(solid((40, 30, 28)), solid((255, 120, 30)), (noise(34, 12, 3) - 0.48) * 5)
    save("coals", coal)
    save("food", grit(solid((232, 226, 214)), 35, 0.22, 16))
    broth = mix(solid((226, 226, 226)), solid((255, 255, 255)), (noise(36, 10, 2) > 0.62).astype(float))
    save("broth", broth)
    # Low soft puff for smoke, gas and splashes.
    yy, xx = np.mgrid[0:32, 0:32]
    rad = np.sqrt((xx - 15.5) ** 2 + (yy - 15.5) ** 2) / 16
    puff = np.clip(1.15 - rad + (noise(37, 5, 3, 32, 32) - 0.5) * 0.9, 0, 1)
    save("puff", solid((255, 255, 255), 32, 32), np.where(puff > 0.35, puff, 0))
    # Splats: a ragged pool with flung droplets, and one that has run down a wall.
    for i in range(4):
        r = rng(200 + i)
        im = Image.new("L", (64, 64), 0); d = ImageDraw.Draw(im)
        core = 10 if i < 3 else 8
        for _ in range(9):
            a, q, s = r.uniform(0, 6.28), r.uniform(0, core), r.uniform(5, 10)
            px, py = 32 + np.cos(a) * q, (32 if i < 3 else 20) + np.sin(a) * q; d.ellipse((px - s, py - s, px + s, py + s), fill=255)
        for _ in range(16 if i < 3 else 5):
            a, q, s = r.uniform(0, 6.28), r.uniform(15, 29), r.uniform(.8, 2.8)
            px, py = 32 + np.cos(a) * q, (32 if i < 3 else 22) + np.sin(a) * q * (1 if i < 3 else .6); d.ellipse((px - s, py - s, px + s, py + s), fill=255)
            if r.random() < .5: d.line((32 + np.cos(a) * 10, (32 if i < 3 else 20) + np.sin(a) * 10, px, py), fill=255, width=2)
        if i == 3:
            for _ in range(8):
                px, ln = r.integers(16, 48), r.integers(12, 40); d.line((px, 22, px, 22 + ln), fill=255, width=int(r.integers(1, 4))); d.ellipse((px - 2, 20 + ln, px + 2, 25 + ln), fill=255)
        mask = np.array(im, float) / 255
        yy2, xx2 = np.mgrid[0:64, 0:64]
        n = noise(210 + i, 8, 3, 64, 64)
        gloss = (np.roll(mask, 1, 0) - mask < -.5) | (n > .66)
        save("splat%d" % i, solid((255, 255, 255), 64, 64) * (0.62 + 0.3 * n + 0.25 * gloss)[..., None], (mask > .5).astype(float))
    blob = np.clip(1 - rad, 0, 1) ** 0.8
    save("blob", solid((0, 0, 0), 32, 32), blob * 0.75)


# --- Openings and signs --------------------------------------------------

def font(size, name="Impact"):
    for path in ("/System/Library/Fonts/Supplemental/%s.ttf" % name, "C:/Windows/Fonts/%s.ttf" % name.lower(), "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


def canvas(w, h, color):
    im = Image.new("RGB", (w, h), color)
    return im, ImageDraw.Draw(im)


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
        a = Image.new("L", (128, 128), 255); da = ImageDraw.Draw(a)
        for x0 in (37, 66):
            for y0 in (9, 45, 81):
                d.rectangle((x0, y0, x0 + 24, y0 + 30), fill=(40, 48, 56))
                d.polygon([(x0, y0 + 30), (x0, y0 + 14), (x0 + 14, y0), (x0 + 22, y0)], fill=(66, 80, 90))
                da.rectangle((x0, y0, x0 + 24, y0 + 30), fill=128)
        save(name, grit(np.array(im, float), 40, 0.1), np.array(a) / 255.0)

    for name, base in (("door_wood", (112, 72, 42)), ("door_green", (54, 88, 72))):
        im, d = canvas(64, 128, (150, 134, 108))
        d.rectangle((5, 5, 58, 127), fill=tuple(int(c * .5) for c in base)); d.rectangle((7, 7, 56, 127), fill=base)
        for box in ((12, 14, 29, 56), (34, 14, 51, 56), (12, 66, 29, 118), (34, 66, 51, 118)):
            d.rectangle(box, fill=tuple(int(c * .72) for c in base)); d.line((box[0], box[3], box[2], box[3]), fill=tuple(min(255, int(c * 1.4)) for c in base))
        d.ellipse((48, 60, 53, 65), fill=(206, 172, 82))
        save(name, grit(np.array(im, float), 41, 0.14))

    im, d = canvas(128, 128, (120, 126, 128))
    for y0 in range(0, 128, 8):
        d.rectangle((0, y0, 127, y0 + 1), fill=(70, 74, 76)); d.line((0, y0 + 3, 127, y0 + 3), fill=(160, 166, 168))
    fnt = font(30)
    d.text((16, 40), "WAR", font=fnt, fill=(168, 52, 48)); d.text((58, 66), "n FOOD", font=font(18), fill=(48, 78, 126))
    d.rectangle((54, 116, 74, 121), fill=(40, 40, 42))
    save("shutter", grit(np.array(im, float), 42, 0.14))

    # Shop front: big lit pane over a tiled skirt.
    im, d = canvas(128, 128, (92, 66, 44))
    a = Image.new("L", (128, 128), 255); da = ImageDraw.Draw(a)
    for x0 in (6, 68):
        d.rectangle((x0, 8, x0 + 54, 84), fill=(52, 62, 66)); da.rectangle((x0, 8, x0 + 54, 84), fill=128)
        d.polygon([(x0, 60), (x0 + 40, 8), (x0 + 52, 8), (x0, 76)], fill=(78, 94, 98))
        for i in range(4):
            c = [(178, 72, 44), (194, 158, 66), (94, 122, 68), (198, 190, 168)][(i + x0) % 4]
            d.rectangle((x0 + 4 + i * 12, 66 - i % 2 * 7, x0 + 12 + i * 12, 84), fill=c); da.rectangle((x0 + 4 + i * 12, 66 - i % 2 * 7, x0 + 12 + i * 12, 84), fill=150)
    for ty in range(92, 128, 12):
        for tx in range(0, 128, 12):
            d.rectangle((tx, ty, tx + 10, ty + 10), fill=(62, 104, 110) if (tx + ty) // 12 % 2 else (188, 180, 158))
    save("shopfront", grit(np.array(im, float), 43, 0.1), np.array(a) / 255.0)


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
        save(name, grit(np.array(im, float), 44, 0.13))
    sign("sign_hotdog", "FRANK'S HOT DOGS", (178, 34, 28), (250, 214, 92), (240, 226, 196), sub="100% BEEF (PROBABLY)")
    sign("sign_noodle", "SLAPPY NOODLES", (34, 92, 74), (246, 232, 196), (214, 168, 70), sub="FRESH-ISH BROTH DAILY")
    sign("sign_naan", "NAAN STOP CURRY", (214, 124, 28), (74, 28, 22), (90, 34, 26), sub="ONE NAAN, NO QUESTIONS")
    sign("sign_drink", "FIZZ KID COLD DRINKS", (30, 74, 148), (244, 244, 236), (232, 86, 60), sub="PRE-ENJOYED SODA")
    sign("sign_closed", "CLOSED BY HEALTH DEPT", (232, 226, 206), (176, 28, 28), (176, 28, 28))
    sign("sign_scraps", "TRASH", (52, 82, 54), (220, 220, 200), (30, 50, 34), 128, 32, 24)
    sign("sign_truck", "PREMIUM FOODS", (236, 232, 220), (28, 92, 54), (28, 92, 54), sub="DO NOT ROB")
    for i, (t, bg, fg) in enumerate((("CAFE", (92, 44, 34), (236, 214, 164)), ("BAZAAR", (38, 66, 84), (238, 206, 118)), ("HOTEL", (128, 40, 42), (240, 230, 206)),
                                     ("BUTCHER", (212, 202, 180), (150, 30, 26)), ("TEA HOUSE", (54, 78, 50), (236, 222, 176)), ("CHEMIST", (228, 226, 214), (32, 112, 72)))):
        sign("sign_shop%d" % i, t, bg, fg, fg, 128, 32, 24)
    for i, (big, small, bg, fg) in enumerate((("VOTE", "FOR LUNCH", (178, 54, 40), (244, 226, 180)), ("LOST", "MY APPETITE", (226, 214, 182), (44, 40, 40)),
                                             ("EAT", "AT YOUR OWN RISK", (44, 78, 98), (240, 202, 96)), ("WANTED", "FOOD CRITIC", (204, 176, 122), (74, 40, 24)))):
        im, d = canvas(64, 96, bg)
        d.rectangle((3, 3, 60, 92), outline=fg)
        d.text((32, 20), big, font=font(22 if len(big) < 5 else 17), fill=fg, anchor="mm")
        d.ellipse((18, 34, 46, 62), fill=fg); d.ellipse((24, 42, 29, 48), fill=bg); d.ellipse((35, 42, 40, 48), fill=bg); d.arc((24, 48, 40, 60), 200, 340, fill=bg, width=2)
        d.text((32, 78), small, font=font(9), fill=fg, anchor="mm")
        save("poster%d" % i, grit(np.array(im, float), 50 + i, 0.18))


# --- People --------------------------------------------------------------
# Heads and torsos are wrapped around: the front is the middle of the picture.

SKINS = {"pale": (232, 190, 158), "tan": (206, 154, 112), "olive": (186, 140, 98), "brown": (142, 96, 64), "dark": (98, 66, 46), "dead": (134, 158, 112)}


def head(name, skin, hair, style="short", brows=None, stache=False, beard=False, age=False, dead=False):
    skin, w, h = np.array(SKINS[skin], float), 128, 96
    im = Image.fromarray(np.clip(grit(solid(skin, w, h), 60, 0.08), 0, 255).astype("uint8")); d = ImageDraw.Draw(im)
    def tone(k): return tuple(int(min(255, c * k)) for c in skin)
    cx = 64
    # Cheeks, sockets, nose, mouth; painted light like a GoldSrc skin.
    d.ellipse((cx - 23, 40, cx - 5, 56), fill=tone(.84)); d.ellipse((cx + 5, 40, cx + 23, 56), fill=tone(.84))
    d.ellipse((cx - 22, 57, cx - 9, 69), fill=tone(1.06)); d.ellipse((cx + 9, 57, cx + 22, 69), fill=tone(1.06))
    for sx in (-1, 1):
        ex = cx + sx * 13
        d.ellipse((ex - 6, 45, ex + 6, 53), fill=(236, 232, 222) if not dead else (214, 214, 150)); d.line((ex - 6, 46, ex + 6, 46), fill=tone(.45), width=2)
        d.ellipse((ex - 3, 45, ex + 2, 52), fill=(48, 34, 26) if not dead else (190, 40, 30)); d.point((ex - 1, 47), fill=(255, 255, 255))
        d.line((ex - 7, 39 + (sx > 0) * 1, ex + 7, 39 + (sx < 0) * 1), fill=tuple(brows or hair), width=3)
    d.polygon([(cx - 3, 46), (cx + 3, 46), (cx + 6, 61), (cx - 6, 61)], fill=tone(1.08)); d.line((cx - 6, 62, cx + 6, 62), fill=tone(.6), width=2); d.line((cx + 4, 48, cx + 6, 61), fill=tone(.78))
    d.line((cx - 9, 72, cx + 9, 72), fill=tone(.42), width=2); d.line((cx - 7, 75, cx + 7, 75), fill=tuple(int(v) for v in np.array(tone(.95)) * (1.05, .75, .75)), width=2); d.line((cx - 5, 80, cx + 5, 80), fill=tone(.8))
    if age:
        for yy in (30, 34): d.line((cx - 14, yy, cx + 14, yy), fill=tone(.8))
        d.line((cx - 13, 62, cx - 16, 74), fill=tone(.72)); d.line((cx + 13, 62, cx + 16, 74), fill=tone(.72))
    hc = tuple(hair); hl = tuple(min(255, int(c * 1.5 + 8)) for c in hair)
    if beard:
        d.polygon([(cx - 33, 58), (cx - 22, 68), (cx + 22, 68), (cx + 33, 58), (cx + 30, 95), (cx - 30, 95)], fill=hc); d.line((cx - 7, 74, cx + 7, 74), fill=(116, 60, 50), width=3)
    if stache:
        d.polygon([(cx - 15, 72), (cx - 10, 65), (cx, 64), (cx + 10, 65), (cx + 15, 72), (cx + 8, 70), (cx - 8, 70)], fill=hc)
    if style != "bald":
        hl_y = {"short": 26, "long": 26, "buzz": 24}[style]
        d.rectangle((0, 0, w, hl_y - 6), fill=hc)
        d.polygon([(28, 0), (100, 0), (98, hl_y), (84, hl_y - 5), (66, hl_y - 1), (46, hl_y - 6), (30, hl_y)], fill=hc)
        low = 95 if style == "long" else 62
        d.rectangle((0, 0, 24, low), fill=hc); d.rectangle((104, 0, w, low), fill=hc)
        d.polygon([(24, 0), (34, 0), (31, 46), (24, 54)], fill=hc); d.polygon([(104, 0), (94, 0), (97, 46), (104, 54)], fill=hc)
        r = rng(len(name))
        for _ in range(70):
            px, py = r.integers(0, w), r.integers(0, 58)
            if im.getpixel((px, py)) == hc: d.line((px, py, px + r.integers(-1, 2), py + 6), fill=hl)
    for ex in (30, 98):  # ears
        d.ellipse((ex - 4, 46, ex + 4, 60), fill=tone(.92)); d.arc((ex - 3, 48, ex + 3, 58), 0, 360, fill=tone(.6))
    save("head_" + name, grit(np.array(im, float), 61, 0.07))


def torso(name, base, kind="tee", accent=(240, 236, 224), dirt=0.0):
    w, h = 128, 128
    x = np.arange(w)[None, :] * np.ones((h, 1)); y = np.arange(h)[:, None] * np.ones((1, w))
    img = solid(base, w, h)
    if kind == "stripes": img[(y.astype(int) // 9) % 2 == 0] = accent
    if kind == "plaid":
        img[(x.astype(int) % 21) < 5] *= 0.7; img[(y.astype(int) % 21) < 5] *= 0.7; img[(x.astype(int) % 21) == 12] = accent
    folds = 0.9 + 0.14 * np.sin(x * 0.2 + noise(70, 4, 3) * 9 + y * 0.05) * (y / h)
    im = Image.fromarray(np.clip(shade(img, folds), 0, 255).astype("uint8")); d = ImageDraw.Draw(im)
    dk = tuple(int(c * .55) for c in base)
    if kind in ("shirt", "plaid"):
        d.polygon([(52, 0), (76, 0), (64, 18)], fill=(206, 160, 128)); d.line((64, 16, 64, 127), fill=dk, width=2)
        for by in range(26, 124, 18): d.ellipse((60, by, 63, by + 3), fill=(238, 234, 220))
        d.polygon([(50, 0), (56, 0), (64, 18), (58, 20)], fill=tuple(min(255, int(c * 1.2)) for c in base)); d.polygon([(78, 0), (72, 0), (64, 18), (70, 20)], fill=tuple(min(255, int(c * 1.2)) for c in base))
    if kind == "suit":
        d.polygon([(48, 0), (80, 0), (64, 62)], fill=(232, 230, 222)); d.polygon([(61, 6), (67, 6), (69, 48), (64, 56), (59, 48)], fill=accent)
        d.line((48, 0, 64, 62), fill=dk, width=3); d.line((80, 0, 64, 62), fill=dk, width=3); d.line((64, 62, 64, 127), fill=dk, width=2); d.rectangle((78, 34, 90, 37), fill=(232, 230, 222))
    if kind == "tank":
        d.polygon([(44, 0), (84, 0), (74, 30), (54, 30)], fill=(222, 178, 144)); d.text((64, 66), "FIZZ", font=font(18), fill=accent, anchor="mm")
    if kind == "apron":
        d.polygon([(46, 14), (82, 14), (90, 44), (96, 127), (32, 127), (38, 44)], fill=accent)
        d.line((46, 14, 42, 0), fill=accent, width=3); d.line((82, 14, 86, 0), fill=accent, width=3); d.rectangle((50, 78, 78, 102), outline=tuple(int(c * .7) for c in accent))
        d.rectangle((0, 62, 34, 66), fill=accent); d.rectangle((94, 62, 128, 66), fill=accent)
    if kind == "hivis":
        d.rectangle((0, 50, 127, 60), fill=(226, 226, 214)); d.rectangle((0, 90, 127, 100), fill=(226, 226, 214))
    if kind == "bomb":
        d.rectangle((40, 0, 88, 127), outline=dk, width=2); d.line((64, 0, 64, 127), fill=dk, width=2)
        for by in (26, 58, 90): d.ellipse((54, by, 60, by + 6), fill=(206, 176, 96)); d.ellipse((68, by, 74, by + 6), fill=(206, 176, 96))
    out = np.array(im, float)
    if dirt: out = mix(out, solid((116, 70, 28), w, h), (noise(int(dirt * 100), 6, 4, w, h) - (0.68 - dirt * 0.12)) * 8 * (x > 34) * (x < 94))
    d2 = np.clip((y - 116) / 12, 0, 1); out = shade(out, 1 - d2 * 0.35)
    save("torso_" + name, grit(out, 71, 0.08))


def people():
    head("frank", "pale", (112, 62, 30), "bald", stache=True, age=True)
    head("noodle", "tan", (26, 22, 22), "short")
    head("naan", "brown", (24, 18, 16), "short", stache=True)
    head("fizz", "olive", (186, 142, 62), "buzz")
    head("a", "pale", (92, 60, 34), "short")
    head("b", "dark", (22, 18, 18), "buzz")
    head("c", "tan", (58, 36, 24), "long")
    head("d", "pale", (164, 158, 150), "short", age=True, stache=True)
    head("e", "brown", (30, 22, 20), "long")
    head("f", "olive", (40, 28, 22), "short", beard=True)
    head("g", "pale", (166, 82, 34), "long")
    head("inspector", "pale", (64, 58, 54), "short", age=True)
    head("bomber", "pale", (30, 26, 28), "short", beard=True)
    head("zombie", "dead", (54, 50, 36), "short", dead=True)
    torso("frank", (196, 44, 36), "apron", (236, 230, 214), 0.35)
    torso("noodle", (232, 228, 216), "apron", (44, 104, 84), 0.2)
    torso("naan", (70, 92, 138), "apron", (222, 146, 48), 0.5)
    torso("fizz", (44, 96, 178), "tank", (246, 236, 210))
    torso("a", (92, 118, 146), "shirt"); torso("b", (176, 64, 50), "tee"); torso("c", (72, 86, 120), "stripes", (222, 216, 200))
    torso("d", (138, 126, 96), "plaid", (196, 70, 50)); torso("e", (206, 172, 84), "tee"); torso("f", (86, 110, 74), "shirt"); torso("g", (150, 92, 132), "tee")
    torso("h", (226, 130, 42), "hivis")
    torso("inspector", (62, 64, 74), "suit", (158, 32, 36)); torso("bomber", (52, 46, 44), "bomb")
    torso("zombie", (104, 112, 82), "tee", dirt=0.8)
    for name, c in (("denim", (66, 84, 118)), ("khaki", (150, 128, 90)), ("black", (54, 52, 56)), ("brown", (98, 72, 50))):
        x = np.arange(64)[None, :] * np.ones((128, 1))
        img = shade(solid(c, 64, 128), 0.88 + 0.16 * np.sin(x * 0.35 + noise(80, 4, 3, 64, 128) * 8)); img[:, 31:33] *= 0.75; img[118:124] *= 0.8
        save("pants_" + name, grit(img, 81, 0.12))
    save("skin", grit(solid((236, 232, 228), 64, 64), 82, 0.07))


# --- Icons ---------------------------------------------------------------

def icons():
    def icon(name, draw, bubble=True):
        im = Image.new("RGBA", (48, 48), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
        if bubble: d.ellipse((1, 1, 46, 46), fill=(250, 246, 232, 255), outline=(30, 26, 24, 255), width=2)
        draw(d); im.save(os.path.join(OUT, "icon_%s.png" % name))
    K = (30, 26, 24)
    def bottle(c): return lambda d: (d.polygon([(18, 18), (30, 18), (33, 40), (15, 40)], fill=c, outline=K), d.polygon([(21, 18), (24, 7), (27, 18)], fill=c, outline=K), d.rectangle((17, 26, 31, 33), fill=(250, 246, 232)))
    icon("ketchup", bottle((206, 34, 28))); icon("mustard", bottle((240, 190, 30)))
    icon("scallion", lambda d: [d.line((15 + i * 6, 38, 21 + i * 6, 11), fill=(58, 148, 54), width=4) or d.line((15 + i * 6, 38, 16 + i * 6, 32), fill=(238, 240, 220), width=4) for i in range(3)])
    icon("egg", lambda d: (d.ellipse((9, 12, 39, 37), fill=(255, 255, 255), outline=K), d.ellipse((17, 17, 31, 31), fill=(246, 164, 30))))
    icon("curry", lambda d: (d.pieslice((8, 10, 40, 42), 0, 180, fill=(120, 74, 44), outline=K), d.ellipse((8, 20, 40, 32), fill=(224, 134, 26), outline=K)))
    icon("chutney", lambda d: (d.pieslice((8, 10, 40, 42), 0, 180, fill=(196, 190, 176), outline=K), d.ellipse((8, 20, 40, 32), fill=(86, 156, 58), outline=K)))
    icon("ice", lambda d: (d.rectangle((10, 18, 25, 34), fill=(176, 220, 244), outline=K), d.rectangle((23, 12, 37, 26), fill=(206, 236, 252), outline=K)))
    icon("lemon", lambda d: (d.ellipse((10, 10, 38, 38), fill=(246, 212, 40), outline=K), d.ellipse((14, 14, 34, 34), fill=(252, 238, 140)), [d.line((24, 24, 24 + int(11 * np.cos(a)), 24 + int(11 * np.sin(a))), fill=(246, 212, 40), width=2) for a in np.arange(0, 6.28, 1.047)]))
    icon("plain", lambda d: (d.line((14, 24, 34, 24), fill=(120, 110, 100), width=4)))
    def face(c, mouth, brow=0): return lambda d: (d.ellipse((3, 3, 44, 44), fill=c, outline=K, width=2), d.ellipse((14, 16, 19, 23), fill=K), d.ellipse((29, 16, 34, 23), fill=K), brow and (d.line((11, 10, 20, 15), fill=K, width=3), d.line((37, 10, 28, 15), fill=K, width=3)), mouth(d))
    icon("happy", face((250, 206, 60), lambda d: d.chord((13, 20, 35, 38), 0, 180, fill=K)), False)
    icon("meh", face((236, 206, 130), lambda d: d.line((15, 32, 33, 32), fill=K, width=3)), False)
    icon("angry", face((226, 82, 48), lambda d: d.arc((14, 28, 34, 42), 200, 340, fill=K, width=3), 1), False)
    icon("sick", face((126, 178, 70), lambda d: (d.ellipse((17, 27, 31, 39), fill=(70, 100, 30), outline=K))), False)
    icon("scared", face((240, 226, 190), lambda d: d.ellipse((19, 27, 29, 40), fill=K)), False)
    icon("skull", lambda d: (d.ellipse((8, 5, 40, 34), fill=(240, 236, 224), outline=K, width=2), d.rectangle((16, 30, 32, 41), fill=(240, 236, 224), outline=K), d.ellipse((13, 15, 22, 25), fill=K), d.ellipse((26, 15, 35, 25), fill=K), d.line((21, 34, 21, 40), fill=K), d.line((27, 34, 27, 40), fill=K)), False)
    icon("fast", lambda d: d.polygon([(27, 6), (12, 26), (22, 26), (18, 42), (36, 20), (26, 20)], fill=(240, 120, 30), outline=K))
    icon("storage", lambda d: (d.rectangle((10, 14, 38, 37), fill=(178, 128, 76), outline=K), d.line((10, 14, 38, 37), fill=K, width=2), d.line((38, 14, 10, 37), fill=K, width=2)))
    icon("price", lambda d: (d.ellipse((8, 8, 40, 40), fill=(244, 196, 50), outline=K), d.text((24, 24), "$", font=font(26), fill=K, anchor="mm")))
    icon("pistol", lambda d: (d.rectangle((9, 15, 39, 23), fill=(70, 72, 78), outline=K), d.polygon([(13, 23), (22, 23), (19, 37), (10, 37)], fill=(98, 66, 42), outline=K)))
    icon("rocket", lambda d: (d.rectangle((6, 20, 34, 28), fill=(82, 96, 62), outline=K), d.polygon([(34, 16), (44, 24), (34, 32)], fill=(190, 60, 40), outline=K), d.rectangle((16, 28, 20, 37), fill=K)))
    icon("mine", lambda d: (d.ellipse((7, 18, 41, 36), fill=(82, 90, 60), outline=K, width=2), d.ellipse((18, 14, 30, 24), fill=(196, 44, 36), outline=K)))


if __name__ == "__main__":
    world(); openings(); signs(); people(); icons()
    print(len(os.listdir(OUT)), "files")
