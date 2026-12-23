"""Matières tuilables calculées en numpy : couleur (_c), relief + rugosité (_n : RG normale, B occlusion, A rugosité).
Usage : python textures.py nom[,nom] (sans argument : toutes)."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")
N = 2048
G = {}


def rng(s): return np.random.default_rng(s)
def noise(f, seed, oct=5, gain=.5, n=N):
    """Bruit fractal périodique, normalisé 0..1 ; f = nombre de cellules sur la tuile (ou couple y, x)."""
    fy, fx = f if isinstance(f, tuple) else (f, f)
    r = rng(seed); o = np.zeros((n, n), np.float32); a = 1.0
    for _ in range(oct):
        if max(fy, fx) > n // 2: break
        g = r.random((fy, fx)).astype(np.float32)
        yy = np.arange(n) / n * fy; xx = np.arange(n) / n * fx
        y0 = yy.astype(int); x0 = xx.astype(int); ty = yy - y0; tx = xx - x0; ty = ty * ty * (3 - 2 * ty); tx = tx * tx * (3 - 2 * tx)
        A = g[y0][:, x0]; B = g[y0][:, (x0 + 1) % fx]; C = g[(y0 + 1) % fy][:, x0]; D = g[(y0 + 1) % fy][:, (x0 + 1) % fx]
        o += a * ((A * (1 - tx) + B * tx) * (1 - ty)[:, None] + (C * (1 - tx) + D * tx) * ty[:, None]); a *= gain; fy *= 2; fx *= 2
    return (o - o.min()) / (o.max() - o.min())


def blur(a, s): return nd.gaussian_filter(a, s, mode="wrap")
def step(a, lo, hi): return np.clip((a - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((a - lo) / (hi - lo), 0, 1))
def mix(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]
def col(*c): return np.array(c, np.float32)


def cells(n, seed, jitter=1.0):
    """Voronoï périodique : (d1, d2, identifiant)."""
    from scipy.spatial import cKDTree
    r = rng(seed); g = int(round(n ** .5)); i, j = np.meshgrid(range(g), range(g), indexing="ij")
    p = (np.stack([i, j], -1).reshape(-1, 2) + .5 + (r.random((g * g, 2)) - .5) * jitter) / g
    t = cKDTree(p, boxsize=1.0); yx = np.stack(np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N, indexing="ij"), -1)
    d, k = t.query(yx.reshape(-1, 2) % 1.0, k=2, workers=-1)
    return d[:, 0].reshape(N, N) * g, d[:, 1].reshape(N, N) * g, k[:, 0].reshape(N, N)


def save(name, c, h, rough, metres, size=N, relief=1.0):
    """h en mètres : la normale est physiquement à l'échelle de la tuile (metres)."""
    os.makedirs(OUT, exist_ok=True)
    px = metres / N
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px) * relief; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px) * relief
    l = np.sqrt(dx * dx + dy * dy + 1); nx, ny = -dx / l, dy / l
    ao = np.clip(1 - np.maximum(blur(h, 12) - h, 0) / px * .10 - np.maximum(blur(h, 4) - h, 0) / px * .12, .25, 1)
    im = np.dstack([nx * .5 + .5, ny * .5 + .5, ao, np.clip(rough, .03, 1)])
    for a, s in ((np.clip(c, 0, 1), "_c"), (im, "_n")):
        i = Image.fromarray((a * 255 + .5).astype(np.uint8))
        if size != N: i = i.resize((size, size), Image.LANCZOS)
        i.save(os.path.join(OUT, name + s + ".png"))
    print("texture", name, flush=True)


def tex(f): G[f.__name__] = f; return f


