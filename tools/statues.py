"""Statues des monuments : corps MakeHuman (CC0) posés puis drapés, chevaux et éléphant sculptés en volumes implicites.
    python tools/statues.py <makehuman/data> tools/statues.npz      (paquets : numpy, scipy, scikit-image, fast-simplification)
Chaque statue : sommets (m, pieds en y = 0, face vers +Z, 1,8 m de haut) et triangles, en versions fine, légère et mini (petites frises). Les animaux regardent vers +X."""
import sys
import fast_simplification, numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import ConvexHull
from skimage.measure import marching_cubes
import people

A = 120 # angles du drapé


def align(a, b):
    a, b = a / np.linalg.norm(a), np.array(b, float) / np.linalg.norm(b); c = np.cross(a, b); s = np.linalg.norm(c)
    return people.spin(c / s, np.degrees(np.arctan2(s, a @ b))) if s > 1e-6 else np.eye(3)


def pose(h, v, aim):
    """aim : os → direction voulue (repère de la statue) de l'os vers son suivant."""
    head = {b: v[h.joints[d["head"]]].mean(0) for b, d in h.rig.items()}; nxt = {"upperarm01": "lowerarm01", "lowerarm01": "wrist", "upperleg01": "lowerleg01", "lowerleg01": "foot", "neck01": "head"}; R, t = {}, {}
    def solve(b):
        if b in R: return
        p = h.rig[b]["parent"]
        if p: solve(p)
        Rp, tp = (R[p], t[p]) if p else (np.eye(3), np.zeros(3)); k = b.split(".")[0]; R[b] = Rp
        if b in aim: R[b] = align(head[nxt[k] + b[len(k):]] - head[b], aim[b])
        elif k == "shoulder01": R[b] = people.rot("z", (-1 if b.endswith("L") else 1) * 12) @ Rp
        elif k.startswith("finger") and not k.startswith("finger1") and not k.endswith("-1"): # doigts à demi pliés
            along = head[k[:7] + "-3" + b[-2:]] - head[k[:7] + "-1" + b[-2:]]; R[b] = Rp @ people.spin(np.cross(along, [0, 0, 1.]) / np.linalg.norm(np.cross(along, [0, 0, 1.])), 25)
        t[b] = Rp @ head[b] + tp - R[b] @ head[b]
    for b in h.mh: solve(b)
    return np.einsum("vb,bij,vj->vi", h.weights, np.stack([R[b] for b in h.mh]), v, optimize=True) + h.weights @ np.stack([t[b] for b in h.mh])


