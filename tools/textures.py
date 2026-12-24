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
def enseignes():       # 32 devantures : noms de commerces inventés et moqueurs
    NOMS = ["PAIN PERDU", "CAFÉ DE LA GRÈVE", "PHARMACIE DU STRESS", "TABAC DE TROP", "LE PETIT BEURK", "FLEURS D'EXCUSE", "CRÊPERIE KERLOUCHE", "LIBRAIRIE PRESQUE", "BOUCHERIE MARTEL", "PRESSING DÉTACHÉ", "OPTIQUE FLOUE", "ÉPICERIE HORS DE PRIX", "DIMINU'TIF COIFFURE", "LA CAVE À DÉCOUVERT", "BRASSERIE DU PORT", "CLÉS MINUTE (30 MIN)", "BIO MAIS CHER", "KEBAB PRESQUE ÉTOILÉ", "LAVERIE CHAUSSETTE SEULE", "HÔTEL DES COURANTS D'AIR", "GARAGE DEVIS SALÉ", "PIZZERIA ROSSINI", "BANQUE DES FRAIS", "TACOS DU TERROIR", "AUTO-ÉCOLE LE CALAGE", "MUTUELLE DU VIDE", "BAR LE ZINC", "TOUT À 2 € (OU PRESQUE)", "POISSONNERIE DU LUNDI", "TAUDIS & FILS IMMOBILIER", "FAUT TIF HAIR", "TÉLÉPHONES TOMBÉS"]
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
def affiches():        # 16 affiches satiriques inventées, dessinées à plat en 1000 × 1540 puis ramenées à une case carrée
    B = "/usr/share/fonts/"; find = lambda k: next((p for p in sorted(glob.glob(B + "**/*.[to]tf", recursive=True)) if k in os.path.basename(p)), FONT)
    BLACK, SERIF, TXT = find("Inter-Black") if "Inter-Black" in find("Inter-Black") else find("DejaVuSans-Bold"), find("Caladea-BoldItalic"), find("Carlito-Bold")
    W, H = 1000, 1540; CR, NO = (246, 239, 222), (24, 24, 30)
    def moon(d, x, y, r, c): d.ellipse((x - r, y - r, x + r, y + r), fill=c)
    def rays(d, x, y, c, n=24):
        for k in range(0, n, 2): a, b = k * 2 * np.pi / n, (k + 1) * 2 * np.pi / n; d.polygon([(x, y), (x + 2000 * np.cos(a), y + 2000 * np.sin(a)), (x + 2000 * np.cos(b), y + 2000 * np.sin(b))], fill=c)
    def train(d):
        rays(d, 500, 1000, (238, 176, 72)); d.polygon([(0, 1080), (1000, 980), (1000, 1130), (0, 1230)], fill=(60, 56, 70)); d.rounded_rectangle((60, 700, 1100, 1010), 130, fill=(228, 232, 238)); d.rectangle((300, 880, 1100, 925), fill=(190, 40, 52)); d.polygon([(110, 840), (190, 750), (330, 750), (330, 840)], fill=NO)
        for k in range(5): d.rounded_rectangle((400 + k * 130, 760, 490 + k * 130, 840), 14, fill=(50, 66, 92))
        moon(d, 780, 520, 110, CR); moon(d, 780, 520, 94, NO); d.line((780, 520, 780, 445), fill=CR, width=12); d.line((780, 520, 835, 545), fill=CR, width=12)
    def cone(d):
        d.rectangle((0, 1040, W, 1200), fill=(66, 66, 74)); d.polygon([(500, 470), (560, 470), (730, 1060), (330, 1060)], fill=(240, 108, 32)); d.polygon([(455, 640), (607, 640), (642, 760), (420, 760)], fill=CR); d.polygon([(388, 870), (674, 870), (706, 980), (356, 980)], fill=CR); d.rounded_rectangle((250, 1050, 810, 1110), 14, fill=(200, 80, 20))
    def pain(d):
        rays(d, 500, 780, (228, 164, 84)); d.line((200, 1080, 800, 520), fill=(150, 86, 32), width=190); moon(d, 200, 1080, 95, (150, 86, 32)); moon(d, 800, 520, 95, (150, 86, 32)); d.line((206, 1070, 794, 524), fill=(206, 134, 58), width=140); moon(d, 206, 1070, 70, (206, 134, 58)); moon(d, 794, 524, 70, (206, 134, 58))
        for k in range(6): x, y = 262 + k * 94, 1016 - k * 88; d.line((x - 46, y - 26, x + 50, y + 22), fill=(246, 214, 150), width=20)
    def papier(d):
        for k in range(6): o = k * 26; d.rectangle((180 + o, 460 + o, 700 + o, 1080 + o), fill=CR if k % 2 else (226, 216, 196), outline=(120, 110, 100), width=4)
        for k in range(9): d.rectangle((370, 660 + k * 56, 370 + (420 if k % 3 else 260), 678 + k * 56), fill=(140, 140, 150))
        d.ellipse((560, 1010, 800, 1190), outline=(200, 40, 40), width=16); d.text((680, 1100), "REFUSÉ", font=ImageFont.truetype(BLACK, 46), fill=(200, 40, 40), anchor="mm")
    def oeil(d):
        d.rectangle((240, 470, 760, 1190), fill=(120, 72, 52)); d.rectangle((280, 510, 720, 1150), fill=(20, 26, 44))
        for k in range(7): d.polygon([(280, 540 + k * 92), (720, 520 + k * 92), (720, 578 + k * 92), (280, 598 + k * 92)], fill=(228, 214, 176))
        d.rectangle((280, 760, 720, 900), fill=(20, 26, 44)); [(moon(d, x, 830, 58, CR), moon(d, x + 14, 836, 26, NO)) for x in (410, 590)]
    def fusee(d):
        for k in range(90): x, y = (k * 377) % 1000, 380 + (k * 613) % 860; moon(d, x, y, 2 + k % 4, CR)
        moon(d, 790, 560, 130, (222, 190, 120)); moon(d, 740, 520, 26, (196, 160, 92)); d.polygon([(360, 760), (640, 760), (600, 980), (400, 980)], fill=(196, 60, 52)); d.rounded_rectangle((330, 640, 670, 790), 60, fill=(196, 60, 52)); d.line((360, 980, 300, 1130), fill=CR, width=22); d.line((640, 980, 700, 1130), fill=CR, width=22); d.arc((250, 1070, 750, 1200), 20, 160, fill=CR, width=20); moon(d, 500, 560, 82, (238, 196, 160)); d.arc((430, 480, 570, 600), 180, 360, fill=(230, 230, 235), width=26)
    def poing(d):
        rays(d, 500, 860, (206, 44, 40)); d.polygon([(300, 760), (720, 540), (720, 1020), (300, 860)], fill=CR); d.rectangle((210, 750, 310, 870), fill=NO); d.polygon([(330, 870), (430, 910), (400, 1080), (320, 1080)], fill=NO); [d.arc((700 - k * 60, 620 - k * 60, 860 + k * 60, 940 + k * 60), 300, 60, fill=CR, width=20) for k in range(3)]
    def studio(d):
        d.polygon([(500, 440), (800, 660), (200, 660)], fill=(150, 60, 50)); d.rectangle((240, 660, 760, 1160), fill=(236, 214, 170)); d.rectangle((430, 900, 570, 1160), fill=(70, 96, 90)); d.rectangle((300, 730, 400, 830), fill=(110, 160, 190)); d.line((150, 1210, 850, 1210), fill=NO, width=10); d.text((500, 1250), "9 m² (balcon compris)", font=ImageFont.truetype(TXT, 54), fill=NO, anchor="mm")
    def periph(d):
        for r, c in ((390, (70, 70, 78)), (250, (108, 150, 96))): moon(d, 500, 830, r, c)
        for k in range(26): a = k * 2 * np.pi / 26; x, y = 500 + 320 * np.cos(a), 830 + 320 * np.sin(a); c = [(210, 60, 50), (240, 240, 235), (60, 110, 180), (240, 190, 60)][k % 4]; t = Image.new("RGBA", (90, 50), (0, 0, 0, 0)); q = ImageDraw.Draw(t); q.rounded_rectangle((4, 4, 86, 46), 14, fill=c); q.rectangle((52, 8, 66, 42), fill=(30, 36, 50)); t = t.rotate(-np.degrees(a) - 90, expand=True); d._image.paste(t, (int(x - t.width / 2), int(y - t.height / 2)), t)
    def tours(d):
        for x, h, c in ((90, 560, (206, 212, 220)), (290, 760, (232, 236, 240)), (520, 660, (190, 200, 212)), (730, 820, (222, 226, 232))):
            d.rectangle((x, 1240 - h, x + 180, 1240), fill=c)
            for a in range(h // 70 - 1):
                for b in range(3): d.rectangle((x + 22 + b * 50, 1240 - h + 30 + a * 70, x + 54 + b * 50, 1240 - h + 74 + a * 70), fill=(96, 140, 172))
        d.rectangle((420, 1170, 600, 1240), fill=(170, 96, 70)); d.polygon([(400, 1170), (510, 1100), (620, 1170)], fill=(120, 58, 44))
    def trotti(d):
        d.rectangle((0, 960, W, 1300), fill=(42, 108, 134)); d.line((330, 1010, 690, 1010), fill=NO, width=34); d.line((690, 1010, 610, 560), fill=NO, width=26); d.line((540, 570, 690, 545), fill=(240, 200, 40), width=30); moon(d, 330, 1030, 58, NO); moon(d, 700, 1030, 58, NO)
        for k in range(6): d.arc((k * 180 - 60, 1010 + (k % 2) * 30, k * 180 + 160, 1120 + (k % 2) * 30), 190, 350, fill=(150, 206, 214), width=16)
    def parfum(d):
        rays(d, 500, 800, (72, 168, 190)); d.rounded_rectangle((330, 640, 670, 1150), 40, fill=(240, 226, 170)); d.rectangle((440, 520, 560, 640), fill=(198, 160, 70)); d.rectangle((380, 800, 620, 1010), fill=CR); d.text((500, 870), "EAU DE", font=ImageFont.truetype(SERIF, 52), fill=NO, anchor="mm"); d.text((500, 940), "PORT", font=ImageFont.truetype(SERIF, 76), fill=NO, anchor="mm"); d.ellipse((360, 1050, 560, 1120), fill=(120, 140, 150)); d.polygon([(550, 1085), (630, 1040), (630, 1130)], fill=(120, 140, 150)); moon(d, 400, 1078, 8, NO)
    def tele(d):
        d.rounded_rectangle((130, 520, 870, 1080), 40, fill=NO); d.rectangle((170, 560, 830, 1000), fill=(178, 24, 34)); d.rectangle((170, 900, 830, 1000), fill=(246, 210, 40)); d.text((500, 950), "ALERTE : RIEN DE NEUF", font=ImageFont.truetype(BLACK, 46), fill=NO, anchor="mm")
        for k in range(4): x = 260 + k * 160; moon(d, x, 720, 46, (238, 200, 170)); d.rectangle((x - 60, 776, x + 60, 900), fill=[(40, 60, 100), (70, 70, 76), (30, 90, 80), (110, 50, 70)][k]); moon(d, x, 736, 14, (120, 40, 40))
        d.line((380, 1080, 320, 1180), fill=NO, width=20); d.line((620, 1080, 680, 1180), fill=NO, width=20)
    def choco(d):
        rays(d, 500, 800, (244, 196, 170)); d.rounded_rectangle((180, 640, 820, 1010), 120, fill=(186, 112, 46)); [d.arc((190 + k * 110, 600, 380 + k * 110, 1060), 250, 110, fill=(232, 176, 96), width=22) for k in range(5)]; [d.rounded_rectangle((150, y, 210, y + 70), 20, fill=(62, 32, 20)) for y in (720, 860)]
    def fromage(d):
        d.polygon([(160, 1040), (820, 1040), (820, 760), (160, 960)], fill=(244, 196, 72)); d.polygon([(160, 960), (820, 760), (640, 660)], fill=(252, 220, 120)); [moon(d, x, y, r, (214, 156, 40)) for x, y, r in ((340, 990, 30), (520, 940, 48), (700, 900, 36), (640, 1000, 22), (780, 990, 26))]
        for x in (300, 480, 660): d.line([(x + 26 * np.sin(k * .7), 640 - k * 16) for k in range(14)], fill=(140, 170, 90), width=14)
    def colis(d):
        d.rectangle((0, 1080, W, 1260), fill=(90, 92, 98)); d.rounded_rectangle((90, 640, 640, 1060), 26, fill=(248, 200, 40)); d.polygon([(640, 760), (800, 760), (900, 910), (900, 1060), (640, 1060)], fill=(248, 200, 40)); d.polygon([(680, 790), (785, 790), (850, 900), (680, 900)], fill=(60, 80, 104)); [(moon(d, x, 1070, 70, NO), moon(d, x, 1070, 30, (190, 190, 190))) for x in (240, 750)]; [d.line((950, y, 1000, y), fill=CR, width=12) for y in (700, 800, 900)]; d.rectangle((260, 740, 470, 900), fill=(176, 126, 74)); d.rectangle((350, 740, 380, 900), fill=(220, 190, 140))
    T = [((244, 150, 44), train, "RAIL HEXAGONE", "Le retard,", "toujours à l'heure."), ((250, 206, 60), cone, "MÉTROPOLE ZEN", "Travaux jusqu'en 2041.", "Merci de votre colère."), ((240, 186, 110), pain, "BAGUETTE +", "Le pain par abonnement.", "Croûton en supplément."), ((120, 148, 160), papier, "FORMULAIRE 27-B", "Pour l'obtenir,", "remplissez le formulaire 27-B."),
         ((176, 140, 84), oeil, "VOISINS CURIEUX", "On vous voit.", "Surtout Monique."), ((22, 26, 58), fusee, "LA RETRAITE", "Un film de science-fiction", "Interdit aux moins de 67 ans"), ((226, 62, 52), poing, "GRÈVE", "Festival national", "du 1er janvier au 31 décembre"), ((132, 186, 190), studio, "BEAU STUDIO", "1 290 € / mois", "Cuisine dans la douche."),
         ((236, 222, 190), periph, "LE PÉRIPH'", "Le plus grand manège", "gratuit d'Europe."), ((96, 160, 206), tours, "HORIZON HABITAT", "Votre quartier a de l'avenir.", "Sans vous."), ((240, 214, 90), trotti, "TROTTI", "En libre-service.", "Souvent dans le fleuve."), ((52, 146, 172), parfum, "EAU DE PORT", "Sardine, gasoil, pastis.", "Pour elle. Pour lui. Pour tous."),
         ((236, 236, 240), tele, "INFO 25H/24", "Une rumeur.", "Douze experts."), ((250, 218, 200), choco, "CHOCOLATINE", "Grand référendum du 12 juin", "Le Sud-Ouest a déjà voté."), ((90, 122, 80), fromage, "SALON DU FROMAGE", "340 exposants", "Masque recommandé."), ((66, 110, 170), colis, "COLIS EXPRÈS", "Nous sommes passés.", "Vous étiez là. Tant pis.")]
    im = Image.new("RGB", (4096, 4096)); gr = noise(64, 200, 3, n=1024)[..., None]
    for i, (fond, dessin, titre, a, b) in enumerate(T):
        p = Image.new("RGB", (W, H), fond); d = ImageDraw.Draw(p); d._image = p; dessin(d); sombre = sum(fond) < 330
        d.rectangle((0, 0, W, 330), fill=fond); d.rectangle((0, 1290, W, H), fill=NO); ink = CR if sombre else NO
        def t(txt, x, y, size, font, fill):
            f = ImageFont.truetype(font, size)
            while d.textlength(txt, font=f) > 900: size -= 4; f = ImageFont.truetype(font, size)
            d.text((x, y), txt, font=f, fill=fill, anchor="mm")
        t(titre, 500, 190, 190, BLACK, ink); t(a, 500, 1370, 92, SERIF, CR); t(b, 500, 1465, 78, TXT, (246, 206, 90))
        c = np.asarray(p.resize((1024, 1024), Image.LANCZOS), np.float32) * (.90 + .14 * gr); im.paste(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)), ((i % 4) * 1024, (i // 4) * 1024))
    im.save(os.path.join(OUT, "affiches_c.png")); print("texture affiches")


import glob
FONT = next(iter(sorted(glob.glob("/usr/share/fonts/truetype/**/*Bold.ttf", recursive=True)) + sorted(glob.glob("/usr/share/fonts/**/*.ttf", recursive=True))), None)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in (sys.argv[1].split(",") if len(sys.argv) > 1 else G): G[n]()