@tex
def bitume():          # 6 m : granulats, fissures ramifiées, reprises, huile
    d1, d2, k = cells(160 ** 2, 1); r = rng(2).random(160 ** 2); st = np.clip(1 - d1 * 1.5, 0, 1); a = r[k]
    f = noise(300, 3, 3); m = noise(4, 4, 6); w1, w2, _ = cells(16, 5)
    dist = (noise(18, 6, 5) - .5) * .35
    crack = 1 - step(np.abs(w2 - w1 + dist * .8), .0, .022); crack *= step(noise(3, 7, 3), .66, .78)
    fine1, fine2, _ = cells(400, 8); al = (1 - step(fine2 - fine1 + (noise(60, 9, 3) - .5) * .25, 0, .07)) * step(noise(3, 10, 4), .66, .76)
    c = mix(np.broadcast_to(col(.150, .147, .142), (N, N, 3)), col(.31, .30, .285), st * step(a, .35, 1) * .75)
    c = c * (.72 + .55 * m)[..., None] * (.85 + .3 * f)[..., None]
    oil = step(noise(5, 11, 5), .70, .82); c = mix(c, col(.04, .04, .042), oil * .55); ck = np.maximum(crack, al * .8); c = mix(c, col(.025, .024, .023), ck * .85)
    h = st * .0022 * (.4 + a) + noise(8, 12, 4) * .004 - ck * .006
    save("bitume", c, h, .88 - .12 * st * a - .06 * oil + .05 * ck, 6.0)


def slabs(rows, cols, seed, gap, offset=True, wob=.0):
    """Appareil décalé : (distance au joint en m relatifs, identifiant, u, v)."""
    y = np.arange(N) / N * rows; x = np.arange(N) / N * cols; Y, X = np.meshgrid(y, x, indexing="ij")
    if wob: X = X + (noise(12, seed + 90, 4) - .5) * wob; Y = Y + (noise(12, seed + 91, 4) - .5) * wob
    ri = np.floor(Y).astype(int) % rows
    if offset: X = X + (ri % 2) * .5
    ci = np.floor(X).astype(int) % cols; fy = Y - np.floor(Y); fx = X - np.floor(X)
    return np.minimum(np.minimum(fx, 1 - fx) / cols, np.minimum(fy, 1 - fy) / rows), ri * cols + ci, fx, fy


@tex
def dalles():          # 3 m : dalles de granit et asphalte de trottoir, chewing-gums, mousse aux joints
    e, k, fx, fy = slabs(5, 3, 20, 0); n = 15; r = rng(21).random((n, 4))
    j = 1 - step(e * 3.0, .003, .009); grain = noise(420, 22, 2); big = noise(5, 23, 6)
    c = np.broadcast_to(col(.40, .385, .365), (N, N, 3)) * (.84 + .30 * r[k][..., :1]) * (.80 + .40 * grain)[..., None] * (.74 + .46 * big)[..., None]
    c = c * (1 + (r[k][..., 1:4] - .5) * .018)
    g1, _, gk = cells(900, 24); gum = (g1 < .16) * (rng(25).random(900)[gk] > .90); c = mix(c, col(.15, .145, .14), blur(gum.astype(np.float32), 1.5) * .7)
    moss = j * step(noise(6, 26, 4), .5, .7); c = mix(c, col(.10, .095, .085), j * .85); c = mix(c, col(.10, .13, .05), moss * .6)
    chip = step(noise(26, 27, 4), .70, .76) * (1 - step(e * 3.0, .01, .035)); c *= (1 - .25 * chip)[..., None]
    h = -j * .007 - chip * .004 + (r[k][..., 0] - .5) * .003 + grain * .0007 + big * .002
    save("dalles", c, h, .82 - .08 * grain + .1 * j, 3.0)


@tex
def paves():           # 2 m : pavés de granit bombés
    e, k, fx, fy = slabs(16, 12, 30, 0, wob=.10); r = rng(31).random((192, 4)); dome = np.clip(e * 2.0 / .045, 0, 1); dome = 1 - (1 - dome) ** 2.2
    g = noise(300, 32, 2); b = noise(6, 33, 5); j = 1 - step(e * 2.0, .003, .010)
    c = np.broadcast_to(col(.33, .315, .30), (N, N, 3)) * (.62 + .7 * r[k][..., :1]) * (.8 + .4 * g)[..., None] * (.8 + .35 * b)[..., None] * (1 + (r[k][..., 1:4] - .5) * .05)
    c = mix(c, col(.075, .07, .06), j * .9)
    save("paves", c, dome * .014 + g * .0008 + (r[k][..., 0] - .5) * .004, .62 + .25 * j + .1 * g, 2.0)