def robe(core, top, waist, low, seed, flare=1.18, amp=.045, sash=True):
    """Drapé ajusté au corps : enveloppe convexe par tranches, évasée vers le bas, plis tombants et écharpe en biais."""
    Y = np.concatenate([np.linspace(low, waist, 40)[:-1], np.linspace(waist, top, 30)]); a = np.linspace(0, 2 * np.pi, A, endpoint=False); d = np.stack([np.sin(a), np.cos(a)], 1); r, cz = [], []
    for y in Y:
        q = core[np.abs(core[:, 1] - y) < .035][:, [0, 2]]; c = (q[:, 1].min() + q[:, 1].max()) / 2; q = q - [0, c]; H = ConvexHull(q).equations; k = H[:, :2] @ d.T; r.append(np.where(k > 1e-6, -H[:, 2:] / np.maximum(k, 1e-6), 9).min(0)); cz.append(c)
    r, cz = np.array(r), gaussian_filter1d(np.array(cz), 3); hip = r[np.argmin(np.abs(Y - (waist - .16)))]
    for i, y in enumerate(Y): # le tissu tombe des hanches
        if y < waist - .16: r[i] = np.maximum(r[i], hip * (1 + (flare - 1) * (waist - .16 - y) / (waist - .16 - low)))
    r = gaussian_filter1d(gaussian_filter1d(r, 2, axis=0), 1.6, axis=1, mode="wrap") + .012; g = np.random.default_rng(seed); n = 13; ph = g.uniform(0, 6.28, 6)
    down = np.clip((waist + .02 - Y) / (waist - low), 0, 1)[:, None]; w = a[None] + .10 * np.sin(2 * a[None] + ph[0]) * down + .06 * np.sin(5 * a[None] + ph[1] + 2 * down)
    pleat = 1 - np.abs(np.sin(n * w / 2 + ph[2] + .9 * np.sin(3 * a[None] + ph[3]))) ** .65; fine = 1 - np.abs(np.sin(n * w + ph[4])) ** .8
    r = r + (pleat - .35) * amp * down ** .55 + fine * amp * .28 * down ** .4
    X, Z = np.sin(a)[None], np.cos(a)[None]; up = np.clip((Y - waist) / (top - waist), 0, 1)[:, None]; r = r + .009 * np.sin(19 * X * (1 - up * .3) + 7 * up + ph[5]) * (up > 0) * (1 - up) # plis du corsage
    r = r + .014 * np.exp(-((Y[:, None] - waist) / .018) ** 2) - .010 * np.exp(-((Y[:, None] - waist - .035) / .02) ** 2) - .010 * np.exp(-((Y[:, None] - waist + .035) / .02) ** 2) # ceinture
    if sash:
        s = Y[:, None] - (waist - .02) - 1.15 * r * X * (1 if seed % 2 else -1) - .10 * (Z < 0); band = np.clip(1 - np.abs(s / .17) ** 4, 0, 1); r = r + band ** .5 * (.026 + .011 * np.sin(s * 75 + 2 * X))
    P = np.stack([r * X, np.repeat(Y[:, None], A, 1), r * Z + cz[:, None]], -1); i, j = np.meshgrid(np.arange(len(Y) - 1), np.arange(A), indexing="ij"); k = lambda i, j: (i * A + j % A).reshape(-1)
    f = np.concatenate([np.stack([k(i, j), k(i, j + 1), k(i + 1, j + 1)], 1), np.stack([k(i, j), k(i + 1, j + 1), k(i + 1, j)], 1)]); v = P.reshape(-1, 3)
    n0 = len(v); v = np.concatenate([v, [[0, low, cz[0]], [0, top + .01, cz[-1]]]]); L = (len(Y) - 1) * A; e = np.arange(A); f = np.concatenate([f, np.stack([np.full(A, n0), (e + 1) % A, e], 1), np.stack([np.full(A, n0 + 1), L + e, L + (e + 1) % A], 1)])
    return v, f