@tex
def pierre():          # 4 m : calcaire taillé, assises de 40 cm
    e, k, fx, fy = slabs(10, 5, 40, 0); r = rng(41).random((50, 4)); j = 1 - step(e * 4.0, .002, .008); bev = 1 - step(e * 4.0, .004, .020)
    f = noise(200, 42, 3); b = noise(4, 43, 7); pit = step(noise(150, 44, 2), .80, .88); bed = noise((90, 4), 45, 3)
    c = np.broadcast_to(col(.80, .785, .75), (N, N, 3)) * (.94 + .09 * r[k][..., :1]) * (.90 + .16 * f)[..., None] * (.80 + .32 * b)[..., None] * (.95 + .1 * bed)[..., None] * (1 + (r[k][..., 1:4] - .5) * .018)
    c = mix(c, col(.44, .41, .36), j * .65); c *= (1 - .22 * pit)[..., None]
    streak = step(noise((3, 60), 46, 4), .60, .85) * noise(3, 47, 3); c *= (1 - .20 * streak)[..., None]
    save("pierre", c, -bev * .004 - j * .006 - pit * .003 + f * .0012 + bed * .0010 + (r[k][..., 0] - .5) * .002, .86 + .06 * f, 4.0)


@tex
def enduit():          # 5 m : enduit taloché, faïençage, éclats laissant voir la brique
    f = noise(260, 50, 3); b = noise(3, 51, 7); t = noise((40, 24), 52, 4); w1, w2, _ = cells(64, 53)
    crack = (1 - step(np.abs(w2 - w1 + (noise(30, 54, 4) - .5) * .5), 0, .022)) * step(noise(4, 55, 3), .62, .72)
    chip = step(noise(5, 56, 6), .865, .88); e, k, _, _ = slabs(66, 22, 57, 0); br = rng(58).random(66 * 22)[k]; bj = 1 - step(e * 5.0, .004, .009)
    c = np.broadcast_to(col(.84, .82, .78), (N, N, 3)) * (.92 + .12 * f)[..., None] * (.74 + .38 * b)[..., None] * (.94 + .1 * t)[..., None]
    c = mix(c, col(.42, .38, .33), crack * .7); brick = mix(np.stack([.50 + .16 * br, .27 + .10 * br, .19 + .08 * br], -1), col(.52, .49, .44), bj); c = mix(c, brick * (.8 + .4 * f)[..., None], chip)
    streak = step(noise((2, 70), 59, 4), .58, .85) * noise(4, 60, 3); c *= (1 - .24 * streak)[..., None]
    save("enduit", c, f * .0016 + t * .004 - crack * .003 - chip * (.014 + bj * .006), .90 + .05 * f, 5.0)


@tex
def crepi():           # 2,5 m : enduit gratté propre des pavillons et des façades ravalées
    f = noise(200, 150, 3); g = noise(90, 151, 4); b = noise(4, 152, 5); streak = step(noise((2, 40), 153, 4), .62, .9)
    c = np.broadcast_to(col(.84, .82, .79), (N, N, 3)) * (.90 + .14 * f)[..., None] * (.93 + .12 * b)[..., None] * (1 - .07 * streak)[..., None]
    save("crepi", c, f * .0022 + g * .0016, .92 + .05 * f, 2.5, size=512)


@tex
def brique():          # 3 m : briques de parement
    e, k, _, _ = slabs(42, 13, 61, 0); r = rng(62).random((42 * 13, 4)); j = 1 - step(e * 3.0, .004, .009); f = noise(260, 63, 3); b = noise(4, 64, 6)
    c = np.stack([.40 + .20 * r[k][..., 0], .20 + .11 * r[k][..., 0], .145 + .08 * r[k][..., 1]], -1) * (.75 + .5 * f)[..., None]
    c = mix(c, np.broadcast_to(col(.48, .455, .42), (N, N, 3)) * (.8 + .3 * f)[..., None], j); c *= (.72 + .45 * b)[..., None]
    save("brique", c, -j * .008 + f * .002 + (r[k][..., 2] - .5) * .003, .86 + .08 * f, 3.0)


@tex
def beton():           # 5 m : béton banché, trous de banche, coulures
    f = noise(240, 70, 4); b = noise(3, 71, 7); e, k, fx, fy = slabs(4, 2, 72, 0, offset=False); j = 1 - step(e * 5.0, .003, .008)
    hole = np.zeros((N, N), np.float32)
    for u in (.2, .8):
        for v in (.25, .75): hole = np.maximum(hole, np.hypot((fx - u) * 2.5, (fy - v) * 1.25) < .022)
    pit = step(noise(120, 73, 2), .84, .9); st = step(noise((2, 64), 74, 5), .55, .85)
    c = np.broadcast_to(col(.56, .55, .53), (N, N, 3)) * (.88 + .18 * f)[..., None] * (.72 + .42 * b)[..., None] * (1 - .25 * st)[..., None]; c = mix(c, col(.2, .19, .18), np.maximum(j * .6, hole * .85))
    save("beton", c, -j * .005 - hole * .015 - pit * .004 + f * .001 + b * .003, .88 + .06 * f, 5.0)


@tex
def ardoise():         # 2 m
    e, k, fx, fy = slabs(14, 8, 80, 0); r = rng(81).random((112, 4)); f = noise((60, 200), 82, 3); b = noise(4, 83, 5); j = 1 - step(np.minimum(fx, 1 - fx) / 8 * 2, .001, .004)
    c = np.stack([.155 + .07 * r[k][..., 0], .165 + .07 * r[k][..., 0], .19 + .07 * r[k][..., 0]], -1) * (.75 + .5 * f)[..., None] * (.75 + .5 * b)[..., None]; edge = 1 - step(1 - fy, .0, .05); c *= (1 - .7 * np.maximum(edge, j))[..., None]
    lich = step(noise(9, 84, 6), .72, .80); c = mix(c, col(.34, .33, .20), lich * .5)
    save("ardoise", c, fy * .010 - j * .006 + f * .001 + r[k][..., 1] * .003, .52 + .25 * f + .2 * lich, 2.0)


@tex
def zinc():            # 3 m : bacs à joint debout
    x = np.arange(N) / N * 5; X = np.broadcast_to(x, (N, N)); fx = X - np.floor(X); d = np.minimum(fx, 1 - fx) * .6; rib = 1 - step(d, .010, .022); k = np.floor(X).astype(int); r = rng(90).random(5)
    b = noise(5, 91, 7); f = noise((8, 160), 92, 4); y = np.arange(N) / N * 2; seam = (1 - step(np.minimum(y % 1, 1 - y % 1) * 1.5, .002, .008))[:, None] * np.ones((1, N))
    c = np.stack([.43 + .05 * r[k], .455 + .05 * r[k], .48 + .05 * r[k]], -1) * (.68 + .5 * b)[..., None] * (.9 + .18 * f)[..., None]; c *= (1 - .3 * seam)[..., None]
    save("zinc", c, rib * .025 + seam * .003 + noise(12, 93, 2) * .006, .36 + .32 * b, 3.0, relief=.8)


@tex
def tuile():           # 2 m : tuiles canal
    y = np.arange(N) / N * 6; x = np.arange(N) / N * 10; Y, X = np.meshgrid(y, x, indexing="ij"); fy = Y - np.floor(Y); fx = X - np.floor(X); k = (np.floor(Y) * 10 + np.floor(X)).astype(int) % 60
    r = rng(95).random((60, 4)); cv = np.sin(fx * np.pi); f = noise(220, 96, 3); b = noise(5, 97, 6)
    c = np.stack([.50 + .16 * r[k][..., 0], .32 + .11 * r[k][..., 0], .22 + .07 * r[k][..., 0]], -1) * (.75 + .45 * f)[..., None] * (.70 + .5 * b)[..., None] * (.35 + .65 * np.sqrt(cv))[..., None]
    edge = 1 - step(1 - fy, 0, .06); c *= (1 - .6 * edge)[..., None]; lich = step(noise(12, 98, 6), .70, .78); c = mix(c, col(.42, .41, .30), lich * .55)
    save("tuile", c, cv * .055 + fy * .015 + f * .002, .85 + .1 * f, 2.0, relief=.7)


@tex
def herbe():           # 4 m
    f = noise((180, 260), 100, 4); b = noise(5, 101, 6); m = noise(60, 102, 3); d = step(noise(6, 103, 5), .68, .78)
    c = np.stack([.13 + .16 * f, .20 + .20 * f, .05 + .07 * f], -1) * (.6 + .7 * b)[..., None] * (.75 + .5 * m)[..., None]; c = mix(c, col(.26, .21, .13) * 1.0, d * .7)
    save("herbe", c, f * .02 + m * .02, .92 - .1 * f, 4.0, relief=.35)