def blob(prims, h, k=.05):
    """Cônes arrondis (a, b, ra, rb) fondus ensemble, puis triangulés."""
    P = np.array([[*a, *b, r0, r1] for a, b, r0, r1 in prims], float); m = P[:, 6:].max() + 3 * h; lo = np.minimum(P[:, :3], P[:, 3:6]).min(0) - m; hi = np.maximum(P[:, :3], P[:, 3:6]).max(0) + m
    G = np.stack(np.meshgrid(*[np.arange(lo[i], hi[i], h) for i in range(3)], indexing="ij"), -1).astype(np.float32); acc = np.zeros(G.shape[:3], np.float32)
    for a, b, r0, r1 in ((p[:3], p[3:6], p[6], p[7]) for p in P):
        ab = b - a; t = np.clip(((G - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); acc += np.exp(-np.clip((np.linalg.norm(G - a - t[..., None] * ab, axis=-1) - (r0 + (r1 - r0) * t)) / (k / 2.2), -30, 30))
    v, f, _, _ = marching_cubes(-np.log(np.maximum(acc, 1e-12)) * k / 2.2, 0, spacing=(h,) * 3); c = v[f]; vol = np.einsum("ij,ij->i", c[:, 0], np.cross(c[:, 1], c[:, 2])).sum()
    return v + lo, f if vol > 0 else f[:, ::-1]


def merge(*parts):
    v, f, n = [], [], 0
    for a, b in parts: v.append(a); f.append(b + n); n += len(a)
    return np.concatenate(v), np.concatenate(f)


def human(h, name, sex, aim, seed, nude_to=None, low=.012, waist=.62, robe_top=.845, sleeves=0., wings=False, crown=False, veil=False, beard=False, child=False, **kw):
    p = dict(people.F if sex == "female" else people.M, age=26 if not beard else 50, muscle=.75 if sex == "male" else .5, weight=.5, height=0., race=dict(caucasian=1.))
    v = morph(h, p); lo = v[:13380, 1].min(); H = v[:13380, 1].max() - lo; s = 1.8 / H; o = pose(h, v, aim); o = (o - [0, lo, 0]) * s; f = h.obj[2][h.obj[4] == "body"]
    arm = np.array([b.split(".")[0].startswith(("upperarm", "lowerarm", "wrist", "finger", "metacarpal")) for b in h.mh]); wa = h.weights[:, arm].sum(1); body = np.arange(len(o)) < 13380; core = o[body & (wa < .15)]
    if sleeves: # manches amples
        n = people.normals(o, f); y = o[:, 1]; fore = h.weights[:, [b.startswith(("lowerarm", "upperarm")) for b in h.mh]].sum(1); o = o + n * (fore * sleeves * (.7 + .3 * np.sin(o[:, 0] * 90 + y * 60)))[:, None]
    parts = [robe(core, robe_top * 1.8, waist * 1.8, low * 1.8, seed, **kw)]
    keep = (o[:, 1] > (robe_top - .045) * 1.8) | (wa > .3) | (o[:, 1] < (low + .03) * 1.8 if low > .1 else o[:, 1] < .03); g = f[keep[f].any(1)]; used = np.unique(g); parts.append((o[used], np.searchsorted(used, g)))
    c = o[h.joints["head____head"]].mean(0) if "head____head" in h.joints else o[h.joints[h.rig["head"]["head"]]].mean(0); hd = o[body & (h.weights[:, h.mh.index("head")] > .5)]; top = hd[:, 1].max(); mid = np.array([0, top - .10, hd[:, 2].mean() - .02])
    r = np.random.default_rng(seed)
    if veil: parts.append(blob([(mid + [0, .01, -.012], mid + [0, -.10, -.045], .118, .125), (mid + [0, -.10, -.05], mid + [0, -.34, -.06], .12, .19), (mid + [-.10, -.30, -.03], mid + [-.17, -.75, .02], .09, .10), (mid + [.10, -.30, -.03], mid + [.17, -.75, .02], .09, .10)], .014, .04))
    else: # chevelure bouclée, chignon ou barbe
        L = [(mid + [0, .035, -.035], mid + [0, -.03, -.05], .092, .088)] + [(mid + d * [.098, .105, .108] + [0, .0, -.028],) * 2 + (.022, .022) for d in (lambda q: q / np.linalg.norm(q, axis=1, keepdims=True))(r.normal(size=(90, 3))) if d[1] > -.15 and d[2] < .55 - .9 * max(0, .5 - d[1])]
        if sex == "female": L.append((mid + [0, -.02, -.13], mid + [0, -.03, -.155], .05, .04))
        parts.append(blob(L, .011, .02))
        if beard: parts.append(blob([(mid + [q * .035, -.10, .062 - abs(q) * .02], mid + [q * .02, -.20, .07], .026, .018) for q in (-1, 0, 1)], .011, .02))
    if crown: parts.append(blob([(mid + [.10 * np.sin(k * .524), .055, .115 * np.cos(k * .524) - .03], mid + [.112 * np.sin(k * .524), .115 + .02 * (k % 2), .127 * np.cos(k * .524) - .03], .016, .011) for k in range(12)], .011, .02))
    if child: # l'Enfant sur le bras gauche
        q = np.array([.20, 1.24, .13]); parts.append(blob([(q, q + [0, .17, 0], .075, .06), (q + [0, .27, .01],) * 2 + (.062, .062), (q, q + [-.05, -.12, .10], .05, .035), (q + [.0, .0, .02], q + [.06, -.14, .08], .05, .035), (q + [.06, .16, .0], q + [.17, .20, .06], .028, .02), (q + [-.06, .16, 0], q + [-.17, .20, .06], .028, .02)], .012, .035))
    if wings:
        L = []
        for e in (-1, 1):
            root = np.array([e * .05, 1.36, -.12]); elbow = root + [e * .30, .34, -.12]; tip = root + [e * .56, .62, -.16]; L += [(root, elbow, .045, .05), (elbow, tip, .05, .025)]
            for k in range(15):
                t = k / 14; b = root + (elbow - root) * min(1, t * 2) if t < .5 else elbow + (tip - elbow) * (t * 2 - 1); L.append((b, b + np.array([e * (.05 + .30 * t), -(.62 - .18 * t), -.05 - .04 * (k % 2)]), .034, .014))
                L.append((b, b + np.array([e * (.03 + .16 * t), -.30, -.02 + .035]), .034, .016))
        parts.append(blob(L, .013, .012))
    return merge(*parts)


def morph(h, p):
    keep = people.random.Random; people.random.Random = lambda *_: type("R", (), {"gauss": lambda *a: 0., "choice": lambda s, l: l[0], "uniform": lambda *a: 0.})() # visage régulier
    try: return people.morph(h, "statue", p)
    finally: people.random.Random = keep


def horse(raised=True):
    L = [((-.55, 1.32, 0), (.45, 1.30, 0), .33, .34), ((.45, 1.32, 0), (.62, 1.38, 0), .33, .27), ((-.62, 1.36, .13), (-.70, 1.18, .15), .24, .18), ((-.62, 1.36, -.13), (-.70, 1.18, -.15), .24, .18),
        ((.62, 1.45, 0), (.98, 1.98, 0), .25, .15), ((.98, 1.98, 0), (1.10, 2.10, 0), .15, .13), ((1.10, 2.12, 0), (1.42, 1.86, 0), .135, .085), ((1.42, 1.86, 0), (1.50, 1.78, 0), .085, .07), ((1.14, 2.06, 0), (1.26, 1.93, 0), .13, .10)]
    L += [((1.06, 2.20, e * .06), (1.09, 2.32, e * .07), .035, .012) for e in (-1, 1)] # oreilles
    L += [((.52 + .055 * k, 1.66 + .078 * k, .05 * (-1) ** k), (.42 + .06 * k, 1.56 + .07 * k, .13 * (-1) ** k), .07, .035) for k in range(9)] # crinière
    L += [((-.90, 1.48, 0), (-1.08, 1.36, 0), .07, .09), ((-1.08, 1.36, 0), (-1.16, .95, .02), .09, .08), ((-1.16, .95, .02), (-1.10, .55, .04), .08, .03)]
    def leg(x, z, front, up):
        if front:
            if up: return [((x, 1.15, z), (x + .30, .92, z), .15, .09), ((x + .30, .92, z), (x + .22, .56, z), .075, .055), ((x + .22, .56, z), (x + .12, .46, z), .055, .07)]
            return [((x, 1.15, z), (x + .02, .72, z), .15, .085), ((x + .02, .72, z), (x + .02, .20, z), .075, .055), ((x + .02, .18, z), (x + .08, .05, z), .06, .085)]
        k = .12 if up else -.05; return [((x, 1.18, z), (x + .06 + k, .80, z), .19, .10), ((x + .06 + k, .80, z), (x - .12 + k, .62, z), .095, .075), ((x - .12 + k, .62, z), (x - .10 + k, .18, z), .065, .055), ((x - .10 + k, .16, z), (x - .02 + k, .05, z), .06, .085)]
    L += leg(.55, .17, True, raised) + leg(.52, -.17, True, False) + leg(-.68, .17, False, False) + leg(-.68, -.17, False, True)
    return blob(L, .028, .045)


def elephant():
    """Marche de l'éléphant, 1 unité = 1 m, 3,2 m au garrot."""
    L = [((-1.2, 2.2, 0), (.9, 2.3, 0), 1.0, .95), ((1.2, 2.6, 0), (1.75, 2.85, 0), .6, .55), ((1.75, 2.9, 0), (1.95, 3.0, 0), .56, .5), ((2.0, 2.7, 0), (2.45, 2.2, 0), .38, .28), ((2.45, 2.2, 0), (2.62, 1.3, 0), .27, .2), ((2.62, 1.3, 0), (2.7, .65, 0), .2, .13), ((2.7, .65, 0), (3.05, .5, 0), .13, .09), ((-2.1, 2.4, 0), (-2.35, 1.5, 0), .1, .05), ((-2.35, 1.5, 0), (-2.35, 1.1, 0), .05, .1)]
    for x, z, d in ((.75, .55, .35), (.75, -.55, -.25), (-1.35, .55, -.3), (-1.35, -.55, .3)): L += [((x, 1.9, z), (x + d * .6, 1.0, z), .42, .32), ((x + d * .6, 1.0, z), (x + d, .28, z), .3, .28), ((x + d, .2, z), (x + d + .08, .16, z), .33, .33)]
    for e in (-1, 1): L += [((1.55, 3.05, e * .55), (1.25, 2.1, e * 1.05), .14, .1), ((1.35, 3.0, e * .75), (.95, 2.3, e * 1.15), .13, .09), ((1.5, 2.6, e * .7), (1.3, 1.8, e * .95), .13, .08), ((2.15, 2.35, e * .3), (2.75, 1.95, e * .42), .1, .06), ((2.75, 1.95, e * .42), (3.15, 2.1, e * .40), .06, .02)]
    return blob(L, .075, .12)


if __name__ == "__main__":
    h = people.Human(sys.argv[1], ""); UL, LL, UR, LR = "upperarm01.L", "lowerarm01.L", "upperarm01.R", "lowerarm01.R"; TH, SH = ("upperleg01.L", "upperleg01.R"), ("lowerleg01.L", "lowerleg01.R")
    down = {UL: (.22, -1, .02), LL: (.12, -1, .22), UR: (-.22, -1, .02), LR: (-.12, -1, .22)}
    todo = {
        "muse": ("female", {UL: (.28, -1, .1), LL: (-.75, .25, .75), UR: (-.25, -1, -.05), LR: (.05, -1, .35)}, dict(seed=1)),
        "dame": ("female", {UL: (.35, -1, .15), LL: (.1, .15, 1), UR: (-.3, -1, .1), LR: (.55, -.2, .85)}, dict(seed=2, sash=False)),
        "victoire": ("female", {UL: (.75, -.55, .2), LL: (.8, -.2, .6), UR: (-.55, 1, .15), LR: (-.12, 1, .1)}, dict(seed=3, wings=True, amp=.06, flare=1.35)),
        "gloire": ("female", {UL: (.45, -1, .1), LL: (.35, -.5, .8), UR: (-.5, 1, .1), LR: (.05, 1, .1)}, dict(seed=5, amp=.05)),
        "ange": ("female", {UL: (.22, -1, .25), LL: (-.55, .55, .75), UR: (-.22, -1, .25), LR: (.55, .55, .75)}, dict(seed=4, wings=True, sleeves=.015)),
        "saint": ("male", {UL: (.25, -1, .15), LL: (-.55, .05, .85), UR: (-.25, -1, .15), LR: (.1, .55, .85)}, dict(seed=6, sleeves=.022, robe_top=.85, beard=True, sash=True)),
        "roi": ("male", {UL: (.25, -1, .1), LL: (-.65, .0, .8), UR: (-.3, -1, .1), LR: (-.05, .1, 1)}, dict(seed=8, sleeves=.022, robe_top=.85, beard=True, crown=True, sash=False)),
        "vierge": ("female", {UL: (.30, -1, .2), LL: (-.35, .1, .95), UR: (-.25, -1, .15), LR: (.65, .3, .8)}, dict(seed=9, veil=True, child=True, sleeves=.012)),
        "madone": ("female", {**down, LL: (.35, -.75, .55), LR: (-.35, -.75, .55)}, dict(seed=10, veil=True, sleeves=.012, sash=False)),
        "heros": ("male", {UL: (.7, -.6, .1), LL: (.45, .4, .8), UR: (-.8, .35, .2), LR: (-.35, 1, .25)}, dict(seed=11, low=.29, waist=.60, robe_top=.66, flare=1.3, sash=False, amp=.03)),
        "cavalier": ("male", {UL: (.3, -1, .35), LL: (-.2, -.1, 1), UR: (-.55, -.25, .8), LR: (-.2, .15, 1), TH[0]: (.62, -.55, .75), TH[1]: (-.62, -.55, .75), SH[0]: (.08, -1, -.25), SH[1]: (-.08, -1, -.25)}, dict(seed=12, low=.44, waist=.60, robe_top=.85, flare=1.45, sash=False, amp=.02)),
    }
    out = {}
    def put(name, v, f, levels):
        for tag, n in zip(("fin", "leger", "mini"), levels):
            a, b = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), max(0., 1 - n / len(f))) if n < len(f) else (v, f)
            out[f"{name}_{tag}_v"], out[f"{name}_{tag}_f"] = np.asarray(a, np.float32), np.asarray(b, np.int32)
        print(name, len(f), v.min(0).round(2), v.max(0).round(2))
    for name, (sex, aim, kw) in todo.items(): put(name, *human(h, name, sex, aim, **kw), (9000, 1300, 480))
    put("cheval", *horse(), (7000, 2500, 900)); put("elephant", *elephant(), (2600,))
    np.savez_compressed(sys.argv[2], **out)