@tex
def ecorce():          # 1 m : platane, plaques qui s'écaillent
    d1, d2, k = cells(100, 110, 1.0); w = (noise(10, 111, 5) - .5); p = step(noise((7, 10), 112, 6), .44, .47); q = step(noise((9, 12), 113, 6), .56, .585); f = noise((40, 160), 114, 4)
    c = mix(np.broadcast_to(col(.45, .425, .34), (N, N, 3)), col(.55, .525, .42), p); c = mix(c, col(.36, .34, .27), q) * (.72 + .5 * f)[..., None]
    save("ecorce", c, (1 - p) * .004 + q * .004 + f * .002, .9 - .1 * f, 1.0, size=1024)


@tex
def tissu():           # 0,5 m : armure sergé, plis fins ; couleur neutre teintée en jeu
    y, x = np.meshgrid(np.arange(N), np.arange(N), indexing="ij"); tw = (np.sin((x + y) * 2 * np.pi * 220 / N) * .5 + .5); yarn = noise((500, 90), 120, 2) * .5 + noise((90, 500), 121, 2) * .5; b = noise(5, 122, 6)
    v = (.66 + .20 * tw) * (.78 + .3 * yarn) * (.86 + .22 * b); save("tissu", np.repeat(v[..., None], 3, 2), tw * .0005 + yarn * .0004 + noise((6, 3), 123, 5) * .010, .88 + .08 * tw, .5, size=1024)


@tex
def cuir():            # 0,5 m
    d1, d2, k = cells(110 ** 2, 130); cr = 1 - step(d2 - d1, .0, .25); b = noise(6, 131, 6); fold = noise((9, 4), 132, 5)
    v = (.80 - .30 * cr) * (.75 + .4 * b); save("cuir", np.repeat(v[..., None], 3, 2), -cr * .0005 + fold * .010, .42 + .22 * b + .2 * cr, .5, size=1024)


@tex
def peau():            # 0,25 m : pores et marbrures
    d1, d2, k = cells(140 ** 2, 140); pore = np.clip(1 - d1 * 3, 0, 1); b = noise(6, 141, 6); r = noise(14, 142, 4)
    c = np.stack([.92 + .10 * b, .88 + .12 * b - .07 * r, .86 + .12 * b - .08 * r], -1) * (1 - .10 * pore)[..., None]; save("peau", c, -pore * .00012 + b * .0003, .46 + .16 * b + .1 * pore, .25, size=1024)


@tex
def feuilles():        # planche de rameaux de platane, fond transparent
    S = 1024; im = Image.new("RGBA", (S * 2, S * 2), (60, 80, 28, 0)); r = rng(150)
    def leaf(d, cx, cy, s, a, base):
        pts = []
        lob = [(0, 1.0), (.18, .52), (.34, .82), (.46, .42), (.66, .62), (.74, .22), (.94, .12)]
        prof = [(t, l) for t, l in lob] ; prof = prof + [(2 - t, l) for t, l in prof[::-1]]
        for t, l in prof:
            an = a + t * np.pi; pts.append((cx + np.sin(an) * l * s, cy - np.cos(an) * l * s))
        g = tuple(int(np.clip(v * base, 0, 255)) for v in (92, 116, 40)); d.polygon(pts, fill=g + (255,)); dk = tuple(int(v * 1.35) for v in g)
        for t in (0, .34, -.34, .66, -.66):
            an = a + t * np.pi; d.line([(cx, cy), (cx + np.sin(an) * s * .7, cy - np.cos(an) * s * .7)], fill=dk + (255,), width=max(2, int(s * .03)))
    for q in range(4):
        t = Image.new("RGBA", (S, S), (60, 80, 28, 0)); d = ImageDraw.Draw(t); c = S / 2
        for i in range(7):
            an = r.uniform(-1.2, 1.2) + (np.pi if i > 4 else 0) * 0; L = r.uniform(.3, .44) * S; x, y = c + np.sin(an) * L, S * .97 - np.cos(an) * L * 1.9; d.line([(c, S), ((c + x) / 2 + r.uniform(-30, 30), (S + y) / 2), (x, y)], fill=(70, 58, 38, 255), width=7)
        for i in range(62):
            y = r.uniform(.10, .92); w = .40 * np.sin(np.clip(y * 1.05, 0, 1) * np.pi) ** .6; leaf(d, c + r.uniform(-w, w) * S, y * S, r.uniform(52, 92), r.uniform(-1.6, 1.6), .55 + .6 * i / 62 + r.uniform(-.1, .1))
        im.paste(t, ((q % 2) * S, (q // 2) * S))
    a = np.asarray(im).copy(); al = a[..., 3]; idx = nd.distance_transform_edt(al < 128, return_distances=False, return_indices=True); a[..., :3] = a[..., :3][idx[0], idx[1]]
    Image.fromarray(a).save(os.path.join(OUT, "feuilles_c.png")); print("texture feuilles")


@tex
def plaques():         # 16 immatriculations françaises fictives
    im = Image.new("RGB", (2048, 1024), (235, 235, 230)); d = ImageDraw.Draw(im); r = rng(160); L = "ABCDEFGHJKLMNPQRSTVWXYZ"
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf" if os.path.exists("/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf") else FONT, 92); g = ImageFont.truetype(FONT, 34)
    for i in range(16):
        x, y = (i % 4) * 512, (i // 4) * 256; w = lambda n: "".join(r.choice(list(L), n)); t = f"{w(2)}-{r.integers(100, 999)}-{w(2)}"
        c = Image.new("RGB", (512, 108), (236, 236, 231)); q = ImageDraw.Draw(c); q.rectangle((0, 0, 44, 108), fill=(18, 58, 150)); q.rectangle((468, 0, 512, 108), fill=(18, 58, 150)); q.text((22, 84), "F", font=g, fill="white", anchor="mm")
        for k in range(12): a = k * np.pi / 6; q.ellipse((22 + 13 * np.cos(a) - 2, 34 + 13 * np.sin(a) - 2, 22 + 13 * np.cos(a) + 2, 34 + 13 * np.sin(a) + 2), fill=(250, 205, 30))
        f2 = f; bb = q.textbbox((0, 0), t, font=f2); s = Image.new("L", (bb[2] + 10, 110), 0); ImageDraw.Draw(s).text((5, 55), t, font=f2, fill=255, anchor="lm"); s = s.resize((408, 104)); c.paste((16, 16, 18), (52, 2), s); q.rectangle((0, 0, 511, 107), outline=(30, 30, 30), width=3)
        im.paste(c.resize((512, 256)), (x, y))
    im.save(os.path.join(OUT, "plaques_c.png")); print("texture plaques")


@tex
def enseignes():       # 32 devantures : noms de commerces inventés
    NOMS = ["BOULANGERIE DU PONT", "CAFÉ DES HALLES", "PHARMACIE CENTRALE", "TABAC PRESSE", "LE PETIT BOUCHON", "FLEURS & SAISONS", "CRÊPERIE KERLOU", "LIBRAIRIE L'ENCRIER", "BOUCHERIE MARTEL", "PRESSING ÉCLAIR", "OPTIQUE VERNET", "ÉPICERIE DE NUIT", "COIFFURE LUCIE", "LA CAVE D'ANATOLE", "BRASSERIE DU PORT", "CORDONNERIE CLÉS", "FROMAGERIE BASTIDE", "KEBAB DU COIN", "LAVERIE 7J/7", "HÔTEL DU CANAL", "GARAGE LENOIR", "PIZZERIA ROSSINI", "BIJOUTERIE AUBRAC", "TRAITEUR LUNE D'OR", "VÉLOS & CIE", "PÂTISSERIE SOREL", "BAR LE ZINC", "TISSUS MIRABEL", "PRIMEUR DES 4 SAISONS", "AGENCE DU QUAI", "LE COMPTOIR BLEU", "DISQUES SILLON"]
    fonds = [(28, 44, 36), (110, 20, 22), (18, 30, 62), (38, 34, 30), (150, 104, 30), (232, 224, 205), (70, 24, 46), (22, 74, 78)]; im = Image.new("RGB", (4096, 2048)); r = rng(170)
    import glob; fs = [p for p in glob.glob("/usr/share/fonts/truetype/**/*.ttf", recursive=True) if any(k in p for k in ("Bold", "bold"))and not any(k in p for k in ("Mono", "Symbol", "Emoji"))] or [FONT]
    for i, t in enumerate(NOMS):
        b = fonds[i * 5 % 8]; c = Image.new("RGB", (1024, 256), b); q = ImageDraw.Draw(c); fg = (240, 228, 196) if sum(b) < 400 else (40, 30, 26); s = 130; p = fs[i * 7 % len(fs)]
        while True:
            f = ImageFont.truetype(p, s)
            if q.textlength(t, font=f) < 900: break
            s -= 4
        q.rectangle((14, 14, 1010, 242), outline=fg, width=4); q.text((512, 128), t, font=f, fill=fg, anchor="mm"); a = np.asarray(c, np.float32) * (.80 + .3 * noise(6, 171 + i, 5, n=1024)[:256])[..., None]
        im.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), ((i % 4) * 1024, (i // 4) * 256))
    im.save(os.path.join(OUT, "enseignes_c.png")); print("texture enseignes")


@tex
def affiches():        # 16 affiches inventées (concerts, voyages, tourisme, cinéma)
    T = [("LOIRE", "à vélo", "800 km de liberté"), ("NUIT BLANCHE", "au port", "samedi 21 h"), ("LE DERNIER BAC", "un film de R. Maurel", "au cinéma"), ("ESTUAIRE", "festival de jazz", "5 - 9 juillet"), ("VENDANGES", "la fête", "entrée libre"), ("CAFÉ MISTRAL", "torréfié ici", "depuis 1931"), ("EXPO", "Fer & Lumière", "Musée du Quai"), ("MARSEILLE", "en 3 heures", "Rail Hexagone"),
         ("BRETAGNE", "respirez", "tourisme"), ("OPÉRA", "La Tempête", "saison d'hiver"), ("SAVON", "de Provence", "72 % d'olive"), ("CIRQUE NAVARRO", "sous chapiteau", "porte Sud"), ("RADIO 104", "toute la nuit", "écoutez"), ("RUGBY", "la finale", "stade Sud"), ("LYON", "fête des lumières", "décembre"), ("THÉÂTRE", "Les Absents", "20 h 30")]
    im = Image.new("RGB", (4096, 4096))
    for i, (a, b, c) in enumerate(T):
        r = rng(200 + i); W, H = 1024, 1024; h = r.random(); base = np.array([.5 + .4 * np.cos(6.28 * (h + k / 3)) for k in range(3)]); lum = noise(3, 210 + i, 4, n=W)
        g = np.linspace(1.1, .35, H)[:, None, None] * base * (.75 + .5 * lum[..., None]); p = Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(p); inv = tuple(int(255 * v) for v in np.clip(1.15 - base * .6, 0, 1))
        for k in range(5):
            y = 640 + k * 45; pts = [(x, y + 60 * np.sin(x / 1024 * 6.28 * (1 + k * .4) + r.random() * 6)) for x in range(0, 1025, 16)]; d.polygon(pts + [(1024, 1024), (0, 1024)], fill=tuple(int(v * 255 * (.62 - k * .1)) for v in base))
        x, y, s = r.integers(300, 724), r.integers(330, 430), r.integers(90, 170); d.ellipse((x - s, y - s, x + s, y + s), fill=inv)
        def t(txt, y, size):
            f = ImageFont.truetype(FONT, size)
            while d.textlength(txt, font=f) > 940: size -= 6; f = ImageFont.truetype(FONT, size)
            d.text((512, y), txt, font=f, fill=(250, 246, 235), anchor="mm")
        t(a, 140, 190); t(b, 800, 92); t(c, 920, 60); im.paste(p, ((i % 4) * 1024, (i // 4) * 1024))
    im.save(os.path.join(OUT, "affiches_c.png")); print("texture affiches")


import glob
FONT = next(iter(sorted(glob.glob("/usr/share/fonts/truetype/**/*Bold.ttf", recursive=True)) + sorted(glob.glob("/usr/share/fonts/**/*.ttf", recursive=True))), None)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1].split(",") if len(sys.argv) > 1 else G): G[n]()
