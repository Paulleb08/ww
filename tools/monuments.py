"""Monuments modélisés aux dimensions réelles : murs percés, ogives, rosaces, colonnes, dômes, statues.
    python tools/monuments.py assets/monuments [nom ...]      (paquets : numpy, scipy, shapely, mapbox_earcut)
Repère Godot : Y en haut, façade vers +Z (les églises gothiques sont tournées façade vers -X). Matières : nom ou nom#couleur, voir Assets.mat.
Le nœud « solide » porte les volumes de collision."""
import concurrent.futures as cf, contextlib, json, math, pathlib, struct, sys
import mapbox_earcut, numpy as np
from scipy import ndimage
from shapely import affinity
from shapely.geometry import LineString as LineSeg, Point, Polygon, box as rect
from shapely.ops import unary_union

PI, TAU = math.pi, math.tau
STATUES, CARVED = dict(np.load(pathlib.Path(__file__).with_name("statues.npz"))), {}
sin, cos = math.sin, math.cos


class Model:
    def __init__(self, stone="pierre#d9ccb0"):
        self.S, self.parts, self.T = stone, {}, np.eye(4)

    @contextlib.contextmanager
    def at(self, x=0., y=0., z=0., yaw=0., s=1., pitch=0., roll=0.):
        old = self.T; a, p, r = map(math.radians, (yaw, pitch, roll)); k = np.broadcast_to(np.asarray(s, float), 3)
        Y = np.array([[cos(a), 0, sin(a)], [0, 1, 0], [-sin(a), 0, cos(a)]]); P = np.array([[1, 0, 0], [0, cos(p), -sin(p)], [0, sin(p), cos(p)]]); R = np.array([[cos(r), -sin(r), 0], [sin(r), cos(r), 0], [0, 0, 1]])
        M = np.eye(4); M[:3, :3] = Y @ P @ R * k; M[:3, 3] = (x, y, z); self.T = old @ M
        yield
        self.T = old

    def add(self, mat, v, n=None):
        v = np.asarray(v, float).reshape(-1, 3, 3); R = self.T[:3, :3]
        w = v @ R.T + self.T[:3, 3]; flat = np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]); area = np.linalg.norm(flat, axis=1); ok = area > 1e-7
        m = np.repeat((flat / np.maximum(area, 1e-9)[:, None])[:, None], 3, 1) if n is None else np.asarray(n, float).reshape(-1, 3, 3) @ np.linalg.inv(R)
        self.parts.setdefault(mat, []).append((w[ok], (m / np.maximum(np.linalg.norm(m, axis=2, keepdims=True), 1e-9))[ok]))

    def quads(self, mat, q, n=None):
        q = np.asarray(q, float).reshape(-1, 4, 3); i = [0, 1, 2, 0, 2, 3]
        self.add(mat, q[:, i], None if n is None else np.asarray(n, float).reshape(-1, 4, 3)[:, i])

    def box(self, mat, c, s, solid=False):
        """c = milieu de la base."""
        (x, y, z), (w, h, d) = c, s; X, Z = (x - w / 2, x + w / 2), (z - d / 2, z + d / 2); a, b = y, y + h; p = lambda i, j, k: (X[i], (a, b)[j], Z[k])
        q = [[p(0, 0, 1), p(1, 0, 1), p(1, 1, 1), p(0, 1, 1)], [p(1, 0, 0), p(0, 0, 0), p(0, 1, 0), p(1, 1, 0)], [p(1, 0, 1), p(1, 0, 0), p(1, 1, 0), p(1, 1, 1)], [p(0, 0, 0), p(0, 0, 1), p(0, 1, 1), p(0, 1, 0)], [p(0, 1, 1), p(1, 1, 1), p(1, 1, 0), p(0, 1, 0)], [p(0, 0, 0), p(1, 0, 0), p(1, 0, 1), p(0, 0, 1)]]
        if mat: self.quads(mat, q)
        if solid: self.quads("solide", q)

    def mass(self, c, s, mat=None): self.box(mat or self.S, c, s, True)

    def taper(self, mat, c, a, h, b, solid=False):
        """Tronc de pyramide : demi-côtés a en bas, b en haut."""
        x, y, z = c; lo = [(x + i * a[0], y, z + k * a[1]) for i, k in ((-1, 1), (1, 1), (1, -1), (-1, -1))]; hi = [(x + i * b[0], y + h, z + k * b[1]) for i, k in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
        q = [[lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]] for i in range(4)] + [hi]
        self.quads(mat, q)
        if solid: self.quads("solide", q)

    def extrude(self, mat, poly, z0, z1, back=False):
        """Polygone du plan XY (trous permis) tiré de z0 à z1, face avant en z1. Une baie vitrée reçoit sa croisée, une baie de clocher ses abat-sons."""
        if mat in ("vitre", "noir") and not back:
            for g in getattr(poly, "geoms", [poly]):
                if g.geom_type == "Polygon" and not g.is_empty: self.croisee(mat, g, z1)
        for g in getattr(poly, "geoms", [poly]):
            if g.is_empty or g.geom_type != "Polygon" or g.area < 1e-4: continue
            rings = [np.array(r.coords)[:-1] for r in (g.exterior, *g.interiors)]; v = np.concatenate(rings); t = mapbox_earcut.triangulate_float64(v, np.cumsum([len(r) for r in rings]).astype(np.uint32)).reshape(-1, 3)
            a = v[t]; u, w = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]; flip = u[:, 0] * w[:, 1] - u[:, 1] * w[:, 0] < 0; t[flip] = t[flip][:, ::-1]
            self.add(mat, np.concatenate([v[t], np.full((*t.shape, 1), z1)], -1))
            if back: self.add(mat, np.concatenate([v[t[:, ::-1]], np.full((*t.shape, 1), z0)], -1))
            for k, r in enumerate(rings):
                area = (r[:, 0] * np.roll(r[:, 1], -1) - np.roll(r[:, 0], -1) * r[:, 1]).sum()
                if (area < 0) == (k == 0): r = r[::-1] # extérieur direct, trous indirects
                s = np.roll(r, -1, 0); L = lambda p, z: np.concatenate([p, np.full((len(p), 1), z)], 1)
                self.quads(mat, np.stack([L(r, z0), L(s, z0), L(s, z1), L(r, z1)], 1))

    def croisee(self, mat, g, z):
        x0, y0, x1, y1 = g.bounds; w, h = x1 - x0, y1 - y0; t = .04 + .012 * w
        if not .8 <= w <= 7 or h < 1.2 or g.area < .5 * w * h: return
        if mat == "noir":
            if y0 > 6 and w < 3.2: [self.extrude("plomb#4a4d50", rect(x0, y, x1, y + .2).intersection(g), z, z + .1) for y in np.arange(y0 + .1, y1, .42)]
            return
        n = max(1, round(w / 1.1)); k = max(1, round(h / max(.7, w * .45))); bars = [rect(x0 + w * i / n - t * (.9 if i * 2 == n else .5), y0, x0 + w * i / n + t * (.9 if i * 2 == n else .5), y1) for i in range(1, n)] + [rect(x0, y0 + h * i / k - t * .45, x1, y0 + h * i / k + t * .45) for i in range(1, k)]
        self.extrude("croisee", unary_union([g.difference(g.buffer(-t * 1.6, join_style=2))] + [b.intersection(g) for b in bars]).simplify(.004), z, z + .05)

    def lathe(self, mat, prof, seg=24, a0=0., a1=TAU, fold=None, smooth=True, squash=1.):
        """Révolution de [(rayon, hauteur)] ; fold(angle, hauteur relative) module le rayon (plis, cannelures)."""
        p = np.array(prof, float); A = np.linspace(a0, a1, seg + 1); h0, h1 = p[:, 1].min(), p[:, 1].max()
        R = p[None, :, 0] * np.ones((seg + 1, 1))
        if fold: R = R * np.array([[fold(a, (y - h0) / max(h1 - h0, 1e-6)) for y in p[:, 1]] for a in A])
        P = np.stack([R * np.sin(A)[:, None], np.broadcast_to(p[:, 1], R.shape), R * np.cos(A)[:, None] * squash], -1)
        q = np.stack([P[:-1, :-1], P[1:, :-1], P[1:, 1:], P[:-1, 1:]], 2).reshape(-1, 4, 3)
        if not smooth: return self.quads(mat, q)
        d = np.diff(p, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); sharp = [i for i in range(1, len(p) - 1) if d[i - 1] @ d[i] < .8]
        dA = np.gradient(P, axis=0) if a1 - a0 < TAU - .01 else (np.roll(P[:-1], -1, 0) - np.roll(P[:-1], 1, 0))[np.r_[0:seg, 0]]
        N = np.zeros((seg + 1, len(p) - 1, 2, 3))
        for i in range(len(p) - 1):
            for e in (0, 1):
                j = i + e; other = i - 1 if e == 0 else i + 1; dv = P[:, i + 1] - P[:, i]
                if 0 <= other < len(p) - 1 and j not in sharp: dv = dv + P[:, other + 1] - P[:, other]
                ref = np.where(np.linalg.norm(dA[:, j], axis=1, keepdims=True) > 1e-6, dA[:, j], np.stack([np.cos(A), 0 * A, -np.sin(A)], 1)); N[:, i, e] = np.cross(ref, dv)
        n = np.stack([N[:-1, :, 0], N[1:, :, 0], N[1:, :, 1], N[:-1, :, 1]], 2).reshape(-1, 4, 3); self.quads(mat, q, n)

    def ell(self, mat, c, r, seg=14):
        with self.at(*c, s=r): self.lathe(mat, [(sin(k * PI / 8), -cos(k * PI / 8)) for k in range(9)], seg)

    def rod(self, mat, a, b, r0, r1=None, seg=8):
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d)
        if L < 1e-6: return
        w = d / L; u = np.cross(w, [0, 0, 1.] if abs(w[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); v = np.cross(w, u)
        old = self.T; M = np.eye(4); M[:3, :3] = np.stack([v, w, u], 1); M[:3, 3] = a; self.T = old @ M; self.lathe(mat, [(0, 0), (r0, 0), (r1 if r1 is not None else r0, L), (0, L)], seg); self.T = old

    # --- vocabulaire classique ---
    def cornice(self, c, w, d, k=1., mat=None):
        """Moulure en saillie autour d'un bloc w × d ; hauteur 0,8 k."""
        x, y, z = c; prof = [(0, 0), (.12, .05), (.12, .2), (.3, .3), (.36, .42), (.62, .5), (.62, .68), (.7, .8), (0, .8)]; q = []
        ring = lambda o, h: [(x + i * (w / 2 + o * k), y + h * k, z + j * (d / 2 + o * k)) for i, j in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
        for (o0, h0), (o1, h1) in zip(prof, prof[1:]):
            a, b = ring(o0, h0), ring(o1, h1); q += [[a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]] for i in range(4)]
        self.quads(mat or self.S, q); self.quads(mat or self.S, [ring(0, .8)])

    def column(self, c, h, r, mat=None, flute=True, capital=1.):
        mat = mat or self.S; q = 2.6 * r
        with self.at(*c):
            self.box(mat, (0, 0, 0), (q, r * .35, q)); self.lathe(mat, [(1.28 * r, .35 * r), (1.3 * r, .5 * r), (1.1 * r, .62 * r), (1.18 * r, .78 * r), (r, .9 * r)], 16)
            self.lathe(mat, [(r, .9 * r), (r, h * .33), (.86 * r, h - 2.3 * r)], 32 if flute else 16, fold=(lambda a, t: 1 - .055 * (cos(a * 16) > 0)) if flute else None)
            self.lathe(mat, [(.95 * r, h - 2.3 * r), (.9 * r, h - 2.15 * r), (1.0 * r, h - 1.5 * r), (1.12 * r, h - 1.4 * r), (1.0 * r, h - 1.3 * r), (1.12 * r, h - .7 * r), (1.45 * r * capital, h - .35 * r)], 16, fold=lambda a, t: 1 + .09 * t * cos(a * 8)); self.box(mat, (0, h - .36 * r, 0), (q, .36 * r, q))
        self.box(None, c, (2 * r, h, 2 * r), True)

    def balustrade(self, a, b, h=1.1, mat=None, step=.42):
        """De a à b (x, y, z)."""
        mat = mat or self.S; a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); yaw = math.degrees(math.atan2(-(b - a)[2], (b - a)[0]))
        with self.at(*((a + b) / 2), yaw=yaw):
            self.box(mat, (0, 0, 0), (L, h * .16, .42)); self.box(mat, (0, h * .84, 0), (L, h * .16, .42))
            for k in range(max(2, round(L / 4)) + 1): self.box(mat, (-L / 2 + k * L / max(2, round(L / 4)), 0, 0), (.45, h * 1.04, .5))
            for k in range(int(L / step)):
                with self.at(-L / 2 + (k + .5) * L / int(L / step)): self.lathe(mat, [(.07, h * .16), (.13, h * .35), (.06, h * .62), (.1, h * .84)], 6)

    def pediment(self, c, w, h, d, mat=None, relief=0):
        """Fronton : tympan en retrait, rampants moulurés."""
        mat = mat or self.S; t = Polygon([(-w / 2, 0), (w / 2, 0), (0, h)])
        with self.at(*c):
            inner = affinity.scale(t, .84, .72, origin=(0, h * .12)); self.extrude(mat, t.difference(inner), -d / 2, d / 2); self.extrude(mat, t, -d / 2, d / 2 - .5, back=True); self.extrude(mat, affinity.scale(t, 1.05, 1.08, origin=(0, 0)).difference(affinity.scale(t, .95, .9, origin=(0, h * .06))), d / 2 - .3, d / 2 + .5)
            for k in range(relief):
                u = (k + .5) / relief * 2 - 1
                with self.at(u * w * .36, h * .13, d / 2 - .3): self.statue(h * .78 * (1 - abs(u)) + h * .1, mat)

    def carved(self, name, mat, level="fin"):
        mat = mat.replace("pierre", "sculpture") # même pierre, sans joints
        k = f"{name}_{level}"
        if k not in CARVED:
            v, f = STATUES[k + "_v"].astype(float), STATUES[k + "_f"]; t = v[f]; fn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n = np.zeros_like(v)
            for c in range(3): np.add.at(n, f[:, c], fn)
            CARVED[k] = (t, n[f])
        self.add(mat, *CARVED[k])

    def statue(self, h, mat="bronze", arm=0., kind=None):
        """Figure de tools/statues.py ; sans `kind`, une allégorie drapée, bras levé si arm > 0,7."""
        self.n = getattr(self, "n", 0) + 1; kind = kind or ("gloire" if arm > .7 else ("muse", "dame", "muse", "gloire")[self.n % 4] if arm > .3 else ("dame", "muse")[self.n % 2])
        with self.at(s=h / 1.8): self.carved(kind, mat, "fin" if h > 4.4 else "leger" if h > 2.9 else "mini")

    def horse(self, mat="bronze", rider=True):
        """Cheval au pas vers +X, 1,6 m au garrot."""
        self.carved("cheval", mat, "fin" if rider else "leger")
        if rider:
            with self.at(-.12, .55, 0, yaw=90, s=1.14): self.carved("cavalier", mat)

    def dome(self, mat, r, rise, seg=40, ribs=0, rib_mat=None, point=.0):
        """Coupole posée en y = 0 ; point > 0 la rend ogivale."""
        prof = [(r * cos(t) ** (1 - .25 * point), rise * sin(t)) for t in np.linspace(0, PI / 2 * .97, 14)]; self.lathe(mat, prof, seg)
        for k in range(ribs):
            a = k * TAU / ribs; self.lathe(rib_mat or mat, [(x + r * .025, y) for x, y in prof], 1, a - .035, a + .035, smooth=False)
            for e in (-1, 1): self.quads(rib_mat or mat, [[(x0 * sin(a + e * .035), y0, x0 * cos(a + e * .035)), ((x0 + r * .025) * sin(a + e * .035), y0, (x0 + r * .025) * cos(a + e * .035)), ((x1 + r * .025) * sin(a + e * .035), y1, (x1 + r * .025) * cos(a + e * .035)), (x1 * sin(a + e * .035), y1, x1 * cos(a + e * .035))][::e] for (x0, y0), (x1, y1) in zip(prof, prof[1:])])

    # --- murs percés ---
    def wall(self, w, h, holes, t=.8, mat=None, glass="vitre", frame=.22, y=0.):
        """Mur w × h (façade en z = 0, posé en y) percé de `holes` ; vitrage en retrait et encadrement saillant."""
        mat = mat or self.S; p = rect(-w / 2, y, w / 2, y + h); u = unary_union(holes) if holes else Polygon()
        self.extrude(mat, p.difference(u), -t, 0)
        for o in holes:
            if glass: self.extrude(glass, o.buffer(.02), -t, -t * .72)
            if frame: self.extrude(mat, o.buffer(frame, join_style=2).difference(o).intersection(p), -.05, frame * .6)

    def tracery(self, hole, w, spring, y, x, z, mat=None):
        """Remplage gothique : deux lancettes et un oculus."""
        mat = mat or self.S; a = w * .5; cut = [arch(a * .8, spring - a * .9, "ogive", x + s * w * .25, y + .2) for s in (-1, 1)] + [Point(x, y + spring + w * .12).buffer(w * .22, 10)]
        self.extrude(mat, hole.difference(unary_union(cut)), z - .18, z)

    def rose(self, r, mat=None, n=12):
        """Rosace dans le plan z = 0, centrée."""
        mat = mat or self.S; d = Point(0, 0).buffer(r, 20); cut = [Point(0, 0).buffer(r * .15, 10)]
        for k in range(n):
            a = k * TAU / n; cut.append(affinity.rotate(unary_union([Point(r * .55, 0).buffer(r * TAU / n * .22, 6), Polygon([(r * .22, -.012 * r), (r * .55, -r * TAU / n * .21), (r * .55, r * TAU / n * .21), (r * .22, .012 * r)])]), math.degrees(a), origin=(0, 0)))
        for k in range(2 * n): a = (k + .5) * PI / n; cut.append(Point(r * .84 * cos(a), r * .84 * sin(a)).buffer(r * PI / n * .40, 6))
        self.extrude(mat, d.difference(unary_union(cut)), -.5, -.2); self.extrude("vitrail", d, -.8, -.6)
        for k in range(3): self.extrude(mat, Point(0, 0).buffer(r * (1.0 + .05 * (k + 1)), 20).difference(Point(0, 0).buffer(r * (1.0 + .05 * k), 20)), -.5, .1 + .18 * k)

    def pinnacle(self, c, w, h, mat=None):
        mat = mat or self.S; x, y, z = c; self.box(mat, c, (w, h * .4, w)); self.cornice((x, y + h * .36, z), w, w, w * .22, mat); self.taper(mat, (x, y + h * .4, z), (w * .42, w * .42), h * .6, (.03, .03))
        for k in range(1, 5):
            for i, j in ((1, 1), (1, -1), (-1, 1), (-1, -1)): f = w * .42 * (1 - k / 5.5); self.box(mat, (x + i * f, y + h * (.4 + .11 * k), z + j * f), (w * .16, w * .14, w * .16))

    def buttress(self, h, d, w, mat=None, pin=0.):
        """Contrefort à ressauts : dos au mur (z = 0), saillant de d vers +Z."""
        mat = mat or self.S; p = Polygon([(0, 0), (d, 0), (d, h * .42), (d * .8, h * .48), (d * .8, h * .74), (d * .55, h * .8), (d * .55, h * .95), (0, h)])
        with self.at(yaw=-90): self.extrude(mat, affinity.scale(p, 1, 1), -w / 2, w / 2, back=True)
        if pin: self.pinnacle((0, h * .8, d * .62), w * .85, pin, mat)

    def flying(self, z0, y0, z1, y1, w=.7, mat=None):
        """Arc-boutant de la culée (z0, y0) au mur (z1, y1), dans le plan YZ."""
        n = 10; up = [(z0 + (z1 - z0) * k / n, y0 + (y1 - y0) * k / n + .9) for k in range(n + 1)]; lo = [(z0 + (z1 - z0) * k / n, y0 - 2.6 + (y1 - y0 + 1.6) * math.sqrt(max(0, 1 - (1 - k / n) ** 2))) for k in range(n + 1)]
        with self.at(yaw=-90): self.extrude(mat or self.S, Polygon(up + lo[::-1]).buffer(0), -w / 2, w / 2, back=True)

    def gable(self, mat, c, w, h, L):
        """Toit à deux pans, faîtage selon Z."""
        with self.at(*c): self.extrude(mat, Polygon([(-w / 2, 0), (w / 2, 0), (0, h)]), -L / 2, L / 2, back=True)

    def pitched(self, tile, wall, c, w, h, L, over=.35):
        """Toit débordant sur pignons maçonnés, faîtage selon Z."""
        with self.at(*c): self.extrude(wall, Polygon([(-w / 2, 0), (w / 2, 0), (0, h)]), -L / 2, L / 2, back=True); o = 2 * over * h / w; self.extrude(tile, Polygon([(-w / 2 - over, -o), (0, h), (w / 2 + over, -o), (w / 2 + over, -o + .22), (0, h + .24), (-w / 2 - over, -o + .22)]), -L / 2 - over, L / 2 + over, back=True)

    def steps(self, c, w, d, n, h=.17, mat=None):
        for k in range(n): self.box(mat or self.S, (c[0], c[1] + k * h, c[2] - k * .17), (w - k * .7, h, d - k * .34), True)

    # --- charpentes et coques ---
    def sheet(self, mat, P, smooth=True, both=False):
        """Surface tendue sur une grille (n, m, 3)."""
        P = np.asarray(P, float); du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1); N = np.cross(dv, du); c = lambda A: np.stack([A[:-1, :-1], A[:-1, 1:], A[1:, 1:], A[1:, :-1]], 2).reshape(-1, 4, 3); q, n = c(P), c(N)
        self.quads(mat, q, n if smooth else None)
        if both: self.quads(mat, q[:, ::-1], -n[:, ::-1] if smooth else None)

    def truss(self, mat, a, b, wa, wb, n, r=.12, chord=None, plates=0):
        """Poutre à section carrée de a à b (largeurs wa, wb), n panneaux croisillonnés ; plates > 0 : cornières pleines."""
        a, b = np.array(a, float), np.array(b, float); w = (b - a) / np.linalg.norm(b - a); u = np.cross([0, 0, 1.] if abs(w[2]) < .8 else [1., 0, 0], w); u /= np.linalg.norm(u); v = np.cross(w, u); C = ((-1, -1), (1, -1), (1, 1), (-1, 1)); chord = chord or r * 1.8
        P = [[a + (b - a) * k / n + (u * i + v * j) * (wa + (wb - wa) * k / n) / 2 for i, j in C] for k in range(n + 1)]
        for i in range(4):
            self.rod(mat, P[0][i], P[n][i], chord, chord * .9, 4)
            for k in range(n): j = (i + 1) % 4; self.rod(mat, P[k][i], P[k + 1][j], r, seg=4); self.rod(mat, P[k][j], P[k + 1][i], r, seg=4); self.rod(mat, P[k + 1][i], P[k + 1][j], r, seg=4)

    def ring(self, mat, r, tube, seg=64, sub=8):
        """Tore dans le plan XY."""
        t, a = np.linspace(0, TAU, seg + 1)[:, None], np.linspace(0, TAU, sub + 1)[None]; self.sheet(mat, np.stack([(r + tube * np.cos(a)) * np.cos(t), (r + tube * np.cos(a)) * np.sin(t), tube * np.sin(a) * np.ones_like(t)], -1))

    def prism(self, mat, poly, y0, y1, roof=None, solid=True):
        """Volume vertical sur plan (x, z)."""
        with self.at(0, 0, 0, pitch=-90):
            f = affinity.scale(poly, 1, -1, origin=(0, 0)); self.extrude(mat, f, y0, y1)
            if solid: self.extrude("solide", f, y0, y1)
            if roof: self.extrude(roof, f, y1 - .1, y1 + .06)

    def fins(self, mat, poly, step, y0, y1, w=.25, d=.4):
        """Meneaux verticaux posés le long d'un plan (x, z)."""
        L = poly.exterior.length; n = round(L / step)
        for k in range(n):
            a, b = poly.exterior.interpolate(k * L / n), poly.exterior.interpolate((k * L / n + .3) % L)
            with self.at(a.x, 0, a.y, yaw=math.degrees(math.atan2(-(b.y - a.y), b.x - a.x))): self.box(mat, (0, y0, 0), (w, y1 - y0, d))

    def text(self, mat, t, c, h, depth=.25):
        """Lettres en relief (hauteur h) centrées en c, face vers +Z."""
        from matplotlib.textpath import TextPath
        from matplotlib.font_manager import FontProperties
        rings = [Polygon(q) for q in TextPath((0, 0), t, size=h * 1.37, prop=FontProperties(family="DejaVu Sans", weight="bold")).to_polygons() if len(q) > 3]; g = Polygon()
        for r in sorted(rings, key=lambda r: -r.area): g = g.symmetric_difference(r.buffer(0))
        x0, _, x1, _ = g.bounds; self.extrude(mat, affinity.translate(g, c[0] - (x0 + x1) / 2, c[1]), c[2], c[2] + depth)

    def save(self, path):
        out = Glb(); solid = self.parts.pop("solide", None)
        for name, parts in (("modele", self.parts), ("solide", {"solide": solid} if solid else {})):
            prims = []
            for mat, l in parts.items():
                v = np.concatenate([a for a, _ in l]).reshape(-1, 3).astype(np.float32); n = np.concatenate([b for _, b in l]).reshape(-1, 3).astype(np.float32)
                key, idx, inv = np.unique(np.round(np.concatenate([v * 1000, n * 100], 1)).astype(np.int32), axis=0, return_index=True, return_inverse=True); prims.append((mat, v[idx], n[idx], inv.reshape(-1)))
            if prims: out.mesh(name, prims)
        out.save(path); shelter(np.concatenate([a for l in self.parts.values() for a, _ in l]), pathlib.Path(path).with_suffix(".ao")); return sum(len(a) for l in self.parts.values() for a, _ in l)


def shelter(tri, path):
    """Volume grossier de l'encombrement autour du monument : surface.gdshader y lit les creux (suie, ombre) et les arêtes lavées par la pluie."""
    lo, hi = tri.reshape(-1, 3).min(0), tri.reshape(-1, 3).max(0); step = max((hi - lo).max() / 150, .3); lo = lo - 3 * step; n = np.ceil((hi - lo) / step).astype(int) + 4
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2; k = np.ceil(area / (step * .45) ** 2).astype(int).clip(1, 200000); g = np.random.default_rng(1); a, b = g.random((2, k.sum())); f = a + b > 1; a[f], b[f] = 1 - a[f], 1 - b[f]
    t = np.repeat(tri, k, 0); p = t[:, 0] + (t[:, 1] - t[:, 0]) * a[:, None] + (t[:, 2] - t[:, 0]) * b[:, None]; v = np.zeros(n, np.float32); v[tuple(((p - lo) / step).astype(int).T)] = 1
    v = ndimage.gaussian_filter(v, 1.25, mode="constant"); path.write_bytes(np.array([*lo, step], np.float32).tobytes() + n.astype(np.int32).tobytes() + (v.transpose(2, 1, 0) * 510).clip(0, 255).astype(np.uint8).tobytes())


class Glb:
    def __init__(self): self.bin, self.views, self.acc, self.meshes, self.mats = b"", [], [], [], []

    def put(self, a, kind, comp, bounds=False):
        b = a.tobytes(); self.views.append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(b)}); self.bin += b + b"\0" * (-len(b) % 4); d = {"bufferView": len(self.views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if bounds: d |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
        self.acc.append(d); return len(self.acc) - 1

    def mesh(self, name, prims):
        p = []
        for mat, v, n, i, *uv in prims:
            p.append({"attributes": {"POSITION": self.put(v, "VEC3", 5126, True), "NORMAL": self.put(n, "VEC3", 5126)}, "indices": self.put(i.astype(np.uint32), "SCALAR", 5125)})
            if uv: p[-1]["attributes"]["TEXCOORD_0"] = self.put(uv[0], "VEC2", 5126)
            if mat != "solide": self.mats.append({"name": mat}); p[-1]["material"] = len(self.mats) - 1
        self.meshes.append({"name": name, "primitives": p})

    def save(self, path):
        doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(self.meshes)))}], "nodes": [{"name": m["name"], "mesh": i} for i, m in enumerate(self.meshes)], "meshes": self.meshes, "materials": self.mats, "accessors": self.acc, "bufferViews": self.views, "buffers": [{"byteLength": len(self.bin)}]}
        js = json.dumps(doc).encode(); js += b" " * (-len(js) % 4); pathlib.Path(path).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(self.bin)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(self.bin), 0x004E4942) + self.bin)


def arch(w, spring, kind="plein", x=0., y=0.):
    """Baie de largeur w, naissance à `spring` : plein cintre, ogive ou rect."""
    a = w / 2
    if kind == "rect": return rect(x - a, y, x + a, y + spring)
    if kind == "plein": top = [(x + a * cos(t), y + spring + a * sin(t)) for t in np.linspace(0, PI, 17)]
    else: r = w * .95; m = math.acos((r - a) / r); top = [(x + a - r + r * cos(t), y + spring + r * sin(t)) for t in np.linspace(0, m, 9)] + [(x - a + r - r * cos(t), y + spring + r * sin(t)) for t in np.linspace(m, 0, 9)[1:]]
    return Polygon([(x - a, y), (x + a, y)] + top)


# --- églises gothiques ----------------------------------------------------------------------------

def gothic(stone, L, W, nave_h, tower_h, spires=0., fleche=0., towers=(1, 1), transept_spires=0., roof_h=11., stubby=False, front=None):
    """L × W hors tout ; façade en -X une fois tourné. towers : hauteur relative des tours gauche et droite."""
    m = Model(stone); tw = W * .30; cw = W - 2 * tw; nw = cw + 1.5; n = max(5, round(L * .58 / 6.4)); aisle_h = nave_h * .46
    with m.at(yaw=-90):
        zf = L / 2 - 3 # plan de façade
        if front:
            with m.at(z=zf): front(m, W, nave_h, tower_h)
        else:
            with m.at(z=zf):
                for i, k in enumerate(towers): # tours
                    s = -1 if i == 0 else 1; H = tower_h * k; X = s * (cw / 2 + tw / 2); m.box(None, (X, 0, -tw / 2), (tw, H, tw), True); m.box("noir", (X, .5, -tw / 2), (tw - 2.6, H - 2, tw - 2.6))
                    lv = [(0, nave_h * .42), (nave_h * .42, nave_h * .36), (nave_h * .78, nave_h * .24)] + ([(nave_h * 1.02, H - nave_h * 1.02)] if H > nave_h * 1.1 else [])
                    for f in range(4):
                        with m.at(X, 0, -tw / 2, yaw=90 * f), m.at(z=tw / 2):
                            for j, (y, h) in enumerate(lv):
                                holes = []
                                if j == 0 and f: holes = [arch(tw * .18, h * .5, "ogive", x, y + h * .2) for x in (-tw * .2, tw * .2)]
                                elif j == 1: holes = [arch(tw * .23, h * .58, "ogive", x, y + h * .12) for x in (-tw * .17, tw * .17)]
                                elif j == 2: holes = [arch(tw * .10, h * .5, "ogive", -tw * .36 + q * tw * .18, y + h * .15) for q in range(5)]
                                elif j == 3: holes = [arch(tw * .27, h * .70, "ogive", x, y + h * .08) for x in (-tw * .2, tw * .2)]
                                m.wall(tw, h, holes, 1.3, glass="vitrail" if j == 1 else "noir", frame=.35, y=y)
                                if j == 3: # abat-sons
                                    for x in (-tw * .2, tw * .2):
                                        for q in range(int(h * .66 / 1.1)): m.box("ardoise", (x, y + h * .1 + q * 1.1, -.7), (tw * .26, .12, .8))
                            for y, h in lv[1:]: m.box(m.S, (0, y - .3, .1), (tw + .5, .6, .7))
                            m.balustrade((-tw / 2, H, 0), (tw / 2, H, 0), 1.6, step=.6)
                    for a in (-1, 1): # contreforts d'angle et pinacles
                        for b in (-1, 1):
                            P = (X + a * (tw / 2 - .2), 0, -tw / 2 + b * (tw / 2 - .2)); m.box(m.S, P, (2.6, H * .55, 2.6)); m.box(m.S, (P[0], H * .55, P[2]), (2.1, H * .45, 2.1)); m.pinnacle((P[0], H, P[2]), 1.9, 6.5)
                    if spires:
                        with m.at(X, H, -tw / 2): m.lathe(m.S, [(tw * .42, 0), (tw * .36, spires * .15), (.12, spires)], 8, smooth=False)
                    else: m.taper("ardoise", (X, H, -tw / 2), (tw * .46, tw * .46), 3, (.3, .3))
                with m.at(z=-1.2): # travée centrale : portail, galerie, rosace, pignon
                    r = cw * .40; ry = nave_h * .64; m.wall(cw, nave_h, [Point(0, ry).buffer(r, 20)], 1.6, glass=None, frame=0)
                    with m.at(y=ry): m.rose(r, n=12)
                    for q in range(int(cw / 1.7)): x = -cw / 2 + (q + .5) * cw / int(cw / 1.7); m.extrude(m.S, arch(1.6, 2.2, "ogive", x, nave_h * .40).difference(arch(1.1, 2.0, "ogive", x, nave_h * .40)), -.1, .35)
                    for q in range(int(cw / 1.7)):
                        with m.at(-cw / 2 + (q + .5) * cw / int(cw / 1.7), nave_h * .40, .15): m.statue(2.6, m.S, kind="roi")
                    m.balustrade((-cw / 2, nave_h * .94, .3), (cw / 2, nave_h * .94, .3), 1.5, step=.6); m.extrude(m.S, Polygon([(-cw / 2, nave_h), (cw / 2, nave_h), (0, nave_h + roof_h)]), -1.2, 0); m.box(None, (0, 0, -1), (cw, nave_h, 2), True)
                for x, w in ((0, cw * .62), (-(cw + tw) / 2, tw * .52), ((cw + tw) / 2, tw * .52)):
                    with m.at(z=.85 if x else -.3): portal(m, x, w, nave_h * (.37 if x == 0 else .33))
        m.steps((0, 0, zf + 3.4), W + 2, 7.6, 4, .16)
        z1 = zf - tw; Ln = L * .80 - tw; b = Ln / n; zt = z1 - Ln * .60 # nef, bas-côtés
        m.box(None, (0, 0, z1 - Ln / 2), (nw, nave_h, Ln), True); m.box(None, (0, 0, z1 - Ln / 2), (W * .86, aisle_h, Ln), True); m.box("noir", (0, .4, z1 - Ln / 2), (nw - 2.4, nave_h - 1, Ln - 1)); m.gable("ardoise", (0, nave_h, z1 - Ln / 2 + 1), nw + 1.2, roof_h, Ln + tw + 1)
        hw = W * .43 # demi-largeur des bas-côtés
        for s in (-1, 1):
            m.taper("ardoise", (s * (nw / 2 + (hw - nw / 2) / 2), aisle_h, z1 - Ln / 2), ((hw - nw / 2) / 2 + .3, Ln / 2), 2.4, ((hw - nw / 2) / 2 * .2, Ln / 2))
            for k in range(n):
                z = z1 - (k + .5) * b
                with m.at(s * hw, 0, z, yaw=90 * s): w = b * .5; o = arch(w, aisle_h * .52, "ogive", 0, aisle_h * .16); m.wall(b, aisle_h, [o], 1., glass="vitrail", frame=.25); m.tracery(o, w, aisle_h * .52, aisle_h * .16, 0, -.4)
                with m.at(s * nw / 2, 0, z, yaw=90 * s): w = b * .62; h = nave_h - aisle_h; o = arch(w, h * .52, "ogive", 0, aisle_h + h * .16); m.wall(b, h, [o], 1., glass="vitrail", frame=.25, y=aisle_h); m.tracery(o, w, h * .52, aisle_h + h * .16, 0, -.4); m.balustrade((-b / 2, nave_h, .2), (b / 2, nave_h, .2), 1.2, step=.7)
            for k in range(n + 1):
                z = z1 - k * b
                with m.at(s * hw, 0, z, yaw=90 * s): m.buttress(aisle_h * 1.45, W * .10, 1.3, pin=6.5); m.flying(W * .03, aisle_h * 1.18, -(hw - nw / 2), nave_h * .84, .8)
        tl = W * 1.04; td = b * 1.9 # transept
        m.box(None, (0, 0, zt), (tl, nave_h, td), True)
        with m.at(0, nave_h, zt, yaw=90): m.gable("ardoise", (0, 0, 0), td + .8, roof_h, tl - 1)
        for s in (-1, 1):
            with m.at(s * tl / 2, 0, zt, yaw=90 * s):
                r = td * .36; ry = nave_h * .66; m.wall(td, nave_h, [Point(0, ry).buffer(r, 20)] + [arch(td * .11, nave_h * .10, "ogive", -td * .33 + q * td * .165, nave_h * .38) for q in range(5)], 1.6, glass="vitrail", frame=.2)
                with m.at(y=ry): m.rose(r, n=12)
                portal(m, 0, td * .42, nave_h * .33, 3); m.extrude(m.S, Polygon([(-td / 2, nave_h), (td / 2, nave_h), (0, nave_h + roof_h)]).difference(Point(0, nave_h + roof_h * .36).buffer(td * .1, 10)), -1.2, 0); m.extrude("vitrail", Point(0, nave_h + roof_h * .36).buffer(td * .11, 10), -1., -.6)
                for a in (-1, 1): m.box(m.S, (a * td / 2, 0, -1), (2.4, nave_h * 1.02, 2.8)); m.pinnacle((a * td / 2, nave_h, -1), 2., 8)
            for a in (-1, 1):
                with m.at(s * (tl / 2 - (tl - nw) / 4), 0, zt + a * td / 2, yaw=0 if a > 0 else 180): w = (tl - nw) / 2; m.wall(w, nave_h, [arch(w * .4, nave_h * .34, "ogive", 0, nave_h * .42)], 1., glass="vitrail")
            if transept_spires and s < 0:
                for a in (-1, 1):
                    P = (s * (tl / 2 - 4), 0, zt + a * (td / 2 + 2)); m.box(m.S, P, (7.5, nave_h * 1.5, 7.5), True)
                    for f in range(4):
                        with m.at(*P, yaw=90 * f), m.at(z=3.76): [m.extrude("noir", arch(1.5, nave_h * .3, "ogive", x, nave_h * 1.05), -.1, .05) for x in (-1.5, 1.5)]; [m.extrude(m.S, arch(2.1, nave_h * .3, "ogive", x, nave_h * 1.05 - .2).difference(arch(1.5, nave_h * .3, "ogive", x, nave_h * 1.05)), 0, .35) for x in (-1.5, 1.5)]
                    [m.pinnacle((P[0] + i * 3.4, nave_h * 1.5, P[2] + j * 3.4), 1.3, 6) for i in (-1, 1) for j in (-1, 1)]
                    with m.at(P[0], nave_h * 1.5, P[2]): m.lathe(m.S, [(3.4, 0), (2.9, transept_spires * .12), (.1, transept_spires)], 8, smooth=False)
            if stubby:
                P = (s * (tl / 2 - 3.5), 0, zt); m.box(m.S, P, (8, nave_h * 1.32, 8), True); m.cornice((P[0], nave_h * 1.3, P[2]), 8, 8, 1.2)
                for f in range(4):
                    with m.at(*P, yaw=90 * f), m.at(z=4.02): [m.extrude("noir", arch(1.7, nave_h * .14, "ogive", x, nave_h * 1.06), -.1, .06) for x in (-1.7, 1.7)]
        za = z1 - Ln; R = nw / 2 # chevet
        with m.at(z=za, yaw=180):
            N = 7
            for k in range(N):
                a = -PI / 2 + (k + .5) * PI / N; w = 2 * R * math.tan(PI / N / 2) * 1.02; wo = 2 * hw * math.tan(PI / N / 2) * 1.02
                with m.at(yaw=math.degrees(a)):
                    with m.at(z=R): h = nave_h - aisle_h; o = arch(w * .55, h * .52, "ogive", 0, aisle_h + h * .16); m.wall(w, h, [o], .8, glass="vitrail", y=aisle_h)
                    with m.at(z=hw): o = arch(wo * .42, aisle_h * .5, "ogive", 0, aisle_h * .18); m.wall(wo, aisle_h, [o], .8, glass="vitrail"); m.tracery(o, wo * .42, aisle_h * .5, aisle_h * .18, 0, -.35)
                with m.at(yaw=math.degrees(a - PI / N / 2)), m.at(z=hw): m.buttress(aisle_h * 1.45, W * .10, 1.2, pin=6.5); m.flying(W * .03, aisle_h * 1.18, -(hw - R), nave_h * .84, .7)
            m.lathe("ardoise", [(hw, aisle_h), (R, aisle_h + 2.4)], N, -PI / 2, PI / 2, smooth=False); m.lathe("ardoise", [(R + .6, nave_h), (0, nave_h + roof_h)], N, -PI / 2, PI / 2, smooth=False); m.box(None, (0, 0, R * .4), (hw * 1.5, aisle_h, R * .9), True)
        if fleche:
            with m.at(0, nave_h + roof_h * .6, zt):
                H = fleche - nave_h - roof_h * .6; m.lathe("plomb", [(2.6, 0), (2.6, H * .16), (3.0, H * .18), (2.2, H * .2), (2.2, H * .36), (2.7, H * .38), (1.7, H * .42), (.08, H)], 8, smooth=False)
                for k in range(8):
                    with m.at(yaw=45 * k + 22.5), m.at(z=2.45, y=H * .36): m.taper("plomb", (0, 0, 0), (.35, .35), H * .14, (.03, .03))
                m.ell("or", (0, H + .5, 0), (.35, .5, .35))
    return m


def portal(m, x, w, h, orders=5, gable=True, kind="ogive", bay=0.):
    """Portail ébrasé : voussures en retrait à figures, statues-colonnes, tympan sculpté, vantaux ferrés ; mur jusqu'à 1,5 m en avant."""
    sp = h * (.52 if kind == "ogive" else .62)
    with m.at(x):
        full = arch(w * 1.42, sp, kind); m.extrude(m.S, (Polygon([(-w * .8, 0), (w * .8, 0), (w * .8, sp * 1.3), (0, h * 1.34), (-w * .8, sp * 1.3)]) if gable else rect(-bay / 2, 0, bay / 2, 15.4)).difference(full), -.6, 1.5)
        for k in range(orders):
            a, b = 1.42 - k * .42 / orders, 1.42 - (k + 1) * .42 / orders; z = 1.25 - k * 1.7 / orders; ring = arch(w * a, sp, kind).difference(arch(w * (b + .02), sp, kind)); m.extrude(m.S, ring, -.8, z); m.extrude(m.S, arch(w * (b + .07), sp, kind).difference(arch(w * (b + .02), sp, kind)), z - .1, z + .14)
            for s in (-1, 1):
                q = s * w * (a + b) / 4
                with m.at(q, sp * .30, z + .18): m.box(m.S, (0, -.35, 0), (w * .06, .35, w * .06)); m.statue(sp * .62, m.S, kind=("saint", "dame", "roi", "saint", "muse")[(k + s) % 5]); m.box(m.S, (0, sp * .64, 0), (w * .07, sp * .06, w * .07))
                m.rod(m.S, (q, 0, z), (q, sp * .26, z), w * .025, seg=8)
            if kind == "ogive": # figures dans les voussures
                R = w * (a + b) / 2 * .95; c = w * (a + b) / 4 - R
                for s in (-1, 1):
                    for t in np.linspace(.12, .92, 5): M = math.acos(-c / R) * t; m.ell(m.S, (s * (c + R * cos(M)), sp + R * sin(M), z + .1), (w * .025, w * .045, .14), 6)
        inner = arch(w, sp, kind); lint = sp * .92; m.extrude(m.S, inner.intersection(rect(-w, lint, w, h * 2)), -.8, -.42); m.box(m.S, (0, lint, -.4), (w, h * .045, .3)); m.extrude("bois", inner.intersection(rect(-w, 0, w, lint)), -.8, -.55); m.box(m.S, (0, 0, -.4), (w * .09, lint, .45))
        with m.at(0, lint * .32, -.1): m.statue(lint * .6, m.S, kind="vierge")
        for s in (-1, 1): # ferrures
            for q in range(3): m.box("fer", (s * w * .27, lint * (.18 + .3 * q), -.54), (w * .38, .1, .05)); [m.box("fer", (s * w * (.12 + .1 * e), lint * (.12 + .3 * q), -.54), (.06, lint * .14, .05)) for e in range(4)]
        for q in range(7):
            with m.at((q - 3) * w * .115, lint + h * .05, -.32): m.statue(h * .32 * (1 - abs(q - 3) * .2), m.S, kind="roi" if q == 3 else ("ange", "saint")[q % 2])
        if gable: [m.box(m.S, ((k % 2 * 2 - 1) * w * .8 * (1 - k // 2 / 4), sp * 1.3 + (h * 1.34 - sp * 1.3) * (k // 2 / 4), 1.4), (.35, .6, .35)) for k in range(8)]


def lancet(m, x, y, w, h, back="noir", steps=3, louvres=False, z=0.):
    """Baie profonde à colonnettes et archivoltes étagées, posée dans un trou de largeur w (naissance à h)."""
    for k in range(steps):
        a, b = w * (1 - .11 * k), w * (1 - .11 * (k + 1)); m.extrude(m.S, arch(a, h, "ogive", x, y).difference(arch(b, h, "ogive", x, y - .1)), z - 1.4, z - .25 - .32 * k); [m.rod(m.S, (x + e * (a + b) / 4, y, z - .12 - .32 * k), (x + e * (a + b) / 4, y + h, z - .12 - .32 * k), w * .028, seg=6) for e in (-1, 1)]
    m.extrude(back, arch(w, h, "ogive", x, y), z - 1.5, z - 1.3)
    if louvres: [m.box("ardoise", (x, y + .6 + q * 1.15, z - .9), (w * .7, .14, .9)) for q in range(int((h + w * .4) / 1.15))]


def front_paris(m, W, nave_h, H):
    """Façade de Notre-Dame : trois portails, galerie des 28 rois, rose, grande galerie ajourée, tours à longues baies jumelles."""
    tw = W * .325; cw = W - 2 * tw; S = m.S; X = [-(cw + tw) / 2, 0, (cw + tw) / 2]; piers = [-W / 2 + 1.1, -cw / 2, cw / 2, W / 2 - 1.1]
    for x in X[::2]: m.box(None, (x, 0, -tw / 2), (tw, H, tw), True); m.box("noir", (x, 45, -tw / 2), (tw - 3.4, H - 46.5, tw - 3.4))
    m.box(S, (0, 0, -2.6), (W, 21, 3.4), True); m.box(S, (0, 21, -3.6), (W, 14, 3.2), True); m.box(S, (0, 0, .5), (W, .5, 2.4))
    for x, w, h in zip(X, (5.9, 6.7, 5.9), (12.4, 13.6, 12.4)): portal(m, x, w, h, 5, gable=False, bay=cw if x == 0 else tw)
    m.box(S, (0, 15.3, .2), (W, 1., 2.6)); m.cornice((0, 15.6, 0), W, 2.6, .8)
    for k in range(28): # les rois
        x = -W / 2 + 1.6 + (k + .5) * (W - 3.2) / 28; m.extrude(S, rect(x - .72, 16.2, x + .72, 20.8).difference(arch(1.12, 3.1, "ogive", x, 16.2)), .55, 1.25); m.rod(S, (x - .7, 16.2, 1.1), (x - .7, 19.4, 1.1), .11, seg=6)
        with m.at(x, 16.3, .45): m.statue(3.3, S, kind="roi")
    m.box(S, (0, 20.8, .1), (W, .8, 2.6)); m.balustrade((-W / 2, 21.6, 1.2), (W / 2, 21.6, 1.2), 1.3, step=.55)
    with m.at(0, 21.6, .6): m.statue(4.4, S, kind="vierge")
    for e in (-1, 1):
        with m.at(e * 2.3, 21.6, .5): m.statue(3.6, S, kind="ange")
    r = cw * .315; y = 28.3; m.wall(cw, 14, [Point(0, y).buffer(r * 1.02, 20)], 1.4, glass=None, frame=0, y=21) # étage de la rose
    m.box("noir", (0, 21.4, -1.6), (cw - .6, 13.4, .2)); m.extrude(S, arch(cw * .84, 5.8, "plein", 0, 21).difference(arch(cw * .78, 5.8, "plein", 0, 21)), -.1, .5)
    with m.at(y=y): m.rose(r, n=12)
    for x in X[::2]:
        w = tw * .30; big = arch(tw * .74, 2.8, "ogive", x, 22); m.extrude(S, rect(x - tw / 2, 21, x + tw / 2, 35).difference(big), -1., 0); m.extrude(S, arch(tw * .80, 2.6, "ogive", x, 22).difference(big), -.1, .45); m.extrude(S, big.difference(unary_union([arch(w, 4.8, "ogive", x + e * tw * .18, 22) for e in (-1, 1)] + [Point(x, 31.4).buffer(tw * .10, 12)])), -1.6, -.7); m.extrude("noir", Point(x, 31.4).buffer(tw * .11, 12), -1.8, -1.4); [lancet(m, x + e * tw * .18, 22, w, 4.8, "vitrail", 2, z=-.6) for e in (-1, 1)]
        for f in (90, 180, -90): # autres faces des tours, sous la galerie
            with m.at(x, 0, -tw / 2, yaw=f), m.at(z=tw / 2): m.wall(tw, 35, [arch(tw * .16, 8, "ogive", e * tw * .2, 22) for e in (-1, 1)], 1.2, glass="vitrail")
    for p in piers: # contreforts et niches
        m.box(S, (p, 0, .9), (2.2, 15.4, 2.2)); m.box(S, (p, 21, .4), (2., 14, 1.4)); m.box(S, (p, 35, .1), (1.8, 9.4, 1.))
        with m.at(p, 6.4, 2.1): m.box(S, (0, -.8, 0), (1.4, .8, 1.)); m.statue(3.2, S, kind="saint"); m.taper(S, (0, 3.7, 0), (.7, .5), 2.4, (.05, .05))
    m.cornice((0, 34.4, -.6), W, 2.4, 1.) # grande galerie : colonnettes jumelées et arcs entrelacés, à jour au centre
    def gallery(w, n):
        for k in range(n):
            x = -w / 2 + (k + .5) * w / n; b = w / n; m.extrude(S, rect(x - b / 2, 40.2, x + b / 2, 43.9).difference(arch(b * .78, 1.1, "ogive", x, 40)).difference(Point(x + b / 2, 42.9).buffer(b * .24, 8)).difference(Point(x - b / 2, 42.9).buffer(b * .24, 8)), -.35, .1)
            for z in (.0, -.75): m.rod(S, (x - b / 2, 35.4, z), (x - b / 2, 40.3, z), .13, seg=7); m.box(S, (x - b / 2, 40., z), (.42, .4, .42))
    with m.at(z=.7): gallery(W, 26)
    for x in X[::2]:
        for f in (90, 180, -90):
            with m.at(x, 0, -tw / 2, yaw=f), m.at(z=tw / 2): gallery(tw, 8)
        m.box(S, (x, 35, -tw / 2), (tw - 2.2, 9, tw - 2.2))
    m.box(S, (0, 43.8, .2), (W + .6, .9, 1.8)); m.balustrade((-W / 2, 44.7, .7), (W / 2, 44.7, .7), 1.4, step=.5)
    for k in range(13): m.rod(S, (-W / 2 + k * W / 12, 45.8, .9), (-W / 2 + k * W / 12, 46.7, 1.5), .28, .12, 6) # chimères
    for x in X[::2]: # beffrois
        h = H - 44.7
        for f in range(4):
            with m.at(x, 0, -tw / 2, yaw=90 * f), m.at(z=tw / 2 - .4):
                w = tw * .27; o = [arch(w, h * .72, "ogive", e * tw * .19, 46) for e in (-1, 1)]; m.wall(tw - 1, h, o, 1.2, glass=None, frame=.3, y=44.7); [lancet(m, e * tw * .19, 46, w, h * .72, "noir", 3, True) for e in (-1, 1)]; m.extrude(S, unary_union([arch(w * 1.32, h * .72, "ogive", e * tw * .19, 46) for e in (-1, 1)]).difference(unary_union([arch(w * 1.16, h * .72, "ogive", e * tw * .19, 46) for e in (-1, 1)])), -.05, .28)
                m.box(S, (0, H - 1.6, 0), (tw, .7, .9)); [m.box(S, (-tw / 2 + (k + .5) * tw / 16, H - 1.1, .35), (.4, .55, .5)) for k in range(16)]; m.balustrade((-tw / 2, H - .4, .2), (tw / 2, H - .4, .2), 1.5, step=.5)
        for a in (-1, 1):
            for b in (-1, 1): P = (x + a * (tw / 2 - .9), 44.7, -tw / 2 + b * (tw / 2 - .9)); m.box(S, P, (2.3, h, 2.3)); [m.box(S, (P[0] + a * 1.15, 47 + q * 1.5, P[2] + b * 1.15), (.35, .5, .35)) for q in range(int(h / 1.5) - 1)]
        m.taper("plomb", (x, H - .6, -tw / 2), (tw * .46, tw * .46), 1.6, (.4, .4))


def front_nantes(m, W, nave_h, H):
    """Cathédrale de Nantes : trois grands portails, immense verrière flamboyante, tours blanches carrées en terrasse, lignes verticales."""
    tw = W * .335; cw = W - 2 * tw; S = m.S; X = (-(cw + tw) / 2, (cw + tw) / 2)
    for x in X: m.box(None, (x, 0, -tw / 2), (tw, H, tw), True); m.box("noir", (x, .5, -tw / 2), (tw - 3, H - 2, tw - 3))
    m.box(S, (0, 0, -3), (cw + 1, 18, 3), True)
    portal(m, 0, cw * .62, 15.5, 6); 
    with m.at(z=.85): [portal(m, x, tw * .50, 12.5, 5) for x in X]
    big = arch(cw * .72, 11.5, "ogive", 0, 20); m.wall(cw, 25, [big], 1.6, glass="vitrail", y=18) # verrière
    m.extrude(S, arch(cw * .84, 11.5, "ogive", 0, 19.6).difference(big), -.1, .6); flames = [arch(cw * .72 / 6 * .78, 9.6, "ogive", (k - 2.5) * cw * .72 / 6, 20.2) for k in range(6)] + [affinity.rotate(affinity.scale(Point(dx * cw * .1, 33.4 + dy).buffer(1., 8), .62, 1.25), dx * -16) for dx, dy in ((-2, 0), (-1, .5), (0, .2), (1, .5), (2, 0), (-1, 3.), (0, 3.2), (1, 3.), (0, 5.8))]
    m.extrude(S, big.difference(unary_union(flames)), -.9, -.5); m.balustrade((-cw / 2, 18, .8), (cw / 2, 18, .8), 1.4, step=.5); m.cornice((0, 42.2, -.8), cw, 1.6, .9); m.balustrade((-cw / 2, 43, 0), (cw / 2, 43, 0), 1.4, step=.5)
    g = Polygon([(-cw / 2, 43), (cw / 2, 43), (0, 54)]); m.extrude(S, g.difference(Point(0, 47).buffer(1.5, 12)), -3.4, -2.6); m.extrude("vitrail", Point(0, 47).buffer(1.6, 12), -3.3, -3.); [m.box(S, (e * cw / 2 * (1 - k / 7), 43 + 11 * k / 7, -3), (.45, .8, .45)) for k in range(8) for e in (-1, 1)]
    for x in X:
        for f in range(4):
            with m.at(x, 0, -tw / 2, yaw=90 * f), m.at(z=tw / 2):
                w = tw * .21; lv = ((18, 19, 11.5), (39, H - 39, H - 48.5)); m.wall(tw, 18, [] if f == 0 else [arch(w, 7.5, "ogive", e * tw * .17, 5) for e in (-1, 1)], 1.2, glass="vitrail")
                for i, (y, h, sp) in enumerate(lv):
                    m.wall(tw, h, [arch(w, sp, "ogive", e * tw * .16, y + 2.6) for e in (-1, 1)], 1.3, glass=None, frame=.25, y=y); [lancet(m, e * tw * .16, y + 2.6, w, sp, "vitrail" if i == 0 else "noir", 3, i == 1) for e in (-1, 1)]
                    big = arch(tw * .62, sp, "ogive", 0, y + 2.3); m.extrude(S, arch(tw * .68, sp, "ogive", 0, y + 2.3).difference(big), -.05, .55); m.box(S, (0, y - .4, .2), (tw + .6, .8, 1.)); m.balustrade((-tw / 2, y + .4, .6), (tw / 2, y + .4, .6), 1.2, step=.5)
                m.box(S, (0, 37, 0), (tw, 2, .6))
                for e in (-1, 1): # faisceaux verticaux et niches
                    for q, d in ((.47, 2.), (.385, 1.1)): m.box(S, (e * tw * q, 0, d / 2 - .1), (1.5 if d > 1.5 else .9, H * .97, d)); [m.box(S, (e * tw * q, y, d - .1), (1.8 if d > 1.5 else 1.1, .5, .5)) for y in (18, 28, 38, 49)]
                    for y in (8.5, 21, 41):
                        with m.at(e * tw * .47, y, 2.1): m.box(S, (0, -.7, 0), (1.2, .7, .9)); m.statue(2.7, S, kind="saint" if y < 20 else "dame"); m.taper(S, (0, 3., 0), (.6, .5), 3.2, (.04, .04))
                m.box(S, (0, H - 1, .2), (tw + 1, 1., 1.4)); m.balustrade((-tw / 2, H, .5), (tw / 2, H, .5), 1.7, step=.5)
        m.box("plomb", (x, H - .4, -tw / 2), (tw - 1, .5, tw - 1)); [m.pinnacle((x + a * tw * .48, H, -tw / 2 + b * tw * .48), 1.5, 3.6) for a in (-1, 1) for b in (-1, 1)]


def notre_dame(): return gothic("pierre#d8ccb2", 124, 46, 35, 69, fleche=96, front=front_paris)
def cathedrale_nantes(): return gothic("pierre#ebe6d8", 108, 41, 37.5, 63, roof_h=12, front=front_nantes)
def cathedrale_bordeaux(): return gothic("pierre#dfd0ac", 120, 40, 29, 31, transept_spires=38, towers=(1, 1), roof_h=9)
def saint_jean(): return gothic("pierre#d8c6a8", 82, 38, 32, 44, stubby=True)
def basilique(): return gothic("pierre#dbcfb4", 108, 40, 29, 58, towers=(.53, 1))


# --- Paris ----------------------------------------------------------------------------------------

def arc():
    m = Model("pierre#d8ccb0"); W, D, H = 45., 22., 49.5; big = arch(14.6, 21.9); small = arch(8.4, 14.5)
    for f in (0, 180):
        with m.at(yaw=f), m.at(z=D / 2):
            m.extrude(m.S, rect(-W / 2, 0, W / 2, 36).difference(big), -6.8, 0); m.extrude(m.S, rect(-7.4, 21, 7.4, 36).difference(big), -D / 2, -6.7); [m.extrude(m.S, arch(14.6 + 1.6, 21.9).difference(big).intersection(rect(-20, 21.5, 20, 40)), -.1, .35)]
            for s in (-1, 1): # groupes sculptés, renommées, bas-reliefs
                with m.at(s * 14.9, 4.5, .2):
                    m.box(m.S, (0, -4.5, .8), (9.5, 4.3, 2.2)); m.extrude(m.S, rect(-4.4, 0, 4.4, 11.5), -.2, .25)
                    for k in range(7):
                        with m.at((k - 3) * 1.15, .2 + 1.2 * (k % 2), .7 + .3 * (k % 2), yaw=(k - 3) * 9): m.statue(5. + 1.2 * ((k * 5) % 3), m.S, kind=("heros", "gloire", "muse", "heros", "saint", "gloire", "heros")[k])
                    with m.at(0, 6.2, .9): m.statue(5.8, m.S, kind="victoire")
                    m.extrude(m.S, rect(-4.4, 14.5, 4.4, 20.), -.1, .22)
                    for k in range(9):
                        with m.at((k - 4) * .95, 14.8, .3): m.statue(4.2, m.S)
                with m.at(s * 8.4, 24.4, .1, roll=-s * 24): m.statue(5., m.S, kind="victoire")
            m.extrude(m.S, rect(-W / 2, 33.2, W / 2, 36.0), -.1, .3)
            for k in range(46):
                with m.at(-W / 2 + (k + .5) * W / 46, 33.4, .3): m.statue(2.3, m.S)
            for k in range(16): m.extrude(m.S, Point(-W / 2 + (k + .5) * W / 16, 43.7).buffer(1.05, 10), -.1, .3); m.box(m.S, (-W / 2 + k * W / 16, 41.8, 0), (.5, 4.4, .6))
        with m.at(yaw=f + 90), m.at(z=W / 2):
            m.extrude(m.S, rect(-D / 2, 0, D / 2, 36).difference(small), -15.2, 0); m.extrude(m.S, arch(9.8, 14.5).difference(small).intersection(rect(-9, 14, 9, 30)), -.1, .35); m.extrude(m.S, rect(-D / 2, 33.2, D / 2, 36.), -.1, .3)
            for k in range(22):
                with m.at(-D / 2 + (k + .5), 33.4, .3): m.statue(2.3, m.S)
            for k in range(8): m.extrude(m.S, Point(-D / 2 + (k + .5) * D / 8, 43.7).buffer(1.05, 10), -.1, .3)
    m.box(m.S, (0, 29.4, 0), (14.7, 7, D - 13)); m.box(m.S, (0, 36, 0), (W - .6, 11, D - .6)); m.cornice((0, 36, 0), W, D, 2.2); m.cornice((0, 46.2, 0), W - .6, D - .6, 1.6); m.box(m.S, (0, 47.3, 0), (W - 1.4, 2.2, D - 1.4))
    for a in (-1, 1):
        for b in (-1, 1): m.box(None, (a * 14.9, 0, b * 7.6), (15.2, 30, 6.8), True)
    m.box(None, (0, 30, 0), (W, 19, D), True); return m


def lantern(m, r, h, mat, top="or", n=8):
    """Lanternon à colonnettes, coiffe et boule."""
    m.lathe(mat, [(r * 1.25, 0), (r * 1.25, h * .06)], 20); m.lathe("noir", [(r * .72, 0), (r * .72, h * .5)], 12)
    for k in range(n): a = k * TAU / n; m.rod(mat, (r * sin(a), h * .05, r * cos(a)), (r * sin(a), h * .48, r * cos(a)), r * .13, seg=6)
    m.lathe(mat, [(r * 1.2, h * .48), (r * 1.25, h * .55), (r * .95, h * .57), (r * .7, h * .7), (r * .2, h * .82), (.06 * r, h)], 20); m.ell(top, (0, h, 0), (r * .22,) * 3)


def drum(m, r, h, n, mat=None, col=.45, gap=1.25, windows=True):
    """Tambour : mur percé de baies, colonnade libre, entablement."""
    mat = mat or m.S; m.lathe(mat, [(r, 0), (r, h)], 48)
    for k in range(n):
        a = k * TAU / n; m.column((r * gap * sin(a), 0, r * gap * cos(a)), h * .84, col, mat, flute=False)
        if windows:
            with m.at(yaw=math.degrees(a + PI / n)), m.at(z=r): w = TAU * r / n * .42; m.extrude("vitre", arch(w, h * .5, y=h * .14), -.4, .06); m.extrude(mat, arch(w + .5, h * .5, y=h * .14 - .2).difference(arch(w, h * .5, y=h * .14)), -.3, .2)
    m.lathe(mat, [(r, h * .84), (r * gap + col * 1.3, h * .84), (r * gap + col * 1.3, h * .93), (r * gap + col * 2.2, h * .97), (r * gap + col * 2.2, h), (r * .8, h)], 48)


def facade_bays(m, w, y, h, n, kind="plein", ratio=.5, spring=.5, sill=.15, t=.9, glass="vitre", pil=0., frame=.25):
    b = w / n; m.wall(w, h, [arch(b * ratio, h * spring, kind, -w / 2 + (k + .5) * b, y + h * sill) for k in range(n)], t, glass=glass, frame=frame, y=y)
    if pil: [(m.box(m.S, (-w / 2 + k * b, y, pil / 2), (b * .16, h, pil)), m.box(m.S, (-w / 2 + k * b, y + h * .94, pil * .6), (b * .22, h * .06, pil * 1.4))) for k in range(n + 1)]


def block(m, c, w, d, levels, n, nd=None, cor=1., pil=.25, kind="plein"):
    """Corps de bâtiment : quatre façades à travées, corniche par niveau. levels = [(hauteur, genre, ratio)]."""
    H = sum(l[0] for l in levels); m.box(None, c, (w, H, d), True); nd = nd or max(1, round(n * d / w))
    with m.at(*c):
        m.box("noir", (0, .3, 0), (w - 2.2, H - .6, d - 2.2)); m.box("zinc", (0, H, 0), (w - .3, .9, d - .3))
        for f, (ww, dd, nn) in enumerate(((w, d, n), (d, w, nd), (w, d, n), (d, w, nd))):
            with m.at(yaw=90 * f), m.at(z=dd / 2):
                y = 0
                for h, k, r in levels: facade_bays(m, ww, y, h, nn, k, r, .5 if k != "rect" else .6, pil=pil); y += h
        y = 0
        for i, (h, _, _) in enumerate(levels): y += h; m.cornice((0, y - .5, 0), w, d, cor * (1.3 if i == len(levels) - 1 else .7))


def garnier():
    m = Model("pierre#ddceae"); F = 52.; g = "or"
    block(m, (0, 0, -6), 60, 96, [(9.5, "plein", .5), (12, "rect", .42)], 11, 17, 1.5)
    m.steps((0, 0, 60), 60, 12, 9, .16)
    with m.at(y=1.4, z=52): # façade : arcades, loggia à colonnes jumelées, attique
        m.box(None, (0, 0, -5), (F + 8, 26, 10), True); facade_bays(m, F, 0, 9, 7, "plein", .56, .5, .02, 1.6, "noir")
        for k in range(8):
            with m.at((k - 3.5) * F / 7, .4, .2): m.box(m.S, (0, 0, .4), (1.9, 3.2, 1.4))
        for k in range(8):
            with m.at((k - 3.5) * F / 7, 3.6, .8): m.statue(3.6, m.S, arm=.3 * (k % 3))
        m.cornice((0, 9, -4.5), F, 9, 1.2); m.box(m.S, (0, 9.6, -5.5), (F, 12, 5)); [m.extrude("vitre", arch(4., 6.2, x=(k - 3) * F / 7, y=10.4), -3.1, -2.95) for k in range(7)]; [m.extrude(m.S, arch(4.9, 6.2, x=(k - 3) * F / 7, y=10.2).difference(arch(4., 6.2, x=(k - 3) * F / 7, y=10.4)), -3.1, -2.7) for k in range(7)]
        m.balustrade((-F / 2, 9.9, .1), (F / 2, 9.9, .1), 1.2)
        for k in range(8):
            for s in (-.85, .85): m.column(((k - 3.5) * F / 7 + s, 10., -.5), 10.4, .52)
        m.box(m.S, (0, 20.4, -3), (F + 1, 1.6, 6.4)); m.cornice((0, 21.6, -3), F + 1, 6.4, 1.3); m.box(m.S, (0, 22.4, -3), (F, 4., 5.6)); m.cornice((0, 26, -3), F, 5.6, 1.4)
        for k in range(7): m.extrude(g, Point((k - 3) * F / 7, 24.4).buffer(1.1, 12).difference(Point((k - 3) * F / 7, 24.4).buffer(.75, 12)), -.3, .1); m.ell(g, ((k - 3) * F / 7, 24.2, -.1), (.6, .8, .35))
        for k in range(16): m.box(g, ((k - 7.5) * F / 16, 27.2, -.6), (.5, 1.1, .4))
        for s in (-1, 1): # pavillons d'angle à fronton cintré, groupes dorés
            m.box(m.S, (s * F / 2, 0, -3.6), (6.6, 26, 8.4)); m.cornice((s * F / 2, 25.2, -3.6), 6.6, 8.4, 1.5); m.extrude(m.S, arch(6.6, .4, x=s * F / 2, y=26), -4, .7); [m.column((s * F / 2 + q * 2.3, 10., 1.1), 10.4, .52) for q in (-1, 1)]
            with m.at(s * F / 2, 29.6, -2.6): m.box(m.S, (0, -.4, 0), (3.4, 1.2, 3))
            for q in (-1, 0, 1):
                with m.at(s * F / 2 + q * 1.15, 30.4, -2.4, yaw=q * 25): m.statue(5.6 if q == 0 else 3.8, g, kind="victoire" if q == 0 else "gloire")
    with m.at(y=21.5, z=20): # coupole de la salle
        m.lathe(m.S, [(16.5, 0), (16.5, 6.5), (17.4, 7.2), (16.4, 7.6)], 48)
        for k in range(24):
            with m.at(yaw=k * 15), m.at(z=16.5): m.extrude("vitre", Point(0, 3.6).buffer(1.05, 10), -.3, .06); m.extrude(m.S, Point(0, 3.6).buffer(1.45, 10).difference(Point(0, 3.6).buffer(1.05, 10)), -.2, .3)
        with m.at(y=7.6): m.dome("cuivre", 16.3, 10.5, 48, 24)
        with m.at(y=17.9): m.lathe(g, [(3.4, 0), (3.2, .8), (2.4, 1.2), (2.2, 3.2), (3.2, 3.8), (1.2, 4.6), (0, 5.4)], 24)
    m.box(m.S, (0, 21.5, -14), (38, 25, 26)); m.cornice((0, 45.4, -14), 38, 26, 1.5) # cage de scène et Apollon
    for f in (0, 180):
        with m.at(z=-14, yaw=f), m.at(z=13): facade_bays(m, 36, 27, 14, 7, "plein", .4, .5, glass="noir"); m.pediment((0, 46.4, -.6), 38.5, 8, 1.6, relief=9)
    m.gable("cuivre", (0, 46.4, -14), 38.5, 8, 25)
    with m.at(0, 54, -1.2): m.box(m.S, (0, -.5, 0), (3, 1.2, 2)); m.statue(6.4, g, kind="heros"); m.ell(g, (-1.7, 7.4, .9), (.7, .9, .2))
    for s in (-1, 1):
        with m.at(0, 54, -1.2), m.at(s * 1.9): m.statue(3.6, "bronze", arm=.4)
        with m.at(s * 32, 0, -2): # rotondes de l'Empereur et des Abonnés
            m.lathe(m.S, [(9, 0), (9, 21)], 32); m.box(None, (0, 0, 0), (14, 21, 14), True); m.lathe(m.S, [(9, 9), (9.8, 9.3), (9.8, 10), (9, 10.2)], 32); m.lathe(m.S, [(9, 20), (10.2, 20.6), (10.2, 21.6), (8.6, 22)], 32)
            for k in range(12):
                with m.at(yaw=k * 30), m.at(z=9): m.extrude("vitre", arch(2., 4, y=2), -.4, .06); m.extrude("vitre", arch(2., 5, y=11.5), -.4, .06); m.extrude(m.S, arch(2.6, 5, y=11.3).difference(arch(2., 5, y=11.5)), -.2, .25)
                with m.at(yaw=k * 30 + 15), m.at(z=9.3): m.column((0, 10.2, 0), 9.8, .4, flute=False)
            with m.at(y=22): m.dome("cuivre", 8.6, 6.4, 32, 12); m.lathe(g, [(1, 6.2), (1, 7.2), (.1, 9)], 12)
    return m


def pantheon():
    m = Model("pierre#d9ceb6"); H = 24.
    for c, s in (((0, 0, -8), (84, H, 32)), ((0, 0, -8), (32, H, 88))):
        m.mass(c, s); m.cornice((c[0], H - 3.4, c[2]), s[0], s[2], 1.8); m.cornice((c[0], H - .4, c[2]), s[0], s[2], .8); m.box("zinc", (c[0], H + .2, c[2]), (s[0] - 1, .4, s[2] - 1))
        for f, (w, d) in enumerate(((s[0], s[2]), (s[2], s[0])) * 2):
            with m.at(c[0], 0, c[2], yaw=90 * f), m.at(z=d / 2):
                m.box(m.S, (0, 0, .2), (w + .8, 2.2, .8))
                for k in range(round(w / 5.2)): x = -w / 2 + (k + .5) * w / round(w / 5.2); m.extrude(m.S, rect(x - 1.7, 5, x + 1.7, 15).difference(rect(x - 1.4, 5.3, x + 1.4, 14.7)), -.1, .16); m.rod(m.S, (x - 1.6, 18.6, .1), (x, 17.8, .3), .22); m.rod(m.S, (x, 17.8, .3), (x + 1.6, 18.6, .1), .22)
                for x in (-w / 2 + .9, w / 2 - .9): m.box(m.S, (x, 2.2, .15), (1.8, H - 5.6, .5))
    m.steps((0, 0, 45.5), 40, 20, 11, .16)
    for x in range(6): # portique : 22 colonnes
        for z in ((52., 46., 40.) if x in (0, 5) else (52., 46.)): m.column(((x - 2.5) * 6.2, 1.8, z), 19.2, .98)
    for s in (-1, 1): m.column((s * 21., 1.8, 46), 19.2, .98); m.column((s * 21., 1.8, 40), 19.2, .98)
    m.box(m.S, (0, 21, 44), (34, 3, 18)); m.box(m.S, (0, 21, 42), (45, 3, 9)); m.cornice((0, 22.6, 44), 34, 18, 1.8); m.pediment((0, 24, 44.6), 35.5, 7.4, 17.6, relief=15); m.gable("zinc", (0, 24.2, 34), 34, 7, 8)
    with m.at(0, H, -8):
        m.mass((0, 0, 0), (30, 6, 30)); m.cornice((0, 5.2, 0), 30, 30, 1.2)
        with m.at(y=6): m.lathe(m.S, [(15.6, 0), (15.6, 2)], 48)
        with m.at(y=8): drum(m, 11.2, 14.5, 32, col=.52, gap=1.33)
        for k in range(32): a, b = k * TAU / 32, (k + 1) * TAU / 32; m.balustrade((15.6 * sin(a), 22.5, 15.6 * cos(a)), (15.6 * sin(b), 22.5, 15.6 * cos(b)), 1.2, step=.7)
        with m.at(y=22.5):
            m.lathe(m.S, [(11.2, 0), (11.2, 7), (12, 7.6), (11.4, 8.2)], 48)
            for k in range(16):
                with m.at(yaw=k * 22.5), m.at(z=11.2): m.extrude("vitre", arch(1.7, 3.2, y=1.6), -.3, .05); m.extrude(m.S, arch(2.3, 3.2, y=1.4).difference(arch(1.7, 3.2, y=1.6)), -.2, .22)
        with m.at(y=30.6): m.dome("plomb", 11.4, 14, 48, 16)
        with m.at(y=44.2): lantern(m, 2.3, 9.5, m.S)
    return m


def invalides():
    m = Model("pierre#dccfb0"); block(m, (0, 0, 0), 56, 56, [(13.5, "rect", .32), (12.5, "plein", .34)], 9, 9, 1.4); m.steps((0, 0, 31), 30, 8, 7, .16)
    with m.at(z=28):
        m.box(m.S, (0, 0, 1.4), (24, 26, 3.4)); m.cornice((0, 12.6, 1.4), 24, 3.6, 1.2); m.cornice((0, 25.2, 1.4), 24, 3.6, 1.2); m.extrude("bois", rect(-1.9, 1, 1.9, 7.6), 3, 3.2); m.extrude(m.S, rect(-2.6, 1, 2.6, 8.4).difference(rect(-1.9, 1, 1.9, 7.6)), 3, 3.6)
        for y, h, r in ((1.1, 11.4, .72), (13.6, 11.4, .62)): [m.column((x, y, 4.2), h, r) for x in (-9.5, -7.4, -4.4, 4.4, 7.4, 9.5)]
        m.box(m.S, (0, 12.4, 4), (24, 1.3, 2.6)); m.box(m.S, (0, 25, 4), (24, 1.3, 2.6)); m.pediment((0, 26.4, 3.4), 25, 5.6, 4, relief=7)
        for s in (-1, 1):
            with m.at(s * 5.9, 2.2, 3.6): m.statue(4.4, "marbre", kind="roi")
    with m.at(y=26):
        m.lathe(m.S, [(17.5, 0), (17.5, 2.5)], 48)
        with m.at(y=2.5):
            drum(m, 13, 13.5, 24, col=.62, gap=1.2)
            for k in range(8): # contreforts jumelés du tambour
                with m.at(yaw=k * 45 + 22.5): m.box(m.S, (0, 0, 14.6), (3.4, 11.4, 3))
        with m.at(y=16):
            m.lathe(m.S, [(13, 0), (13, 7.5), (13.9, 8.1), (13, 8.6)], 48)
            for k in range(12):
                with m.at(yaw=k * 30), m.at(z=13): m.extrude("vitre", arch(2.1, 3.6, y=1.2), -.3, .05); m.extrude(m.S, arch(2.8, 3.6, y=1.).difference(arch(2.1, 3.6, y=1.2)), -.2, .25)
                with m.at(yaw=k * 30 + 15), m.at(z=13.4): m.box(m.S, (0, 0, 0), (1.4, 7.4, 1.4)); m.lathe(m.S, [(.7, 8), (.5, 8.6), (.75, 9.6), (.2, 10.6), (0, 11)], 10)
        with m.at(y=24.6): # coupole de plomb, côtes et trophées dorés
            m.dome("plomb", 13, 19, 48, 12, "or", point=.4)
            for k in range(12):
                with m.at(yaw=k * 30 + 15):
                    for q in range(4): t = .12 + q * .22; m.ell("or", (0, 19 * sin(t * PI / 2), 13 * cos(t * PI / 2) ** .9 + .1), (1.25 - q * .22, 1.5 - q * .2, .35), 10)
        with m.at(y=43): m.lathe("or", [(3.6, 0), (3.4, .8)], 24); lantern(m, 2.7, 13, "or"); m.taper("or", (0, 12, 0), (.45, .45), 11, (.03, .03))
    return m


def sacre_coeur():
    m = Model("pierre#eeebe2"); G = Model.box; top = 14.
    m.taper("herbe", (0, 0, 8), (39, 68), top, (30, 40))
    m.taper("solide", (0, 0, 8), (39, 68), top, (30, 40))
    # escaliers et terrasses au sud : la pente de collision suit les marches
    for k in range(28): m.box(m.S, (0, k * .5, 77.5 - k * 1.05 * 1.02), (13, .5, 1.2))
    m.quads("solide", [[(-6.5, 0, 78.4), (6.5, 0, 78.4), (6.5, top + .1, 47.6), (-6.5, top + .1, 47.6)]])
    for s in (-1, 1):
        for k in range(14): m.box(m.S, (s * 7.2, 1. * k - 1.2, 77 - k * 2.15), (1.1, 2.9, 2.3))
        m.balustrade((s * 8, top, 47.5), (s * 29, top, 47.5), 1.2); m.box(m.S, (s * 19, top - 2.4, 47.2), (23, 2.5, 1.2))
    m.box(m.S, (0, top - .1, 26), (58, .16, 44)); m.box(None, (0, 0, -24), (50, top, 80), True)
    with m.at(y=top, z=-26):
        m.steps((0, 0, 41), 36, 14, 12, .18)
        block(m, (0, 0, 0), 34, 62, [(15, "plein", .34), (9, "plein", .3)], 5, 9, 1.2); block(m, (0, 0, -4), 48, 26, [(15, "plein", .34), (9, "plein", .3)], 7, 4, 1.2)
        with m.at(z=31): # porche à trois arcs, statues équestres, Sacré-Cœur
            for k in (-1, 0, 1): m.extrude(m.S, arch(8.6, 5.6, x=k * 9.2).difference(arch(6.4, 5.6, x=k * 9.2)), 0, 6.4)
            m.wall(30, 12, [arch(6.4, 5.6, x=k * 9.2) for k in (-1, 0, 1)], 1.2, glass=None, frame=.3); m.extrude(m.S, rect(-15, 0, 15, 12.4).difference(unary_union([arch(6.4, 5.6, x=k * 9.2) for k in (-1, 0, 1)])), 5.4, 6.6); m.box(m.S, (0, 12.2, 3.4), (30, .8, 6.8)); m.cornice((0, 12.4, 3.4), 30, 6.8, 1.2)
            for k in (-1, 0, 1): m.extrude("bronze", rect(k * 9.2 - 1.6, 0, k * 9.2 + 1.6, 5.4), .1, .3)
            for s in (-1, 1):
                for x in (4.6, 14.2): m.column((s * x, 0, 7), 7.2, .5, flute=False)
                with m.at(s * 11, 13.2, 5, yaw=-90, s=2.1): m.horse("bronze")
            m.extrude(m.S, arch(7, 7.5, y=13), -.2, 1.2); m.extrude("noir", arch(3.4, 5.4, y=14), 1.1, 1.3)
            with m.at(0, 14, 1.5): m.statue(5.4, m.S, kind="saint")
            m.extrude(m.S, Polygon([(-7, 22), (7, 22), (0, 28)]), -2, .6, back=True)
        egg = lambda r, h: [(r * (1 - t ** 2.2) ** .62 * (1 + .10 * sin(t * PI)), h * t) for t in np.linspace(0, .985, 18)]
        def coupole(r, dh, h, n):
            m.lathe(m.S, [(r * 1.12, 0), (r * 1.12, dh * .12), (r, dh * .14), (r, dh)], 40)
            for k in range(n):
                with m.at(yaw=k * 360 / n): m.column((0, dh * .12, r * 1.06), dh * .74, r * .055, flute=False)
                with m.at(yaw=(k + .5) * 360 / n), m.at(z=r): w = TAU * r / n * .5; m.extrude("vitre", arch(w, dh * .45, y=dh * .2), -.4, .05); m.extrude(m.S, arch(w * 1.3, dh * .45, y=dh * .18).difference(arch(w, dh * .45, y=dh * .2)), -.2, .25)
            m.lathe(m.S, [(r, dh * .86), (r * 1.18, dh * .9), (r * 1.18, dh * .97), (r * 1.02, dh)], 40)
            with m.at(y=dh): m.lathe(m.S, egg(r, h), 40, fold=lambda a, t: 1 + .012 * (cos(a * 24) > .3)); [m.lathe(m.S, [(r * (1 - t ** 2.2) ** .62 * (1 + .10 * sin(t * PI)) * 1.02, h * (t - .012)), (r * (1 - t ** 2.2) ** .62 * (1 + .10 * sin(t * PI)) * 1.03, h * (t + .012))], 40) for t in (.2, .4, .6, .76)]
            with m.at(y=dh + h * .96): lantern(m, r * .2, h * .42, m.S, m.S)
        with m.at(y=24, z=-4): m.mass((0, 0, 0), (19, 5, 19)); m.cornice((0, 4.4, 0), 19, 19, 1.2)
        with m.at(y=29, z=-4): coupole(8.6, 11, 17.5, 20)
        for a in (-1, 1):
            for b in (-1, 1):
                with m.at(a * 13.2, 24, -4 + b * 9.5): m.mass((0, 0, 0), (7.6, 2.5, 7.6))
                with m.at(a * 13.2, 26.5, -4 + b * 9.5): coupole(3.5, 5, 7.6, 10)
        with m.at(z=-34): # campanile
            m.mass((0, 0, 0), (11, 44, 11)); [m.cornice((0, y, 0), 11, 11, 1.1) for y in (15, 24, 42.6)]
            for f in range(4):
                with m.at(yaw=90 * f), m.at(z=5.5): m.extrude("noir", unary_union([arch(2., 11, x=x, y=27) for x in (-3, 0, 3)]), -.2, .06); [m.column((x, 27, .3), 11, .3, flute=False) for x in (-4.5, -1.5, 1.5, 4.5)]; m.extrude(m.S, unary_union([arch(2.8, 11, x=x, y=27) for x in (-3, 0, 3)]).difference(unary_union([arch(2., 11, x=x, y=27) for x in (-3, 0, 3)])), 0, .4)
            with m.at(y=44): coupole(4.6, 8, 11, 12)
    return m


def concorde():
    m = Model("pierre#ddd3bd"); m.steps((0, 0, 0), 11, 11, 3, .3); m.box("granit#b98d74", (0, .9, 0), (4.4, 1.2, 4.4)); m.mass((0, 2.1, 0), (3.4, 4.2, 3.4), "granit#b98d74"); m.cornice((0, 6, 0), 3.4, 3.4, .7, "granit#b98d74"); m.taper("granit#b47f62", (0, 6.6, 0), (1.25, 1.25), 21.4, (.82, .82)); m.taper("or", (0, 28, 0), (.84, .84), 2.6, (.02, .02))
    for f in range(4): # hiéroglyphes
        with m.at(yaw=90 * f), m.at(y=7, z=1.2, pitch=-1.15):
            for k in range(26):
                for c in (-1, 0, 1): q = (k * 7 + c * 3 + f) % 5; m.box("noir", (c * .62, .5 + k * .78, -.02), ((.16, .3, .1, .34, .22)[q], (.42, .1, .5, .16, .3)[q], .05))
    for s in (-1, 1): # fontaines des Mers et des Fleuves
        with m.at(z=23 * s):
            m.lathe(m.S, [(8.2, 0), (8.2, .8), (8, 1.), (7.5, 1.), (7.4, .5)], 48); m.box(None, (0, 0, 0), (12, 1, 12), True); m.lathe("eau", [(7.45, .72), (0, .74)], 32)
            m.lathe("bronze", [(1.6, .4), (1.2, 1.4), (.8, 2.6), (3.6, 3.3), (3.8, 3.6), (3.4, 3.55), (.7, 3.3), (.5, 5.0), (2, 5.6), (2.15, 5.85), (1.8, 5.8), (.35, 5.6), (.25, 6.6), (0, 6.9)], 32); [m.lathe("eau", [(r, h), (0, h + .02)], 24) for r, h in ((3.5, 3.52), (1.9, 5.78))]
            for k in range(6):
                with m.at(yaw=k * 60), m.at(y=.7, z=1.9): m.statue(2.3, "bronze" if k % 2 else "or", arm=.3)
                with m.at(yaw=k * 60 + 30), m.at(y=.8, z=5.4): m.statue(1.9, "bronze", arm=.7); m.rod("or", (.4, 1.6, .2), (.1, 2.3, -.6), .12, .05)
                a = k * PI / 3 + .5; m.rod("eau", (5.4 * sin(a), 2.6, 5.4 * cos(a)), (3.6 * sin(a), 3.7, 3.6 * cos(a)), .05, .03, 5)
    return m


# --- Bordeaux -------------------------------------------------------------------------------------

def trois_graces():
    m = Model("pierre#d8ccb0"); m.steps((0, 0, 0), 12.8, 12.8, 2, .18); m.lathe(m.S, [(5.4, .3), (5.4, 1.), (5.1, 1.15), (4.7, 1.1), (4.6, .6)], 40); m.lathe("eau", [(4.65, .85), (0, .87)], 32); m.box(None, (0, 0, 0), (9, 1.1, 9), True)
    m.lathe(m.S, [(1.7, .6), (1.4, 1.4), (1.1, 2.6), (1.5, 3.), (3.0, 3.5), (3.2, 3.8), (2.9, 3.75), (1.3, 3.5), (1.2, 4.2), (1.5, 4.5), (0, 4.5)], 32); m.lathe("eau", [(2.95, 3.7), (0, 3.72)], 24)
    for k in range(3):
        with m.at(yaw=120 * k), m.at(y=4.5, z=.62): m.statue(3.1, "bronze", arm=.9)
        with m.at(yaw=120 * k + 60): m.ell("bronze", (0, 2.7, 1.5), (.35, .4, .35)); m.rod("eau", (0, 2.6, 1.7), (0, .9, 3.2), .05, .1, 5)
    m.rod("bronze", (0, 4.5, 0), (0, 8.6, 0), .28, .2); m.lathe("bronze", [(.25, 8.2), (1.1, 8.7), (1.2, 9.), (.5, 9.1), (.3, 9.6), (0, 9.9)], 20); return m


def girondins():
    m = Model("pierre#e2d6bb"); m.steps((0, 0, 0), 18, 18, 5, .2); m.mass((0, 1, 0), (9, 6.5, 9)); m.cornice((0, 6.8, 0), 9, 9, 1.2); m.mass((0, 7.6, 0), (5.4, 4.4, 5.4)); m.cornice((0, 11.4, 0), 5.4, 5.4, 1.)
    for f in range(4):
        with m.at(yaw=90 * f), m.at(z=4.6):
            for k in range(5):
                with m.at((k - 2) * 1.5, 1.4, .3): m.statue(3.6 if k == 2 else 2.8, "bronze" if f % 2 == 0 else m.S, arm=(k % 3) * .4)
    with m.at(y=12.2): m.column((0, 0, 0), 31, 1.75); [m.lathe(m.S, [(1.75, y), (2., y + .3), (1.72, y + .6)], 24) for y in (6., 12.5, 19)]
    with m.at(y=43.2): m.lathe("bronze", [(1.6, 0), (1.3, .6), (.9, 1.2), (1.1, 1.8), (0, 2)], 20)
    with m.at(y=45): m.statue(8.8, "bronze", kind="victoire"); m.rod("bronze", (-1.9, 8.8, .8), (-1.9, 11.4, .8), .09)
    for s in (-1, 1): # bassins et chevaux marins
        with m.at(z=20 * s, yaw=0 if s > 0 else 180):
            m.box(m.S, (0, 0, 0), (24, 1., 16), True); m.box("eau", (0, .98, 0), (22.6, .06, 14.6)); m.mass((0, .9, -4), (7, 1.6, 4))
            for k in range(4):
                with m.at((k - 1.5) * 4.2, .55, 2.4 + abs(k - 1.5) * -1.2, yaw=-90 + (k - 1.5) * 22, s=1.45): m.horse(rider=False)
                with m.at((k - 1.5) * 3.4, 2.4, -3.6 if k % 3 else -1.6): m.statue(3.4, "bronze", arm=.9 if k % 2 else .3)
            with m.at(0, 2.5, -4): m.statue(5.2, "bronze", arm=1.2)
    return m


def pey_berland():
    m = Model("pierre#ddcfae"); W = 10.5
    m.steps((0, 0, 0), 14, 14, 4, .2); m.mass((0, 0, 0), (W, 32, W)); [m.cornice((0, y, 0), W, W, .9) for y in (9, 20, 31)]
    for f in range(4):
        with m.at(yaw=90 * f), m.at(z=W / 2):
            for y, h, g in ((10.5, 5.2, "vitre"), (21.6, 5.6, "noir")):
                for x in (-1.9, 1.9): o = arch(2.2, h, "ogive", x, y); m.extrude(g, o, -.2, .06); m.extrude(m.S, arch(3., h, "ogive", x, y - .3).difference(o), -.1, .5); m.extrude(m.S, rect(x - .1, y, x + .1, y + h + 1.2), 0, .18)
                m.extrude(m.S, Polygon([(-4.2, y + h), (4.2, y + h), (0, y + h + 5)]).difference(affinity.scale(Polygon([(-4.2, y + h), (4.2, y + h), (0, y + h + 5)]), .86, .86)), -.1, .4)
            m.balustrade((-W / 2, 32, .1), (W / 2, 32, .1), 1.4, step=.6)
        with m.at(yaw=90 * f + 45), m.at(z=W * .68): m.box(m.S, (0, 0, 0), (2.2, 20, 2.8)); m.box(m.S, (0, 20, -.3), (1.7, 12, 2.)); m.pinnacle((0, 32, -.3), 1.7, 9)
    with m.at(y=32): # étage octogonal ajouré puis flèche
        m.lathe("noir", [(3., 0), (3., 13)], 8, smooth=False)
        for k in range(8):
            with m.at(yaw=45 * k), m.at(z=3.7): w = 3.05; m.wall(w, 13, [arch(1.6, 8, "ogive", 0, 1.6)], .6, glass=None, frame=.2); m.extrude(m.S, Polygon([(-1.5, 11.5), (1.5, 11.5), (0, 15.5)]), -.3, .2)
            with m.at(yaw=45 * k + 22.5), m.at(z=4.1): m.pinnacle((0, 9, 0), .8, 6)
        m.lathe(m.S, [(3.9, 13), (3.3, 15), (1.1, 22)], 8, smooth=False); m.lathe(m.S, [(1.3, 21.6), (1.3, 22.3)], 8)
    with m.at(y=54.3): m.statue(6., "or", kind="vierge")
    return m


def grosse_cloche():
    m = Model("pierre#d9c9a4")
    for s in (-1, 1):
        with m.at(s * 7.4):
            m.lathe(m.S, [(4.4, 0), (4.4, 2), (4., 2.6), (4., 27), (4.7, 28.4), (4.7, 31)], 32); m.box(None, (0, 0, 0), (7.4, 30, 7.4), True)
            for k in range(20):
                with m.at(yaw=k * 18), m.at(z=4.35): m.box(m.S, (0, 26.4, 0), (.5, 1.8, 1.))
            for k in range(8):
                with m.at(yaw=k * 45 + 10), m.at(z=4): [m.extrude("noir", rect(-.25, y, .25, y + 1.8), -.2, .06) for y in (6, 13, 20)]; m.extrude("noir", arch(.9, 1.2, y=29), .4, .76)
            m.lathe("ardoise", [(5.1, 31), (4.6, 32), (.1, 41)], 32); m.ell("or", (0, 41.4, 0), (.25, .5, .25))
    for f in (0, 180):
        with m.at(yaw=f), m.at(z=3): m.extrude(m.S, rect(-4, 0, 4, 28).difference(arch(4.6, 4.6)).difference(arch(5, 5.4, y=16)), -2., 0); m.extrude(m.S, arch(5.6, 5.4, y=15.7).difference(arch(5, 5.4, y=16)), -.1, .35); m.extrude(m.S, Point(0, 12.6).buffer(1.6, 20), -.1, .3); m.extrude("blanc", Point(0, 12.6).buffer(1.35, 20), .2, .36); m.box("noir", (0, 12.6, .38), (.1, 1.1, .05)); m.box("noir", (.35, 12.55, .38), (.7, .1, .05)); m.cornice((0, 27.4, -1), 8, 2, .9)
    m.box(m.S, (0, 10, 0), (8, 1.2, 3)); m.box(m.S, (0, 14.8, 0), (8, 1.2, 4)); m.box(m.S, (0, 24.8, 0), (8, 3, 4)); m.box(None, (0, 9, 0), (8, 19, 5), True)
    with m.at(y=17): m.lathe("bronze", [(2., 0), (1.9, .4), (1.45, 1.8), (1.2, 3.), (.6, 3.6), (0, 3.7)], 28); m.box("bois", (0, 3.6, 0), (5, .5, .6))
    m.taper("ardoise", (0, 28, 0), (4.4, 3.4), 5, (1.4, 1.))
    with m.at(y=33): lantern(m, 1.1, 6, "plomb")
    return m


def porte_cailhau():
    m = Model("pierre#dccfae"); W, D = 13., 8.
    for f in (0, 180):
        with m.at(yaw=f), m.at(z=D / 2):
            gate = arch(4.4, 4.2, "ogive"); m.extrude(m.S, rect(-W / 2, 0, W / 2, 21).difference(gate), -D / 2, 0); m.extrude(m.S, arch(5.6, 4.2, "ogive").difference(gate), -.1, .5)
            for x in (-3.6, 0, 3.6): o = rect(x - .9, 13, x + .9, 16.4); m.extrude("vitre", o, -.1, .05); m.extrude(m.S, o.buffer(.3, join_style=2).difference(o), -.1, .3); m.box(m.S, (x, 13, .12), (.16, 3.4, .14)); m.box(m.S, (x, 14.8, .12), (1.8, .16, .14)); m.extrude(m.S, Polygon([(x - 1.4, 16.8), (x + 1.4, 16.8), (x, 19)]), -.1, .25)
            for x in (-2.2, 0, 2.2):
                with m.at(x, 9, .15): m.extrude(m.S, arch(1.5, 2.2, "ogive"), -.1, .1); m.statue(2.3, m.S)
            for k in range(14): m.box(m.S, (-W / 2 + .5 + k * .92, 19.8, .4), (.42, 1.5, .9))
            m.box(m.S, (0, 21, .35), (W + .6, 1.5, 1.)); [m.box(m.S, (-W / 2 + .5 + k * 1.5, 22.5, .55), (.9, 1., .5)) for k in range(9)]
    for a in (-1, 1): m.box(None, (a * 4.4, 0, 0), (4.4, 21, D), True)
    m.box(None, (0, 7, 0), (W, 15, D), True); m.taper("ardoise", (0, 22, 0), (W / 2 - .3, D / 2 - .2), 11, (3., .4))
    for s in (-1, 1):
        with m.at(s * 7.1, 0, 2.2):
            m.lathe(m.S, [(3, 0), (3, .8), (2.6, 1.2), (2.6, 21), (3.2, 22.2), (3.2, 24.6)], 28); m.box(None, (0, 0, 0), (4.6, 24, 4.6), True); m.lathe("ardoise", [(3.6, 24.6), (3.2, 25.4), (.08, 34.5)], 28); m.ell("or", (0, 34.8, 0), (.2, .45, .2))
            for k in range(14):
                with m.at(yaw=k * 360 / 14), m.at(z=2.9): m.box(m.S, (0, 20.8, 0), (.4, 1.5, .8))
            for k in range(6):
                with m.at(yaw=k * 60), m.at(z=2.6): [m.extrude("noir", rect(-.22, y, .22, y + 1.5), -.2, .06) for y in (5, 11, 17)]
        with m.at(s * 3.4, 26, D / 2 - 1.8): m.box(m.S, (0, 0, 0), (1.7, 2.6, 2)); m.extrude("vitre", rect(-.5, .4, .5, 2.2), .95, 1.03); m.extrude(m.S, Polygon([(-1.1, 2.6), (1.1, 2.6), (0, 5.4)]), -1, 1.1, back=True)
    return m


def grand_theatre():
    m = Model("pierre#e4d6b4"); block(m, (0, 0, -4), 44, 78, [(8.5, "plein", .46), (4.4, "rect", .32), (4.2, "rect", .3)], 11, 19, 1.3); m.taper("ardoise", (0, 17.6, -4), (20.5, 37), 6.5, (14, 31)); m.steps((0, 0, 42.5), 46, 10, 6, .16)
    for k in range(12): m.column(((k - 5.5) * 3.9, 1., 43.5), 11.6, .72)
    m.box(m.S, (0, 12.6, 40), (45, 2., 9)); m.cornice((0, 14, 40), 45, 9, 1.3); m.balustrade((-22.3, 15.1, 44.2), (22.3, 15.1, 44.2), 1.4)
    for k in range(12):
        with m.at((k - 5.5) * 3.9, 16.4, 44.2): m.box(m.S, (0, -1.2, 0), (.9, 1.3, .9)); m.statue(2.6, m.S, arm=(k * 3 % 4) * .25)
    return m


# --- Marseille ------------------------------------------------------------------------------------

def notre_dame_garde():
    a, b = "pierre#e9e2d0", "pierre#8f8a7c"; m = Model(a); T = 46.
    prof = [(50, 0), (43, 9), (38, 16), (33, 26), (29, 33), (25, 41), (23.5, T)] # rocher calcaire irrégulier
    rock = lambda t0: (lambda x, t: 1 + (.09 * sin(x * 5 + t * 6) + .07 * sin(x * 11 - t * 9) + .04 * sin(x * 23 + t * 15)) * (1 - t) ** .5)
    m.lathe("roche", prof, 72, fold=rock(0), smooth=False); m.lathe("solide", prof, 24, smooth=False); m.lathe("roche", [(23.6, T - .05), (0, T)], 32); m.quads("solide", [[(-20, T, 20), (20, T, 20), (20, T, -20), (-20, T, -20)]])
    with m.at(y=T):
        m.taper(b, (0, -7, 0), (19, 24), 9, (17, 22), True) # fort de François Ier
        for s in (-1, 1): m.balustrade((s * 17, 2, -22), (s * 17, 2, 22), 1.2); m.balustrade((-17, 2, s * 22), (17, 2, s * 22), 1.2)
        def raye(c, w, d, h, n):
            for k in range(n): m.box((a, b)[k % 2], (c[0], c[1] + k * h / n, c[2]), (w, h / n, d))
            m.box(None, c, (w, h, d), True)
        raye((0, 2, -3), 14, 30, 13, 13); m.cornice((0, 14.6, -3), 14, 30, 1.); m.gable("tuile", (0, 15.2, -3), 14.6, 3.6, 29); raye((0, 2, -10), 22, 9, 13, 13); m.cornice((0, 14.6, -10), 22, 9, 1.)
        for s in (-1, 1):
            for k in range(6):
                with m.at(s * 7, 2, -15 + k * 5 + 1.5, yaw=90 * s): o = arch(1.7, 5.4, y=3); m.extrude("vitrail", o, -.2, .05); m.extrude(a, arch(2.5, 5.4, y=2.8).difference(o), -.1, .35)
        with m.at(0, 15, -10):
            m.lathe(a, [(5.6, 0), (5.6, 5)], 24)
            for k in range(12):
                with m.at(yaw=k * 30): m.column((0, .3, 5.8), 4., .28, "marbre", flute=False)
                with m.at(yaw=k * 30 + 15), m.at(z=5.6): m.extrude("vitrail", arch(1.1, 2., y=.8), -.2, .05)
            m.lathe(a, [(5.6, 4.4), (6.5, 4.8), (6.5, 5.3), (5.4, 5.6)], 24)
            with m.at(y=5.4): m.dome("plomb", 5.4, 5.4, 32, 12)
            with m.at(y=10.6): lantern(m, .7, 3, a)
        with m.at(0, 2, 15): # clocher-porche
            raye((0, 0, 0), 9.4, 9.4, 22, 20); m.steps((0, -1, 7), 10, 6, 7, .16)
            m.extrude("noir", arch(3.4, 4.6, y=.2), 4.6, 4.75); m.extrude(a, arch(4.6, 4.6).difference(arch(3.4, 4.6)), 4.5, 5.2); [m.column((s * 2.4, 0, 5.3), 4.8, .3, "marbre", flute=False) for s in (-1, 1)]
            for f in range(4):
                with m.at(yaw=90 * f), m.at(z=4.7): m.extrude("vitrail" if f == 0 else "noir", Point(0, 11).buffer(1.3, 16), -.1, .06); m.extrude(a, Point(0, 11).buffer(1.8, 16).difference(Point(0, 11).buffer(1.3, 16)), -.1, .35); [m.extrude("noir", arch(1.5, 4, y=15.4, x=x), -.1, .06) for x in (-2.4, 0, 2.4)]; [m.column((x, 15.4, .25), 4., .2, "marbre", flute=False) for x in (-3.5, -1.2, 1.2, 3.5)]
            m.cornice((0, 21.6, 0), 9.4, 9.4, 1.2); raye((0, 22.6, 0), 7.2, 7.2, 5, 5); m.cornice((0, 27.2, 0), 7.2, 7.2, .9); m.lathe(a, [(2.9, 28), (2.9, 37), (3.4, 37.6), (3.4, 38.2), (2.2, 38.6)], 24)
            for k in range(10):
                with m.at(yaw=k * 36), m.at(z=2.9): m.column((0, 28.2, .1), 8.6, .26, a, flute=False); m.extrude("noir", arch(.9, 5.4, y=29.4), -.1, .05) if k % 2 else None
            with m.at(y=38.6): m.statue(11.2, "or", kind="vierge")
    return m


def major():
    a, b = "pierre#e6dcc4", "pierre#7f8a7e"; m = Model(a)
    def raye(c, w, d, h, n):
        for k in range(n): m.box((a, b)[k % 2], (c[0], c[1] + k * h / n, c[2]), (w, h / n, d))
        m.box(None, c, (w, h, d), True)
    def coupole(r, dh, h, n):
        m.lathe(a, [(r, 0), (r, dh)], 32); m.lathe(a, [(r, dh * .86), (r * 1.12, dh * .92), (r * 1.12, dh), (r * .98, dh * 1.03)], 32)
        for k in range(n):
            with m.at(yaw=k * 360 / n): m.column((0, 0, r * 1.03), dh * .86, r * .05, "marbre", flute=False)
            with m.at(yaw=(k + .5) * 360 / n), m.at(z=r): w = TAU * r / n * .45; m.extrude("vitre", arch(w, dh * .42, y=dh * .2), -.3, .05)
        with m.at(y=dh): m.dome("plomb#7d8c84", r, h, 36, 12, point=.3)
        with m.at(y=dh + h * .97): lantern(m, r * .16, h * .35, a)
    with m.at(yaw=-90):
        raye((0, 0, 2), 26, 84, 20, 20); m.cornice((0, 19.6, 2), 26, 84, 1.2); m.gable("tuile", (0, 20.2, 14), 26, 5, 58); raye((0, 0, -16), 46, 20, 20, 20); m.cornice((0, 19.6, -16), 46, 20, 1.2)
        for s in (-1, 1):
            for k in range(10):
                with m.at(s * 13, 0, 38 - k * 5.4, yaw=90 * s): o = arch(2., 7, y=6); m.extrude("vitrail", o, -.2, .05); m.extrude(a, arch(3, 7, y=5.6).difference(o), -.1, .4)
        with m.at(z=44): # porche monumental entre deux tours à coupole
            raye((0, 0, -2), 16, 6, 29, 29); m.extrude("noir", arch(9, 12.5), .9, 1.1); [m.extrude((a, b)[k % 2], arch(9 + 1.4 * (k + 1), 12.5).difference(arch(9 + 1.4 * k, 12.5)), .9, 1.5 + .5 * k) for k in range(4)]; m.cornice((0, 28.4, -2), 16, 6, 1.2); m.steps((0, 0, 5), 34, 7, 8, .16); [m.column((s * 5.4, 0, 3), 12.5, .6, "marbre", flute=False) for s in (-1, 1)]
            for k in range(7): m.extrude("noir", arch(1.1, 2.4, x=(k - 3) * 2, y=22), .9, 1.1); m.column(((k - 3) * 2 + 1, 22, 1.3), 2.5, .16, "marbre", flute=False)
            for s in (-1, 1):
                with m.at(s * 12.4, 0, -2): raye((0, 0, 0), 9, 9, 33, 32); m.cornice((0, 32.4, 0), 9, 9, 1.2); [m.extrude("noir", arch(1.6, 5, x=x, y=y), 4.4, 4.56) for x in (-1.6, 1.6) for y in (12, 24)]
                with m.at(s * 12.4, 33.4, -2): coupole(3.9, 6, 5.6, 10)
        with m.at(y=20.4, z=-16): m.mass((0, 0, 0), (20, 6, 20)); m.cornice((0, 5.4, 0), 20, 20, 1.1)
        with m.at(y=26.6, z=-16): coupole(8.8, 11, 12, 16)
        for x, z in ((-16.5, -16), (16.5, -16), (0, -35)):
            with m.at(x, 20.4, z): coupole(5.2, 6, 6, 12)
        with m.at(z=-40): m.lathe(a, [(11, 0), (11, 16), (12, 16.6), (11, 17.2), (0, 21)], 24, PI / 2, PI * 1.5)
    return m


def longchamp():
    m = Model("pierre#e3d7ba")
    with m.at(z=-14): # château d'eau en arc de triomphe
        m.steps((0, 0, 12), 40, 24, 10, .2); m.box(None, (0, 0, 0), (17, 24, 11), True)
        for f in (0, 180):
            with m.at(yaw=f), m.at(z=5.5): m.extrude(m.S, rect(-8.5, 2, 8.5, 24).difference(arch(7, 11, y=3)), -3, 0); m.extrude(m.S, arch(8.2, 11, y=3).difference(arch(7, 11, y=3)), -.1, .5); [m.column((s * x, 3, 1.2), 14, .7) for s in (-1, 1) for x in (5.2, 7.6)]; m.box(m.S, (0, 17, .8), (17, 1.8, 2.6)); m.cornice((0, 18.2, .8), 17, 2.8, 1.2)
        m.box("noir", (0, 3, 0), (7, 13, 1)); m.box(m.S, (0, 19, 0), (15, 5, 9)); m.cornice((0, 23.4, 0), 15, 9, 1.2)
        with m.at(y=24.4): m.dome("ardoise", 5.6, 4.4, 28, 8)
        for k in range(3): # la Durance et ses chars
            with m.at((k - 1) * 2.4, 6.2, 5.8): m.statue(6 if k == 1 else 4.4, m.S, kind="gloire" if k == 1 else "muse")
        for s in (-1, 1):
            with m.at(s * 4.6, 4.2, 9, yaw=-90 + s * 25, s=1.5): m.horse(m.S, rider=False)
        for k in range(5): m.box(m.S, (0, 0, 12 + k * 3.6), (15 + k * 3.4, 5.2 - k * 1.05, 4), True); m.box("eau", (0, 5.22 - k * 1.05, 12.2 + k * 3.6), (12 + k * 3.4, .05, 3.2)); m.box("ecume", (0, 4.2 - k * 1.05, 14.05 + k * 3.6), (11 + k * 3.2, 1.05, .1))
    for s in (-1, 1):
        N = 15 # colonnade cintrée
        for k in range(N):
            t = k / (N - 1); a = PI * .5 * t; x, z = s * (10 + 28 * sin(a)), -15 + 18 * (1 - cos(a)); m.column((x, 4, z), 8.6, .42, flute=False); m.box(None, (x, 0, z), (4, 4, 4), True); x2, z2 = s * (10 + 28 * sin(a)) * .985, z - 4.2; m.column((x2, 4, z2), 8.6, .42, flute=False)
            if k:
                p = np.array([(x + px) / 2, 0, (z + pz) / 2 - 2.1]); L = math.hypot(x - px, z - pz) + .5; yaw = math.degrees(math.atan2(-(z - pz), x - px))
                with m.at(*p, yaw=yaw): m.box(m.S, (0, 0, 0), (L, 4, 6.2)); m.cornice((0, 3.5, 0), L, 6.2, .6); m.box(m.S, (0, 12.6, 0), (L, 1.4, 5.6)); m.cornice((0, 13.6, 0), L, 5.6, .9); m.balustrade((-L / 2, 14.4, 2.6), (L / 2, 14.4, 2.6), 1.1, step=.6)
            px, pz = x, z
        block(m, (s * 47, 0, 5), 20, 34, [(9.5, "plein", .44), (8.5, "rect", .36)], 5, 8, 1.2); m.taper("tuile", (s * 47, 18.2, 5), (10.4, 17.4), 4.4, (3, 9)); m.steps((s * 47, 0, 23), 12, 5, 6, .16)
        with m.at(s * 47, 0, 22): m.pediment((0, 18.2, 0), 11, 3.4, 1.6, relief=5); [m.column((x, 9.2, .8), 8.4, .5) for x in (-4.4, -1.5, 1.5, 4.4)]
        with m.at(s * 13, 0, 24, yaw=180 if s < 0 else 0, s=1.6): m.box(m.S, (0, 0, 0), (2.6, 1.4, 1.4), True); m.ell("bronze", (0, 2., 0), (1., .45, .4)); m.ell("bronze", (.9, 2.4, 0), (.42, .42, .4)); [m.rod("bronze", (x, 1.8, z), (x + .1, 1.4, z), .14, .12) for x in (-.7, .7) for z in (-.25, .25)]
    return m


# --- Lyon -----------------------------------------------------------------------------------------

def fourviere():
    m = Model("pierre#ece6d8"); T = 40.
    prof = [(62, 0), (52, 11), (45, 21), (38, 31), (34, T)]; m.lathe("herbe", prof, 72, fold=lambda x, t: 1 + (.05 * sin(x * 4 + t * 3) + .03 * sin(x * 9 - t * 7)) * (1 - t)); m.lathe("solide", prof, 24, smooth=False); m.lathe("dalles", [(34.1, T - .02), (0, T)], 40); m.quads("solide", [[(-30, T, 30), (30, T, 30), (30, T, -30), (-30, T, -30)]])
    m.balustrade((-24, T, 31), (24, T, 31), 1.2)
    with m.at(y=T, z=0): # façade à l'ouest dans la réalité, ici +Z
        m.mass((0, 0, -4), (22, 26, 50)); m.gable("ardoise", (0, 26, -4), 23, 8, 49); m.box(m.S, (0, 24.6, -4), (23.4, .7, 51.4)); m.steps((0, 0, 25.5), 26, 8, 9, .17)
        for s in (-1, 1):
            for k in range(6):
                with m.at(s * 11, 0, 15 - k * 7.6, yaw=90 * s): o = arch(2.6, 8.4, "ogive", 0, 8); m.extrude("vitrail", o, -.2, .06); m.extrude(m.S, arch(3.8, 8.4, "ogive", 0, 7.6).difference(o), -.1, .5); m.tracery(o, 2.6, 8.4, 8, 0, .2); m.box(m.S, (-3.8, 0, .6), (1.4, 25, 1.4))
                for q in range(9):
                    with m.at(s * 11, 24.2, 17.5 - k * 7.6 - q * .85, yaw=90 * s): m.extrude(m.S, arch(.8, 1.2).difference(arch(.5, 1.)), 0, .7)
        for a in (-1, 1): # quatre tours octogonales crénelées
            for b in (21, -29):
                with m.at(a * 13, 0, b):
                    m.lathe(m.S, [(5.4, 0), (5.4, 4), (4.6, 5), (4.6, 33), (5.6, 35), (5.6, 37.6)], 8, smooth=False); m.box(None, (0, 0, 0), (8.4, 36, 8.4), True); m.lathe(m.S, [(4.7, 15.4), (5.1, 15.8), (5.1, 16.6), (4.6, 17)], 8, smooth=False)
                    for k in range(8):
                        with m.at(yaw=45 * k + 22.5), m.at(z=4.25): [m.extrude("noir", arch(1.1, h, y=y), -.1, .06) for y, h in ((8, 4), (20, 9))]; m.extrude(m.S, arch(1.7, 9, y=19.6).difference(arch(1.1, 9, y=20)), -.1, .3)
                        with m.at(yaw=45 * k + 22.5), m.at(z=5.1): [m.box(m.S, (x, 37.4, 0), (1.05, 1.5, .5)) for x in (-1.4, 0, 1.4)]; [m.extrude(m.S, arch(.7, .9, x=x, y=33.6), -.6, .1) for x in (-1.2, 0, 1.2)]
                    m.lathe("ardoise", [(4.9, 37.4), (0, 39.4)], 8, smooth=False); m.rod("or", (0, 39, 0), (0, 43, 0), .12); m.box("or", (0, 41.6, 0), (1.3, .16, .16))
        with m.at(z=21): # loggia à colonnes, frise d'anges, fronton
            for x in (-5.4, -1.8, 1.8, 5.4): m.column((x, 1.5, 3.4), 10, .72, "granit#a98877", flute=False)
            m.wall(17, 13, [arch(2.6, 6.4, x=x, y=1.5) for x in (-3.6, 0, 3.6)], .8, glass="bois"); m.box(m.S, (0, 11.4, 2), (17, 2, 5)); m.cornice((0, 12.8, 2), 17, 5, 1.2)
            for k in range(8):
                with m.at((k - 3.5) * 2.1, 14, 3.8): m.statue(5.6, m.S, kind="ange")
            m.wall(17, 10, [arch(1.3, 4.6, x=(k - 3) * 2.2, y=15) for k in range(7)], .8, glass="noir", y=14); m.box(m.S, (0, 20.2, 2), (17, 1.4, 5)); m.cornice((0, 21, 2), 17, 5, 1.2); m.pediment((0, 22, 2.4), 18, 7.4, 4.6, relief=9)
        with m.at(z=-29): m.lathe(m.S, [(9, 0), (9, 24), (10, 24.8), (10, 25.6), (8.6, 26)], 20, PI / 2, PI * 1.5); m.lathe("ardoise", [(9, 25.8), (0, 33)], 20, PI / 2, PI * 1.5)
        with m.at(0, 34, -28): m.statue(4.8, "bronze", kind="victoire")
        with m.at(22, 0, 12): # chapelle à la Vierge dorée
            m.mass((0, 0, -4), (8, 11, 18)); m.gable("tuile", (0, 11, -4), 8.6, 3, 18); m.mass((0, 0, 6), (6.4, 24, 6.4)); [m.cornice((0, y, 6), 6.4, 6.4, .8) for y in (12, 23.4)]
            for f in range(4):
                with m.at(0, 0, 6, yaw=90 * f), m.at(z=3.2): m.extrude("noir", arch(2, 4.6, y=15), -.1, .06); m.extrude(m.S, arch(2.8, 4.6, y=14.7).difference(arch(2, 4.6, y=15)), -.1, .3)
            with m.at(0, 24, 6): m.lathe(m.S, [(2.8, 0), (2.4, 2.6), (1.5, 5), (1.5, 6)], 8, smooth=False)
            with m.at(0, 30, 6): m.statue(5.6, "or", kind="madone")
        with m.at(-23, 0, -22): # tour métallique (petite sœur de la tour Eiffel), 80 m
            n = 14; hw = lambda t: 6.4 * (1 - t) ** 1.6 + .75
            for i in range(n):
                t0, t1 = i / n, (i + 1) / n; a, b, y0, y1 = hw(t0), hw(t1), 80 * t0, 80 * t1; C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                for k in range(4):
                    p, q = C[k], C[(k + 1) % 4]; P = lambda c, r, y: (c[0] * r, y, c[1] * r); m.rod("fer", P(p, a, y0), P(p, b, y1), .22, .18, 4); m.rod("fer", P(p, a, y0), P(q, b, y1), .1, seg=4); m.rod("fer", P(q, a, y0), P(p, b, y1), .1, seg=4); m.rod("fer", P(p, b, y1), P(q, b, y1), .12, seg=4)
            m.box("fer", (0, 52, 0), (6.4, 2.6, 6.4)); m.rod("fer", (0, 80, 0), (0, 86, 0), .2, .05); m.box(None, (0, 0, 0), (12, 14, 12), True)
    return m


def bellecour():
    m = Model("pierre#dfd5c0"); m.box("gore", (0, -.06, 0), (188, .1, 126)); m.steps((0, 0, 0), 14, 10, 3, .2)
    m.balustrade((-6, .6, 4.4), (6, .6, 4.4), 1.); m.balustrade((-6, .6, -4.4), (6, .6, -4.4), 1.); m.mass((0, .6, 0), (5.6, 1.2, 3.4)); m.mass((0, 1.8, 0), (4.6, 4., 2.4)); m.cornice((0, 5.4, 0), 4.6, 2.4, .7)
    for s in (-1, 1): # le Rhône et la Saône
        with m.at(0, 1.2, s * 2.3, yaw=0 if s > 0 else 180, pitch=0): m.box(m.S, (0, -.6, 0), (4, .6, 1.4))
        with m.at(1.2, .35, s * 2.7, roll=72): m.statue(2.8, "bronze", kind="muse")
    with m.at(0, 6.1, 0, s=1.75): m.horse()
    for sx in (-1, 1): # pavillons jumeaux
        block(m, (sx * 62, 0, 50), 22, 11, [(5, "plein", .5)], 7, 3, .8, .15); m.taper("tuile", (sx * 62, 5.2, 50), (11.6, 6), 2.8, (7, .4))
    return m


def opera_lyon():
    m = Model("pierre#dccdac"); m.steps((0, 0, 0), 40, 60, 3, .16)
    block(m, (0, .4, 0), 34, 54, [(10, "plein", .56), (7.5, "rect", .4)], 7, 11, 1.3); m.box("noir#241a18", (0, 17.6, 0), (32, 5, 52), True); m.box(None, (0, 17, 0), (32, 18, 52), True)
    with m.at(z=27): m.balustrade((-17, 18.4, 0), (17, 18.4, 0), 1.2)
    for k in range(8): # les muses (huit seulement : Uranie a été oubliée)
        with m.at((k - 3.5) * 4.6, 19.4, 27): m.box(m.S, (0, -.9, 0), (1., .9, 1.)); m.statue(3.4, m.S, arm=(k % 4) * .3)
    A = np.linspace(0, PI, 25); R = 15.6
    for a, b in zip(A, A[1:]): # verrière en berceau de Jean Nouvel
        p = lambda t, z, r=R: (r * cos(t), 22.4 + r * sin(t) * .92, z); m.quads("verriere", [[p(a, 26), p(a, -26), p(b, -26), p(b, 26)]])
    for k in range(18): z = -26 + k * 52 / 17; [m.rod("noir", (15.8 * cos(a), 22.4 + 14.6 * sin(a), z), (15.8 * cos(b), 22.4 + 14.6 * sin(b), z), .16, seg=4) for a, b in zip(A, A[1:])]
    for a in A[::2]: m.rod("noir", (15.8 * cos(a), 22.4 + 14.6 * sin(a), -26), (15.8 * cos(a), 22.4 + 14.6 * sin(a), 26), .12, seg=4)
    half = Polygon([(R * cos(a), 22.4 + R * .92 * sin(a)) for a in A])
    with m.at(z=26): m.extrude("verriere", half, -.1, 0)
    with m.at(yaw=180), m.at(z=26): m.extrude("verriere", half, -.1, 0)
    return m


def confluences():
    """Nuage d'acier plissé sur pilotis, cristal de verre et passerelle."""
    m = Model("beton"); r = np.random.default_rng(4); nx, na = 13, 12; X = np.linspace(-46, 34, nx); P = np.zeros((nx, na, 3))
    for i, x in enumerate(X):
        t = i / (nx - 1); hw = 20 * (sin(PI * (.12 + .8 * t)) ** .55); h0, h1 = 10 - 2 * sin(t * PI) - (3 if i in (0, 1) else 0), 24 + 10 * sin(t * PI * 1.1 + .3)
        for k in range(na): a = k * TAU / na + .26 * (i % 2); j = r.uniform(.86, 1.1); P[i, k] = (x + r.uniform(-2.4, 2.4), (h0 + h1) / 2 + (h1 - h0) / 2 * sin(a) * j, hw * cos(a) * j)
    def facets(mat, t): # orientées vers l'extérieur du nuage
        t = np.array(t); n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); g = t.mean(1); core = np.stack([np.clip(g[:, 0], -38, 26), 0 * g[:, 0] + 20, 0 * g[:, 0]], 1); m.add(mat, np.where(((n * (g - core)).sum(1) < 0)[:, None, None], t[:, ::-1], t))
    for i in range(nx - 1):
        for k in range(na):
            a, b, c, d = P[i, k], P[i + 1, k], P[i + 1, (k + 1) % na], P[i, (k + 1) % na]; facets("inox" if (i * 5 + k * 3) % 11 else "inox#8d9399", [[a, d, c], [a, c, b]] if (i + k) % 2 else [[a, d, b], [d, c, b]])
    for i in (0, nx - 1): facets("vitre", [[P[i].mean(0), P[i, k], P[i, (k + 1) % na]] for k in range(na)])
    for k in range(12): x, z = -40 + (k // 2) * 14, (-9, 9)[k % 2]; m.rod("beton", (x, 0, z), (x + 1.5, 12, z * .8), 1.5, 1.1, 14); m.box(None, (x, 0, z), (2.6, 9, 2.6), True)
    m.mass((-4, 0, 0), (24, 11, 12), "vitre"); m.box(None, (-6, 9, 0), (78, 22, 30), True)
    C = [np.array(p, float) for p in ((52, 0, 14), (52, 0, -14), (30, 0, -13), (30, 0, 13), (56, 17, 8), (50, 25, -12), (32, 31, -8), (33, 24, 12), (43, 34, 2))] # cristal
    F = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]; m.quads("verriere", [[C[i] for i in f] for f in F]); m.add("verriere", [[C[4], C[5], C[8]], [C[5], C[6], C[8]], [C[6], C[7], C[8]], [C[7], C[4], C[8]]]); m.box(None, (42, 0, 0), (22, 22, 24), True)
    for f in F:
        for n in range(6):
            t = n / 5; a, b, c, d = (C[i] for i in f); m.rod("inox", a + (b - a) * t, d + (c - d) * t, .14, seg=4); m.rod("inox", a + (d - a) * t, b + (c - b) * t, .12, seg=4)
    for i in range(4, 8): m.rod("inox", C[i], C[8], .2, seg=4); m.rod("inox", C[i], C[4 + (i - 3) % 4], .2, seg=4)
    return m


# --- Nantes ---------------------------------------------------------------------------------------

def tour_lu():
    m = Model("pierre#ece7da"); m.mass((0, 0, 0), (13, 15, 13)); [m.cornice((0, y, 0), 13, 13, 1.) for y in (6, 14.4)]
    for f in range(4):
        with m.at(yaw=90 * f), m.at(z=6.5):
            for x in (-4, 0, 4): o = arch(2.2, 3.2, x=x, y=8); m.extrude("vitre", o, -.2, .05); m.extrude(m.S, arch(3., 3.2, x=x, y=7.7).difference(o), -.1, .3); m.extrude("vitre", rect(x - 1.1, 1, x + 1.1, 4.4), -.1, .05)
    with m.at(y=15):
        m.lathe(m.S, [(5.8, .2), (5.2, 1.2), (4.9, 10), (5.4, 10.8), (6.6, 12.4), (6.6, 13.2)], 40)
        for k in range(8):
            with m.at(yaw=45 * k): m.box("bleu", (0, 1.5, 5.05), (1.3, 8, .3)); m.ell("or", (0, 10.3, 5.5), (.6, .8, .5))
            with m.at(yaw=45 * k + 22.5), m.at(z=5): m.extrude("vitre", arch(1.1, 3.4, y=3), -.2, .06); m.extrude(m.S, arch(1.7, 3.4, y=2.8).difference(arch(1.1, 3.4, y=3)), -.1, .25)
            with m.at(yaw=45 * k): m.column((0, 13.2, 4.6), 5.4, .36, flute=False); m.ell("or", (0, 13.9, 6.1), (.45, .7, .45))
        for k in range(16): a, b = k * TAU / 16, (k + 1) * TAU / 16; m.balustrade((6.2 * sin(a), 13.2, 6.2 * cos(a)), (6.2 * sin(b), 13.2, 6.2 * cos(b)), 1., "or", .5)
        m.lathe("noir", [(2.6, 13.2), (2.6, 18.6)], 16); m.lathe("rouge", [(4.4, 18.6), (5.6, 18.8), (5.6, 19.4), (4.9, 19.8)], 40)
        with m.at(y=19.8): m.dome("bleu", 4.8, 6., 40, 16, "or", point=.3)
        with m.at(y=25.6): m.lathe("or", [(1.4, 0), (1.2, .6), (.5, 1), (.45, 2), (0, 2.2)], 16)
        with m.at(y=27.4): m.statue(3.6, "or", kind="victoire"); m.rod("or", (-.5, 3.7, .3), (-1.5, 4.5, .9), .06, .22)
    return m


def titan_crane(c="peinture_grue"):
    """Grue Titan : pylône treillis, pont tournant, flèche en porte-à-faux et contrepoids."""
    m = Model()
    for a in (-1, 1):
        for b in (-1, 1): m.box("beton", (a * 4.2, 0, b * 4.2), (2.4, 1.2, 2.4), True); m.truss(c, (a * 4.2, 1.2, b * 4.2), (a * 2.5, 30, b * 2.5), 1.1, .9, 16, .07, .13)
    for k in range(5):
        t0, t1 = k / 5, (k + 1) / 5; w = lambda t: 4.2 - 1.7 * t; y = lambda t: 1.2 + 28.8 * t; Q = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        for i in range(4): p, q = Q[i], Q[(i + 1) % 4]; f = lambda r, t: (r[0] * w(t), y(t), r[1] * w(t)); [m.rod(c, u, v, .16, seg=6) for u, v in ((f(p, t0), f(q, t1)), (f(q, t0), f(p, t1)), (f(p, t1), f(q, t1)))]
    m.lathe(c, [(4.4, 30), (4.4, 31.2), (3.4, 31.4), (3.4, 32.4), (0, 32.4)], 40); m.balustrade((-4, 31.2, 4), (4, 31.2, 4), 1.1, c, .5); m.box(None, (0, 0, 0), (8, 31, 8), True)
    for s in (-1, 1): # deux poutres maîtresses : hauteur décroissante vers la pointe
        n = 26; z = np.linspace(-21, 43, n + 1); top = 36.6 + 0 * z; low = np.where(z < 0, 33.2 + (-z) * .03, 32.8 + z * .055)
        for k in range(n): a = [(s * 1.7, top[k], z[k]), (s * 1.7, top[k + 1], z[k + 1]), (s * 1.7, low[k], z[k]), (s * 1.7, low[k + 1], z[k + 1])]; m.rod(c, a[0], a[1], .2, seg=4); m.rod(c, a[2], a[3], .2, seg=4); m.rod(c, *(a[0], a[3]) if k % 2 else (a[2], a[1]), .12, seg=4); m.rod(c, a[0], a[2], .11, seg=4)
        m.box("noir", (s * 1.7, 36.7, 11), (.25, .15, 62)); m.balustrade((s * 2.6, 36.6, -20), (s * 2.6, 36.6, 42), 1.1, c, 1.6)
    for k in range(22): m.rod(c, (-1.7, 36.6, -20 + k * 3), (1.7, 36.6, -20 + k * 3), .1, seg=4)
    m.box("beton", (0, 30.8, -18.4), (4.6, 4.6, 5)); m.box(c, (0, 36.6, -9), (4.4, 3.8, 9)); m.gable("acier", (0, 40.4, -9), 5, 1.2, 9.6); [m.box("vitre", (s * 2.22, 38, -9 + q * 2), (.06, 1.3, 1.2)) for s in (-1, 1) for q in (-1.5, -.5, .5, 1.5)]
    m.box(c, (0, 36.9, 32), (3.6, 1.4, 3.4)); [m.rod("noir", (x, 37, 32 + z), (x * .3, 12, 32), .05, seg=4) for x in (-.6, .6) for z in (-.6, .6)]; m.box(c, (0, 10.4, 32), (1.1, 1.7, .9)); m.rod("acier", (0, 10.4, 32), (0, 9.2, 32), .13)
    with m.at(0, 8.8, 32): m.ring("acier", .5, .13, 20, 6)
    m.box(c, (2.6, 29.6, 5), (2.2, 2.6, 2.6)); m.box("vitre", (2.6, 30.4, 6.32), (1.9, 1.4, .06))
    return m


def titan_crane_grise(): return titan_crane("fer#6d7375")


def elephant():
    """Le Grand Éléphant de bois et d'acier : bordé de planches, articulations, balcons, pavillon sur le dos."""
    m = Model(); k = 3.15; wood, steel = "bois_elephant", "fer"
    with m.at(0, .55, 0, yaw=-90, s=k): # tête vers +Z
        v, f = STATUES["elephant_fin_v"].astype(float), STATUES["elephant_fin_f"]; m.add(wood, v[f])
        for x, z, d in ((.75, .55, .35), (.75, -.55, -.25), (-1.35, .55, -.3), (-1.35, -.55, .3)): # rotules et cerclages
            e = 1 if z > 0 else -1; q = (x + d * .6, 1.0, z)
            for c, r in (((x, 1.95, z + e * .38), .30), ((q[0], q[1], z + e * .26), .22), ((x + d, .34, z + e * .24), .16)):
                with m.at(*c, pitch=0 if e > 0 else 180): m.ring(steel, r, .035, 20, 6); m.ring(steel, r * .5, .03, 14, 5); [m.rod(steel, (0, 0, .02), (r * cos(t), r * sin(t), .02), .02, seg=4) for t in np.linspace(0, TAU, 7)[:-1]]
            m.rod("acier", (x - .15, 1.75, z + e * .40), (q[0] - .12, 1.1, z + e * .30), .04, seg=6)
        for t in np.linspace(-1.1, .8, 6): # couples d'acier autour du corps
            with m.at(t, 2.24, 0, yaw=90): m.ring(steel, 1.005, .022, 36, 5)
        for e in (-1, 1): # yeux, défenses cerclées, oreilles tendues
            m.ell("blanc", (2.22, 3.08, e * .34), (.07, .09, .06)); m.ell("noir", (2.27, 3.08, e * .37), (.045, .05, .045)); [m.rod(steel, (1.62, 3.05, e * .56), (1.62 - .75 * cos(t), 3.05 - 1.25 * sin(t), e * (.62 + .5 * sin(t))), .022, seg=4) for t in np.linspace(.1, 1.45, 5)]
            m.rod("marbre", (2.32, 2.32, e * .3), (2.85, 2.0, e * .42), .1, .075); m.rod("marbre", (2.85, 2.0, e * .42), (3.3, 2.2, e * .40), .075, .02)
        for j in range(9): t = j / 8; m.box(steel, (2.45 + .25 * t - .02, 2.2 - 1.6 * t, 0), (.02, .03, .52 - .26 * t))
    T = .55 + 3.2 * k # pavillon du dos
    m.box(wood, (0, T - .3, -1), (6.4, .3, 8.6), True); [m.balustrade(a, b, 1.1, "or", .5) for a, b in (((-3.1, T, -5.2), (-3.1, T, 3.2)), ((3.1, T, -5.2), (3.1, T, 3.2)), ((-3.1, T, 3.2), (3.1, T, 3.2)), ((-3.1, T, -5.2), (3.1, T, -5.2)))]
    for x in (-2.6, 2.6):
        for z in (-4.4, -2.1, .2, 2.4): m.rod(wood, (x, T, z), (x, T + 3, z), .13, .1)
    m.box(wood, (0, T + 3, -1), (6.4, .3, 8.4)); m.taper("toile", (0, T + 3.3, -1), (3.6, 4.6), 1.5, (1.2, 2.2)); m.taper("toile", (0, T + 4.8, -1), (1.4, 2.4), 1., (.1, 1.4)); m.rod("or", (0, T + 5.6, -1), (0, T + 7, -1), .12, .02)
    for i in range(14): [m.taper("or", (x, T + 2.75, -5 + (i + .5) * 8.2 / 14), (.12, .28), .5, (.12, .02)) for x in (-3.3, 3.3)]
    for e in (-1, 1): # balcons latéraux
        X = e * 3.9; m.box(wood, (X, 5.4, -1), (2., .25, 7), True); m.balustrade((X + e * .9, 5.65, -4.4), (X + e * .9, 5.65, 2.4), 1.1, "or", .5); [m.rod(wood, (X + e * .85, 5.6, z), (X + e * .5, 8.6, z), .1) for z in (-4.3, -1, 2.3)]; m.box("toile", (X, 8.5, -1), (2.2, .18, 7.4)); [m.rod(steel, (X - e * .8, 3.6, z), (X + e * .8, 5.4, z), .1, seg=6) for z in (-3.5, -1, 1.5)]
    for x in (-2.2, 2.2): # chariot moteur
        for z in (-9.6, -7.4):
            with m.at(x, .75, z, yaw=90): m.ring("noir", .5, .24, 24, 8); m.lathe("acier", [(.0, 0), (.36, 0)], 16)
    m.box(steel, (0, .8, -8.4), (4.2, .5, 4.6), True); m.box(wood, (0, 1.3, -8.6), (3.4, 1.7, 3.2), True); m.truss(steel, (0, 1.6, -7), (0, 3.6, -2.6), .7, .7, 5, .06); m.box(None, (0, 0, 0), (5.6, 10, 11), True); m.box(None, (0, 0, 6.4), (3, 9, 5), True); return m


def rounded(w, d, r, n=8): return rect(-w / 2 + r, -d / 2 + r, w / 2 - r, d / 2 - r).buffer(r, n)


def bulge(w, d, b, n=24):
    """Plan rectangulaire aux longs côtés bombés de b."""
    X = np.linspace(-w / 2, w / 2, n); f = lambda x: d / 2 + b * (1 - (2 * x / w) ** 2); return Polygon([(x, f(x)) for x in X] + [(x, -f(x)) for x in X[::-1]])


def tour_bretagne():
    m = Model(); g, b = "rideau#2c3138", "beton#8f8d88"; pod = rounded(30, 26, 1); m.prism("rideau#3a3d40", pod, 0, 22, "gravier"); [m.prism(b, pod.buffer(.4), y, y + .8, solid=False) for y in (4.6, 10.4, 16.2, 21.6)]
    shaft = bulge(28, 17, 1.4); m.prism(g, shaft, 22, 131, "gravier"); m.fins("acier#6b6e72", shaft.buffer(.05), 1.6, 22, 131, .22, .5); [m.prism("noir", shaft.buffer(.12), y, y + .5, solid=False) for y in np.arange(25, 131, 3.5)]; crown = bulge(24, 13, 1.); m.prism("rideau#20242a", crown, 131, 144, "gravier"); m.fins("acier#6b6e72", crown, 1.6, 131, 145.2, .22, .5); [m.rod("acier", (x, 144, 0), (x, 144 + h, 0), .2, .05) for x, h in ((-6, 11), (2, 7), (7, 14))]; return m


def montparnasse():
    m = Model(); a = bulge(58, 30, 3.4); core = a.difference(rect(-31, -1.6, -27.4, 1.6)).difference(rect(27.4, -1.6, 31, 1.6)); m.prism("rideau#6b5847", core, 0, 203, "gravier"); m.fins("fer#5a4a3d", a.buffer(.05), 1.45, 8, 203, .3, .55)
    for k in range(57): m.prism("fer#453930", a.buffer(.12), 8 + k * 3.45, 8.55 + k * 3.45, solid=False)
    m.prism("fer#453930", a.buffer(.3), 0, .8, solid=False); m.prism("rideau#1c1a18", affinity.scale(a, .9, .8), 203, 209, "gravier"); m.prism("fer#453930", a.buffer(.5), 5.2, 8, solid=False); m.balustrade((-24, 209, 9), (24, 209, 9), 1.3, "acier", 1.2); [m.rod("acier", (x, 209, 0), (x, 209 + h, 0), .3, .06) for x, h in ((-12, 9), (4, 14))]; m.prism("rideau#3c342c", rounded(64, 40, 2), 0, 7, "gravier"); return m


def incity():
    m = Model(); a = rounded(32, 24, 9, 12); m.prism("rideau#8fa3ad", a, 0, 168, "gravier"); m.fins("blanc", a.buffer(.05), 1.5, 5, 172, .16, .5); [m.prism("blanc", a.buffer(.14), 5 + k * 4.1, 5.4 + k * 4.1, solid=False) for k in range(41)]
    m.prism("rideau#8fa3ad", rounded(24, 16, 7, 12), 168, 176, "gravier"); m.truss("blanc", (0, 176, 0), (0, 196, 0), 2.2, .7, 14, .07, .13); m.rod("blanc", (0, 196, 0), (0, 203, 0), .18, .04); [m.rod("blanc", (15 * cos(t), 172, 11 * sin(t)), (.5 * cos(t), 192, .5 * sin(t)), .1, seg=5) for t in np.linspace(0, TAU, 9)[:-1]]; return m


def part_dieu():
    """Le Crayon : fût cylindrique ocre à côtes, couronne ajourée, pyramide de verre."""
    m = Model(); o = "crepi#b5785a"; m.lathe("rideau#3a2c26", [(18.6, 0), (18.6, 139)], 72); m.lathe("solide", [(19.5, 0), (19.5, 150), (0, 165)], 16, smooth=False); n = 48
    for k in range(n):
        with m.at(yaw=k * 360 / n), m.at(z=18.7): m.extrude(o, Polygon([(-.72, 6), (-.30, 6), (-.30, 139), (-.72, 139)]), -.4, .75); m.extrude(o, Polygon([(.30, 6), (.72, 6), (.72, 139), (.30, 139)]), -.4, .75); m.box(o, (0, 0, .3), (.9, 6, 1.6))
        with m.at(yaw=(k + .5) * 360 / n), m.at(z=19): m.extrude(o, rect(-1.27, 139, 1.27, 149).difference(arch(1.7, 6.8, "plein", 0, 140)), -.7, .5); m.box(o, (0, 149, 0), (2.6, .8, 1.6))
    for y in np.arange(6, 139, 3.2): m.lathe(o, [(18.6, y), (19.05, y), (19.05, y + .9), (18.6, y + .9)], 72)
    m.lathe(o, [(20.4, 5.2), (20.4, 6.4), (18.6, 6.4)], 72); m.lathe("gravier", [(18.9, 141), (0, 141.2)], 48); R = 14.6; Q = [(R * cos(t), 146, R * sin(t)) for t in np.linspace(PI / 4, TAU + PI / 4, 5)[:-1]]; top = (0, 165, 0)
    m.box("rideau#3a2c26", (0, 141, 0), (R * 1.41, 5, R * 1.41)); m.add("verriere", [[Q[(i + 1) % 4], Q[i], top] for i in range(4)])
    for i in range(4):
        a, b = np.array(Q[i]), np.array(Q[(i + 1) % 4]); t = np.array(top, float); m.rod("acier", a, t, .22, seg=6)
        for k in range(1, 9): p, q = a + (t - a) * k / 9, b + (t - b) * k / 9; m.rod("acier", p, q, .09, seg=4); m.rod("acier", a + (b - a) * k / 9, (a + (b - a) * k / 9) + (t - (a + b) / 2) * (1 - abs(2 * k / 9 - 1)), .09, seg=4)
    return m


def cma_cgm():
    """Tour de Zaha Hadid : deux voiles courbes qui se pincent puis s'évasent, nervures verticales."""
    m = Model()
    def wing(cx, cz, H, a, b, lean, gl):
        def ring(t, k=1.): h = a * (1 - .30 * sin(PI * min(1, t * 1.05)) ** 1.3 + .22 * max(0, .25 - t) * 4 * .5); return [(cx + lean * sin(t * PI / 2) + k * h * (abs(cos(q)) ** .62) * np.sign(cos(q)), t * H, cz + k * b * (1 - .16 * sin(PI * t)) * (abs(sin(q)) ** .75) * np.sign(sin(q))) for q in np.linspace(TAU, 0, 57)]
        T = np.linspace(0, 1, 40); P = np.array([ring(t) for t in T]); m.sheet(gl, P); m.sheet("solide", P[::6, ::7])
        for j in range(0, 56, 2): [m.rod("acier#7e8a96", P[i, j], P[min(i + 3, 39), j], .16, seg=4) for i in range(0, 39, 3)]
        for y in np.arange(4, H, 4.1): R = ring(y / H, 1.012); R2 = ring((y + .5) / H, 1.012); m.sheet("acier#8d99a5", np.array([R, R2]))
        c = np.array(ring(1)); m.add("acier#7e8a96", [[c.mean(0), c[k], c[k + 1]] for k in range(56)])
    wing(-4, -2, 147, 13, 9.5, 2.5, "rideau#33495e"); wing(9, 7, 112, 8.5, 6.5, -3.2, "rideau#4d6a80"); m.box("rideau#1b2835", (3, 0, 3), (12, 108, 8)); m.lathe("beton", [(24, 0), (24, .8), (23, 1), (0, 1)], 48); return m


def pyramide():
    """Pyramide du Louvre : losanges de verre, bassins triangulaires et trois pyramidions."""
    m = Model("granit#b8b2a6"); base = 17.7
    def pyr(b, h, n, r):
        C = [np.array(q, float) for q in ((-b, 0, b), (b, 0, b), (b, 0, -b), (-b, 0, -b))]; T = np.array((0, h, 0), float); m.add("verre", [[C[i], C[(i + 1) % 4], T] for i in range(4)]); m.add("solide", [[C[i], C[(i + 1) % 4], T] for i in range(4)])
        for i in range(4):
            a, c = C[i], C[(i + 1) % 4]; m.rod("acier", a, T, r * 1.9, seg=6); m.rod("acier", a, c, r * 1.9, seg=6)
            for k in range(1, n): t = k / n; e = a + (c - a) * t; m.rod("acier", e, a + (T - a) * t, r, seg=4); m.rod("acier", e, c + (T - c) * (1 - t), r, seg=4)
            for k in range(0, n, 3): t = (k + 1) / n; m.rod("acier", a + (T - a) * t, c + (T - c) * t, r * .8, seg=4) # tirants
    pyr(base, 21.6, 18, .065)
    for f in range(4): # bassins
        with m.at(yaw=90 * f):
            q = Polygon([(-15, 30), (15, 30), (0, 19.4)]); m.prism(m.S, q.buffer(.6, join_style=2), 0, .55); m.prism("eau", q.buffer(-.3, join_style=2), .5, .6, solid=False)
            for k in (-7, 0, 7): m.rod("ecume", (k, .6, 27), (k, 3.6 - abs(k) * .1, 27), .1, .03, 6)
            if f != 3:
                with m.at(0, 0, 38): pyr(4., 4.9, 7, .05)
    m.extrude("noir", rect(-3, 0, 3, 3.4), base - .6, base + .1); m.box("acier", (0, 3.4, base + .4), (6.6, .25, 1.6)); return m


def pompidou():
    """Centre Pompidou : ossature blanche au-dehors, chenille vitrée à l'ouest, tuyaux de couleur à l'est."""
    m = Model(); L, H = 166., 42.; w = "blanc"
    with m.at(z=-8):
        for f in range(6): y = f * 7.; m.box("rideau#5b6a72", (0, y + .7, 0), (L - 8, 6.3, 44)); m.box("acier#9aa0a2", (0, y, 0), (L - 4, .7, 47))
        m.box(None, (0, 0, 0), (L, H, 48), True); m.box("gravier", (0, H, 0), (L - 4, .4, 47))
        X = [-L / 2 + 1 + k * (L - 2) / 13 for k in range(14)]
        for e in (-1, 1):
            Z = e * 26.5
            for x in X: m.rod(w, (x, 0, e * 24), (x, H + 1.5, e * 24), .43, .36, 12); m.rod(w, (x, 0, e * 31), (x, H, e * 31), .1, seg=6); [m.rod(w, (x, f * 7 + .5, e * 22.5), (x, f * 7 + .3, e * 31), .32, .14, 8) for f in range(1, 7)] # gerberettes
            for f in range(1, 7): m.rod(w, (X[0], f * 7 + .4, e * 31), (X[-1], f * 7 + .4, e * 31), .17, seg=6)
            for a, b in zip(X, X[1:]): [m.rod(w, p, q, .06, seg=4) for f in range(6) for p, q in (((a, f * 7 + .4, e * 31), (b, f * 7 + 7.4, e * 31)), ((b, f * 7 + .4, e * 31), (a, f * 7 + 7.4, e * 31)))]
        for f in range(1, 7): m.box("acier#9aa0a2", (0, f * 7 - .1, 28), (L, .16, 5)); m.balustrade((-L / 2, f * 7, 30.4), (L / 2, f * 7, 30.4), 1.1, w, 2.)
        def tube(a, b): # chenille : verre au-dessus, rouge dessous
            a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); up = np.array([-d[1], d[0], 0]); out = np.array([0, 0, 1.]); n = max(2, int(np.linalg.norm(b - a) / 2.4)); S0 = np.linspace(0, 1, n + 1)
            for mat, t0, t1 in (("verre", 0, PI), ("rouge", PI, TAU)): t = np.linspace(t1, t0, 13); m.sheet(mat, [[p + 1.9 * (up * sin(q) + out * cos(q)) for q in t] for p in (a, b)])
            for t in S0: p = a + (b - a) * t; [m.rod(w, p + 1.93 * (up * sin(q) + out * cos(q)), p + 1.93 * (up * sin(q + .4) + out * cos(q + .4)), .07, seg=4) for q in np.arange(0, PI, .4)]
        x, y = -76., 3.
        for k in range(5): tube((x, y, 34), (x + 13.5, y + 7, 34)); tube((x + 13.5, y + 7, 34), (x + 27, y + 7, 34)); x += 27; y += 7
        tube((x, y, 34), (80, y, 34)); r = np.random.default_rng(3); C = ("bleu", "bleu", "vert_tuyau", "bleu", "jaune", "vert_tuyau", "bleu", "rouge")
        for k in range(44): # façade technique, côté rue du Renard
            x = -79 + k * 3.65; q = float(r.choice([.55, .8, 1.15, 1.5])); c = C[k % 8]; h = float(r.uniform(34, 45)); m.rod(c, (x, 1, -28 - q * .3), (x, h, -28 - q * .3), q, seg=14); [m.rod("acier", (x, u, -28 - q * .3), (x, u + .25, -28 - q * .3), q * 1.08, seg=14) for u in np.arange(6, h, 7)]
            if k % 3 == 0: u = float(r.integers(1, 6)) * 7 + 2; m.rod(c, (x, u, -29.4), (x + float(r.uniform(6, 18)), u, -29.4), q * .6, seg=12)
        for k in range(4): x = -60 + k * 38; m.box("rouge", (x, H + .4, -16), (9, 5, 8)); m.box("blanc", (x + 14, H + .4, -10), (12, 3.4, 9)); [m.rod("bleu", (x + 11 + q * 3, H + 3, -10), (x + 11 + q * 3, H + 8, -10), 1.1, seg=14) for q in range(3)]
        for x in (-52, 8, 60): m.box("rouge", (x, 0, -31.6), (4.4, H + 5, 3.4)); [m.box("vitre", (x, 2 + f * 7, -33.36), (2.4, 3.4, .1)) for f in range(6)]
    for k in range(5): # manches à air de la piazza
        with m.at(-30 + k * 7, 0, 30, yaw=20 * k - 40):
            t = np.linspace(0, PI / 2, 8); path = [(0, 0), (0, 4.4)] + [(1.6 - 1.6 * cos(q), 4.4 + 1.6 * sin(q)) for q in t]; A = np.linspace(TAU, 0, 21); R = [1.] * 7 + [1.25, 1.8, 2.05][:len(path) - 7]; P = []
            for i, (z, y) in enumerate(path): d = 0 if i < 2 else t[i - 2]; P.append([(R[i] * cos(q), y + R[i] * sin(q) * sin(d) * -1, z + R[i] * sin(q) * cos(d)) for q in A])
            m.sheet(w, P, both=True); m.box(None, (0, 0, 0), (1.8, 5, 1.8), True)
    return m


def moulin():
    """Cabaret de Pigalle : moulin rouge sur le toit, ailes à ampoules, marquise et enseignes."""
    m = Model("crepi#b8a58c"); r = "rouge"; W = 46.; m.mass((0, 0, -8), (W, 12.5, 30), "crepi#9c3b30"); m.cornice((0, 11.8, -8), W, 30, 1., "blanc"); m.box("zinc", (0, 12.5, -8), (W - 1, .3, 29))
    with m.at(z=7): # façade
        for k in range(9): x = (k - 4) * 5.; o = arch(2.4, 2.6, y=6.6, x=x); m.extrude("vitrine", o, -.1, .06); m.extrude("blanc", arch(3., 2.6, y=6.4, x=x).difference(o), -.1, .3); m.extrude("vitrine", rect(x - 1.9, .3, x + 1.9, 3.8), -.1, .08); m.box("blanc", (x - 2.5, 0, .2), (.5, 11.6, .5))
        m.box(r, (0, 4.2, 1.8), (W * .62, .8, 3.8)); [m.ell("neon#ffb45c", (-14 + k * .7, 4.1, 3.6), (.11, .11, .11), 6) for k in range(41)]; [m.box("neon#ff3b26", (0, y, 3.72), (W * .62, .08, .06)) for y in (4.3, 4.9)]
        m.box("rouge_sombre", (0, 12.9, .1), (21, 3, .5)); m.text("neon#ff4a30", "MOULIN ROUGI", (0, 13.5, .4), 1.8); m.text("neon#ffd9a0", "DÎNER · SPECTACLE · ADDITION", (0, 5.2, 3.75), .62, .1)
    with m.at(0, 12.5, -1): # le moulin
        m.lathe(r, [(5.4, 0), (4.9, 1), (3.4, 10.4), (3.8, 10.8), (3.8, 11.3)], 8, smooth=False); m.lathe(r, [(4.1, 11.3), (3.6, 12.6), (2.2, 14.2), (.3, 15.2), (0, 15.3)], 24); m.box(None, (0, 0, 0), (8, 14, 8), True)
        for k in range(8):
            with m.at(yaw=45 * k + 22.5): a = np.array((0, 1., 4.55)); b = np.array((0, 10.2, 3.2)); [m.box("rouge_sombre", (0, y, 4.55 - (y - 1) * .147), (3.3 - .14 * y, .07, .12)) for y in np.arange(1.2, 10, .45)]
            if k % 2 == 0:
                with m.at(yaw=45 * k + 22.5): [m.box("vitrine", (0, y, 4.62 - (y - 1) * .147), (.9, 1.3, .1)) for y in (2.6, 6.4)]
        m.balustrade((-4.6, 4.4, 4.6), (4.6, 4.4, 4.6), 1., "bois", .5); m.box("bois", (0, 4.2, 4.2), (9.4, .2, 1.4))
        with m.at(0, 11, 5.3): # ailes
            m.rod("bois", (0, 0, -2), (0, 0, .5), .4, .3, 12)
            for k in range(4):
                with m.at(roll=90 * k + 28):
                    m.box(r, (0, 0, .1), (.34, 11.4, .28)); [m.box("bois", (.95 if i else .95, 2.4 + i * .82, .1), (1.9, .1, .1)) for i in range(11)]; [m.box("bois", (x, 2.2, .1), (.1, 9, .1)) for x in (.9, 1.85)]; m.box("toile", (.95, 2.4, .02), (1.75, 8.4, .04))
                    for i in range(17): m.ell("neon#ff5a38", (0, 1.2 + i * .62, .34), (.12, .12, .1), 6); m.ell("neon#ffb060", (1.9, 2.3 + i * .52, .2), (.09, .09, .08), 6)
    return m


def eiffel():
    """Tour Eiffel, vrai treillis : quatre piliers inclinés à caissons, arches décoratives, trois étages, flèche."""
    m = Model("pierre#b9ae9a"); g = "fer_eiffel"
    legs = [(4, 51, 12.6), (20, 41.6, 11.2), (38, 33.6, 9.8), (57, 27, 8.4), (76, 21.2, 7.2), (95, 16.6, 6.2), (115, 12.8, 5.4), (137, 8.8, 4.8), (160, 5.4, 4.6), (186, 3.6, 3.6)]
    def panel(A, B, C, D, r, sub): # caisson A-B (bas) C-D (haut) : croix de Saint-André, elle-même en treillis
        A, B, C, D = (np.array(q, float) for q in (A, B, C, D))
        for p, q in ((A, D), (B, C)):
            u = np.cross(q - p, np.cross(B - A, C - A)); u = u / np.linalg.norm(u) * r * 1.7; m.rod(g, p + u, q + u, r * .5, seg=4); m.rod(g, p - u, q - u, r * .5, seg=4)
            for k in range(sub): a, b = p + (q - p) * k / sub, p + (q - p) * (k + 1) / sub; m.rod(g, a + u * (1 if k % 2 else -1), b + u * (-1 if k % 2 else 1), r * .28, seg=4)
        m.rod(g, C, D, r, seg=4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.taper(m.S, (sx * 51, 0, sz * 51), (14.6, 14.6), 4.4, (13.4, 13.4), True); m.cornice((sx * 51, 3.6, sz * 51), 26.8, 26.8, 1.); m.box(m.S, (sx * 51, 4.4, sz * 51), (26.4, .3, 26.4))
            for (y0, c0, h0), (y1, c1, h1) in zip(legs, legs[1:]):
                n = 3 if y0 < 57 else 2
                for k in range(n):
                    t0, t1 = k / n, (k + 1) / n; L = lambda a, b, t: a + (b - a) * t; ya, yb, ca, cb, ha, hb = L(y0, y1, t0), L(y0, y1, t1), L(c0, c1, t0), L(c0, c1, t1), L(h0, h1, t0), L(h0, h1, t1); Q = ((-1, -1), (1, -1), (1, 1), (-1, 1)); P = lambda q, y, c, h: (sx * c + q[0] * h, y, sz * c + q[1] * h); r = .34 if ya < 60 else .24
                    for i in range(4):
                        a, b = Q[i], Q[(i + 1) % 4]; m.rod(g, P(a, ya, ca, ha), P(a, yb, cb, hb), r * 1.9, r * 1.8, 4); panel(P(a, ya, ca, ha), P(b, ya, ca, ha), P(a, yb, cb, hb), P(b, yb, cb, hb), r, 7 if ya < 60 else 4)
                    m.box("solide", (sx * (ca + cb) / 2, ya, sz * (ca + cb) / 2), (ha * 1.9, yb - ya, ha * 1.9)) if ya < 60 else None
            m.rod("rouge", (sx * 47, 12, sz * 47), (sx * 44, 17, sz * 44), 1.2, seg=6) if sx * sz > 0 else None
    for y0, y1, a, b in [(186 + k * 7.3, 193.3 + k * 7.3, 7.2 - k * .30, 6.9 - k * .30) for k in range(12)]: # fût unique jusqu'au sommet
        Q = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        for i in range(4): p, q = Q[i], Q[(i + 1) % 4]; f = lambda s, y, w: (s[0] * w, y, s[1] * w); m.rod(g, f(p, y0, a), f(p, y1, b), .42, .38, 4); panel(f(p, y0, a), f(q, y0, a), f(p, y1, b), f(q, y1, b), .2, 3); mid = lambda y, w: ((p[0] + q[0]) / 2 * w, y, (p[1] + q[1]) / 2 * w); m.rod(g, mid(y0, a), mid(y1, b), .2, seg=4)
    for f in range(4): # arches et frises
        with m.at(yaw=90 * f):
            c = lambda t, R: (-R * cos(t), 13 + (R + 1.5) * sin(t), 40.4 - 9.6 * sin(t) ** 1.2); N = 44; T = np.linspace(.08, PI - .08, N + 1)
            for a, b in zip(T, T[1:]):
                for R in (37.4, 34.2): m.rod(g, c(a, R), c(b, R), .5 if R > 35 else .34, seg=5)
                m.rod(g, c(a, 37.4), c(b, 34.2), .15, seg=4); m.rod(g, c(a, 34.2), c(b, 37.4), .15, seg=4)
            for yy, w, z, n in ((51.6, 34.6, 34.6, 40), (111.8, 18.4, 18.4, 24)): # poutres treillis sous les étages
                h = 5.2 if yy < 60 else 4.
                for k in range(n): x0, x1 = -w + 2 * w * k / n, -w + 2 * w * (k + 1) / n; m.rod(g, (x0, yy, z), (x1, yy + h, z), .15, seg=4); m.rod(g, (x1, yy, z), (x0, yy + h, z), .15, seg=4); m.rod(g, (x0, yy, z), (x0, yy + h, z), .13, seg=4)
                m.box(g, (0, yy - .4, z), (2 * w, .7, .8)); m.box(g, (0, yy + h, z), (2 * w + 1, .8, 1.2))
            for yy, w in ((57.6, 36.2), (116.4, 19.6)): # galerie à arcades et noms des savants
                n = round(w / 1.6); m.box(g, (0, yy - 1.2, w), (2 * w, 1.3, .3)); [m.box("or", (-w + 2 * w * (k + .5) / 18, yy - .85, w + .16), (2 * w / 18 * .62, .55, .05)) for k in range(18)] if yy < 60 else None
                m.extrude(g, rect(-w, yy + .1, w, yy + 4.4).difference(unary_union([arch(2 * w / n * .84, 2.5, x=-w + 2 * w * (k + .5) / n, y=yy + 1.2) for k in range(n)])), w - .25, w); m.balustrade((-w, yy, w - .1), (w, yy, w - .1), 1.2, g, .5)
    for yy, w, d in ((56.8, 36.4, 18), (115.8, 19.8, 9)): # planchers évidés, pavillons
        for f in range(4):
            with m.at(yaw=90 * f): m.box(g, (0, yy, (w + d) / 2 - .5), (2 * w, .8, w - d)); m.box("solide", (0, yy, (w + d) / 2 - .5), (2 * w, .8, w - d)); m.box(g, (0, yy + 4.4, w - 2), (2 * w, .4, 4.6)); m.box("vitrine" if f % 2 == 0 else "vitre", (0, yy + .8, w * .66), (w * .95, 5. if yy < 60 else 3.4, w * .2)); m.box(g, (0, yy + (5.8 if yy < 60 else 4.2), w * .66), (w, .5, w * .24))
    m.box(g, (0, 273.4, 0), (15, .8, 15)); m.box("vitrine", (0, 274.2, 0), (12.4, 3.2, 12.4)); m.box(g, (0, 277.4, 0), (14.4, .5, 14.4)); [m.balustrade(a, b, 1.8, g, .6) for a, b in (((-7, 277.9, 7), (7, 277.9, 7)), ((-7, 277.9, -7), (7, 277.9, -7)), ((-7, 277.9, -7), (-7, 277.9, 7)), ((7, 277.9, -7), (7, 277.9, 7)))]
    m.lathe(g, [(4.4, 277.9), (4.2, 282), (3, 285), (1.6, 288), (1.5, 294)], 12); m.lathe("neon#ffe8b0", [(1.2, 294), (1.2, 296)], 12); m.truss(g, (0, 296, 0), (0, 318, 0), 1.6, .8, 14, .06, .1); m.rod("blanc", (0, 318, 0), (0, 330, 0), .4, .1); [m.box("blanc", (x, y, z), (.5, 2.4, .5)) for y in (300, 306, 312) for x, z in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    return m


# --- stades ---------------------------------------------------------------------------------------

def bowl(m, rx, rz, H, seat, rows=34, px=55., pz=37., gates=(0, 90, 180, 270)):
    """Tribunes en gradins entre la pelouse (px × pz) et l'enceinte (rx × rz), percées de quatre tunnels ; x = grand axe, H(angle) = hauteur."""
    A = np.linspace(0, 360, 181); inside = lambda a: outside(a) / ((abs(rx * cos(a)) / (px + 3)) ** 4.8 + (abs(rz * sin(a)) / (pz + 3)) ** 4.8) ** (1 / 4.8); outside = lambda a: np.array([rx * cos(a), rz * sin(a)])
    at = lambda a, t: inside(a) * (1 - t) + outside(a) * t; P = lambda a, t, y: (at(a, t)[0], y, -at(a, t)[1]); tier = lambda t: 0 if t < .45 else 1 if t < .62 else 2; Y = lambda a, t: 1.2 + H(a) * t ** 1.25 + tier(t) * 1.6
    for a0, a1 in zip(A, A[1:]):
        r0, r1 = math.radians(a0), math.radians(a1); low = 0.
        for g in gates: # tunnel de 4,4 m sous les gradins, joues de béton
            if min(abs(a0 - g), abs(a1 - g), abs(a0 - g - 360), abs(a1 - g - 360)) < 1:
                low = next(k for k in range(rows) if min(Y(r0, k / rows), Y(r1, k / rows)) > 4.9) / rows; e = r0 if abs(a1 % 360 - g) < 1 else r1; q = [[P(e, k / 8, 0), P(e, (k + 1) / 8, 0), P(e, (k + 1) / 8, Y(e, (k + 1) / 8)), P(e, k / 8, Y(e, k / 8))] for k in range(8)]
                for mat in ("beton", "solide"): m.quads(mat, q); m.quads(mat, [f[::-1] for f in q])
        foot = 4.6 if low else 0.; prev = (foot, foot)
        for k in range(rows):
            t0, t1 = k / rows, (k + 1) / rows
            if t0 < low: continue
            y = (Y(r0, t0), Y(r1, t0)); mat = "beton" if int(round(a0 / 2)) % 9 == 0 else seat[(tier(t0) + (k * 7 + int(a0 * 3)) % 23 // 22) % len(seat)]
            m.quads("beton", [[P(r0, t0, y[0]), P(r1, t0, y[1]), P(r1, t0, prev[1]), P(r0, t0, prev[0])]]); m.quads(mat, [[P(r0, t1, y[0]), P(r1, t1, y[1]), P(r1, t0, y[1]), P(r0, t0, y[0])]]); prev = y
            if k % 5 == 0: t2 = min(1, t0 + 5 / rows); m.quads("solide", [[P(r0, t0, y[0]), P(r1, t0, y[1]), P(r1, t2, Y(r1, t2)), P(r0, t2, Y(r0, t2))][::-1]])
        T = np.linspace(low, 1, 7); Z = lambda a, t: max(foot, Y(a, t) - 2.4) # sous-face, puis garde-corps haut
        m.quads("beton", [[P(r0, t, Z(r0, t)), P(r1, t, Z(r1, t)), P(r1, u, Z(r1, u)), P(r0, u, Z(r0, u))] for t, u in zip(T, T[1:])]); q = [P(r0, 1, Y(r0, 1) - 2.4), P(r1, 1, Y(r1, 1) - 2.4), P(r1, 1, prev[1] + 1.1), P(r0, 1, prev[0] + 1.1)]; m.quads("beton", [q, q[::-1]])
        if not low: m.quads("solide", [[P(r0, 0, 0), P(r1, 0, 0), P(r1, 0, 3), P(r0, 0, 3)][::-1], [P(r0, 0, 0), P(r1, 0, 0), P(r1, 0, 3), P(r0, 0, 3)], [P(r0, 1, 0), P(r1, 1, 0), P(r1, 1, prev[1]), P(r0, 1, prev[0])]])
    m.box("gazon", (0, -.02, 0), (2 * px, .08, 2 * pz)); [m.box("gazon_clair", (-px + (k + .5) * 2 * px / 14, 0, 0), (2 * px / 14, .075, 2 * pz)) for k in range(0, 14, 2)]
    X, Z = 52.5, 34.; line = lambda x, z, w, d: m.box("blanc", (x, .02, z), (w, .07, d))
    for e in (-1, 1): line(0, e * Z, 2 * X, .14); line(e * X, 0, .14, 2 * Z); line(e * (X - 16.5), 0, .14, 40.3); [line(e * (X - 8.25), q * 20.15, 16.5, .14) for q in (-1, 1)]; line(e * (X - 5.5), 0, .14, 18.3); [line(e * (X - 2.75), q * 9.15, 5.5, .14) for q in (-1, 1)]; [m.rod("blanc", (e * X, 0, q * 3.66), (e * X, 2.44, q * 3.66), .07) for q in (-1, 1)]; m.rod("blanc", (e * X, 2.44, -3.66), (e * X, 2.44, 3.66), .07); m.box("filet", (e * (X + 1), 0, 0), (1.9, 2.3, 7.3))
    line(0, 0, .14, 2 * Z); t = np.linspace(0, TAU, 41); [m.rod("blanc", (9.15 * cos(a), .06, 9.15 * sin(a)), (9.15 * cos(b), .06, 9.15 * sin(b)), .07, seg=4) for a, b in zip(t, t[1:])]
    for e in (-1, 1): # panneaux publicitaires
        m.box("bleu", (0, 0, e * (pz + .6)), (2 * X - 8, .95, .15)); m.box("neon#d8e4ff", (e * 0, .2, e * (pz + .5)), (2 * X - 10, .5, .16))


def stade_de_france():
    """Disque plat suspendu à dix-huit aiguilles, anneau de verre au-dessus de la pelouse."""
    m = Model("beton#c9c7c1"); rx, rz = 132., 112.; bowl(m, rx, rz, lambda a: 27, ("siege#8d959b", "siege#a7adb1", "siege#7d858c")); n = 144; A = np.linspace(TAU, 0, n + 1)
    def shell(mat, prof, both=False): m.sheet(mat, [[((kx) * cos(a), y, (kz) * sin(a)) for a in A] for kx, kz, y in prof], both=both)
    shell("coque", [(74, 50, 42.5), (92, 70, 44.6), (120, 100, 45.4), (146, 124, 44.4), (156, 134, 42.6), (158, 136, 41.4)]); shell("coque_dessous", [(158, 136, 41.4), (154, 132, 39.6), (130, 108, 38.8), (92, 70, 40.4), (74, 50, 42.)]); shell("verre", [(58, 34, 41.6), (74, 50, 42.5)], True); shell("coque", [(74, 50, 42.), (74, 50, 42.5)]); shell("neon#cfe0ff", [(73.6, 49.6, 41.7), (73.6, 49.6, 41.95)])
    for k in range(18): # aiguilles, câbles, poteaux
        a = (k + .5) * TAU / 18; c, s_ = cos(a), sin(a); P = (136 * c, 0, 114 * s_); m.rod("blanc", P, (P[0], 66, P[2]), .75, .12, 12); m.box(None, (P[0], 0, P[2]), (1.6, 40, 1.6), True); [m.rod("acier", (P[0], 64, P[2]), (rx2 * c, y, rz2 * s_), .11, seg=4) for rx2, rz2, y in ((78, 54, 43), (108, 86, 45.2), (156, 134, 42.6))]
    for k in range(54): # portiques de l'enceinte
        a = (k + .5) * TAU / 54; c, s_ = cos(a), sin(a); g = lambda q, y: ((rx + q) * c, y, (rz + q) * s_); m.rod("beton#c9c7c1", g(6, 0), g(-2, 32), .75, .5, 8); m.rod("beton#c9c7c1", g(-14, 0), g(4, 22), .6, .45, 8)
    for y, q in ((7.4, 7), (14.4, 6), (21.4, 4.6), (29, 2)): shell("beton#c9c7c1", [(rx - 14, rz - 14, y), (rx + q, rz + q, y), (rx + q, rz + q, y - .9), (rx - 14, rz - 14, y - .9)]); shell("acier", [(rx + q, rz + q, y), (rx + q, rz + q, y + 1.1)], True)
    for a0 in np.arange(0, 360, 15): # escaliers extérieurs
        if min(a0 % 90, 90 - a0 % 90) < 8: continue
        a = math.radians(a0); c, s_ = cos(a), sin(a)
        with m.at((rx + 12) * c, 0, (rz + 12) * s_, yaw=math.degrees(math.atan2(c / rx, s_ / rz))): [m.box("beton#b5b3ad", (0, k * .5, 7 - k * .55), (5, .5, .6)) for k in range(28)]
    shell("vitrine", [(rx - 6, rz - 6, 4.4), (rx - 6, rz - 6, 0)][::-1]); m.text("blanc", "STADE DE FRANCE", (0, 31.4, rz + 4.6), 4.2, .5); return m


def velodrome():
    """Stade Vélodrome : grande vague de membrane blanche sur résille d'acier."""
    m = Model("beton#d2d0ca"); rx, rz = 104., 92.; bowl(m, rx, rz, lambda a: 34, ("siege#e8ecee", "siege#4aa3d8", "siege#e8ecee")); n = 192; A = np.linspace(TAU, 0, n + 1)
    top = lambda a: 50 + 12 * cos(2 * a) * (-1) + 2.2 * cos(4 * a)
    def P(t, a): # t : 0 bord intérieur, 1 pied extérieur
        ix, iz = 58 * abs(cos(a)) ** .7 * np.sign(cos(a)), 40 * abs(sin(a)) ** .7 * np.sign(sin(a)); H = top(a); ox, oz = 124 * cos(a), 121 * sin(a)
        if t < .62: u = t / .62; x, z = ix + (ox * .97 - ix) * u, iz + (oz * .97 - iz) * u; y = H - 9 + 11 * sin(u * PI * .62) - 1.2 * sin(u * PI) * (1 + cos(48 * a)) * .5
        else: u = (t - .62) / .38; k = .97 + .055 * sin(u * PI * .62) - .035 * u; x, z = ox * k, oz * k; y = (H - 9 + 11 * sin(PI * .62)) * (1 - u) + 13 * u
        return (x, y, z)
    T = np.linspace(0, 1, 19); G = np.array([[P(t, a) for a in A] for t in T]); m.sheet("membrane", G, both=True); up = G * [1.004, 1, 1.004] + [0, .3, 0]
    for i in range(len(T) - 1): # résille en losanges
        for j in range(0, n, 4): m.rod("acier#aeb6bc", up[i, j], up[i + 1, (j + 4) % n], .2, seg=4); m.rod("acier#aeb6bc", up[i, (j + 4) % n], up[i + 1, j], .2, seg=4)
    for i in (0, len(T) - 1): [m.rod("acier#c9ced2", G[i, j], G[i, j + 2], .7, seg=6) for j in range(0, n, 2)]
    for j in range(0, n, 8): x, y, z = G[-1, j]; m.rod("blanc", (x * .955, 0, z * .955), (x, y, z), .55, .4, 8)
    ring = [(118 * cos(a), 116 * sin(a)) for a in A]; m.sheet("vitrine", [[(x * .93, y, z * .93) for x, z in ring] for y in (11.5, 1.)][::-1]); [m.sheet("beton", [[(x * k, y, z * k) for x, z in ring] for k, y in ((.93, yy), (1., yy), (1., yy - .7), (.93, yy - .7))]) for yy in (12.2, 6.4)]
    return m


def beaujoire():
    """Stade de la Beaujoire (Nantes) : tribunes en vague, hautes sur les côtés, voiles de béton rayonnants, deux toits blancs en croissant, sièges jaunes et verts."""
    c = "beton#c4c0b6"; m = Model(c); rx, rz = 95., 83.; j, v = "siege#f2c80f", "siege#0d6b35"
    H = lambda a: 11 + (16.5 if sin(a) > 0 else 9.5) * abs(sin(a)) ** 1.5 # ouest (+) 33 m sous toiture, est 22 m
    bowl(m, rx, rz, H, (j, j, v), rows=30, px=54., pz=36.); top = lambda a: H(a) + 4.4; g = lambda a, q, y: ((rx + q) * cos(a), y, -(rz + q) * sin(a))
    for k in range(80): # voiles porteurs évasés vers le haut, percés à hauteur de coursive
        a = (k + .5) * TAU / 80; h = top(a)
        if min(k % 20, 19 - k % 20) < 1: continue
        n = np.array([cos(a) / rx, sin(a) / rz]); n /= np.linalg.norm(n); x, _, z = g(a, 0, 0)
        with m.at(x, 0, z, yaw=math.degrees(math.atan2(n[1], n[0]))): # plan XY = coupe radiale, x vers l'extérieur
            f = Polygon([(-13, 0), (-1.2, 0), (1.2, h * .45), (5.2, h - 1), (5.6, h + .8), (4.2, h + .8), (0, h - 1.4), (-9, h * .52)]).difference(arch(3.6, 2.6, x=-6.4)); m.extrude(c, f, -.32, .32, back=True); m.box(None, (-1.6, 0, 0), (1.6, h * .6, .8), True)
    A = np.linspace(0, TAU, 161); ring = lambda q0, q1, y0, y1, mat, both=False: m.sheet(mat, [[g(a, q0, y0(a)) for a in A], [g(a, q1, y1(a)) for a in A]][::-1], both=both)
    gap = lambda y: (lambda a: y) # coursives, garde-corps, bandeau de rive qui suit la vague
    ring(-12, 1.4, gap(5.), gap(5.), "beton"); ring(1.4, 1.4, gap(5.), gap(4.3), c, True); ring(1.4, 1.4, gap(6.1), gap(5.), v, True); ring(1.4, -12, gap(4.3), gap(4.3), "beton")
    ring(4.9, 5.3, lambda a: top(a) + .9, lambda a: top(a) - .7, j, True); ring(0, 5.2, lambda a: top(a) - .3, lambda a: top(a) + .8, c, True); ring(-11, -11, gap(4.3), gap(0.), "vitrine", True)
    for side in (1, -1): # toits en croissant : porte-à-faux maximal au milieu, pointe aux extrémités
        U = np.linspace(-1, 1, 45); W = np.linspace(0, 1, 9); reach = lambda u: 34 * (1 - abs(u) ** 2.4) ** .8 + .6
        def q(u, w): # w : 0 rive extérieure, 1 bord intérieur
            a = side * (PI / 2 + u * 1.06); y = top(a) + 3.2 + 4.2 * (1 - u * u) * (.25 + .75 * w) + 1.2 * sin(w * PI); x, _, z = g(a, 5.4, 0); l = math.hypot(x, z); d = reach(u); return (x - x / l * d * w * .55, y, z - np.sign(z) * d * w * .95)
        G = np.array([[q(u, w) for w in W] for u in U]); G = G if side < 0 else G[::-1]; low = G - [0, .55, 0]; m.sheet("coque#eef0f0", G[:, ::-1]); m.sheet("coque#eef0f0", low)
        for e in (0, -1): [m.rod("blanc", G[i, e] - [0, .27, 0], G[i + 1, e] - [0, .27, 0], .38, seg=8) for i in range(len(U) - 1)]
        for i in range(2, len(U) - 2, 2): # fermes sous le toit, béquilles, projecteurs
            for w in range(8): p0, p1 = low[i, w], low[i, w + 1]; dep = [0, -1.9 * (1 - w / 8), 0]; dep1 = [0, -1.9 * (1 - (w + 1) / 8), 0]; m.rod("blanc", p0 + dep, p1 + dep1, .13, seg=6); m.rod("blanc", p0 + dep, p1, .08, seg=5); m.rod("blanc", p1, p1 + dep1, .07, seg=5)
            a = math.atan2(-low[i, 0][2] / rz, low[i, 0][0] / rx); [m.rod("blanc", g(a, r, top(a) - .5), low[i, w], .2, seg=8) for r, w in ((4.6, 0), (4.6, 1), (-1, 2))]; m.box("noir", low[i, -1] - [0, 1.15, 0], (2.6, .8, .5)); m.box("neon#eef4ff", low[i, -1] - [0, 1.1, np.sign(low[i, -1][2]) * .28], (2.3, .6, .06))
    with m.at(0, 0, -(rz + 5.9), yaw=180): m.text(j, "STADE DE LA BEAUJOIRE", (0, 24.2, 0), 3., .4); m.box(v, (0, 23.4, -.4), (62, 4.6, .4)) # façade ouest
    with m.at(0, 0, rz + 5.9): m.text(j, "ALLEZ LES CANARIS", (0, 18.2, 0), 2.6, .4); m.box(v, (0, 17.4, -.4), (46, 4.2, .4))
    for k in range(24): # drapeaux du parvis
        a = (k + .5) * TAU / 24; x, _, z = g(a, 13 + 2 * (k % 2), 0); m.rod("blanc", (x, 0, z), (x, 9, z), .07, .05, 8); m.sheet(j if k % 2 else v, [[(x + u * 2.4, y + .18 * sin(u * 4), z + .25 * sin(u * 6)) for u in np.linspace(0, 1, 9)] for y in (7.2, 8.8)], both=True)
    return m


# --- Marseille, Bordeaux, Lyon : suite --------------------------------------------------------------

def mucem():
    """Mucem : cube de verre drapé d'une dentelle de béton noir, passerelle vers le fort Saint-Jean."""
    from scipy.spatial import Voronoi
    m = Model("beton#2b2b2c"); W, H = 72., 18.5; r = np.random.default_rng(13); m.mass((0, 0, 0), (W - 9, H - 1, W - 9), "rideau#26343c"); [m.box("beton#3a3a3b", (0, y, 0), (W - 8, .5, W - 8)) for y in (5.8, 11.6, 17.4)]
    def lace(w, h, step): # réseau corallien : cellules de Voronoï évidées
        nx, ny = int(w / step), int(h / step * 1.5); p = np.array([((i + .5 * (j % 2) + r.uniform(-.34, .34)) * w / nx, (j + r.uniform(-.3, .3)) * h / ny) for i in range(-2, nx + 3) for j in range(-2, ny + 3)]); v = Voronoi(p); cut = []
        for g in v.point_region:
            c = v.regions[g]
            if c and -1 not in c: q = Polygon(v.vertices[c]).buffer(-.30).buffer(-.18).buffer(.18, 3); cut.append(q)
        return rect(0, 0, w, h).difference(unary_union(cut).intersection(rect(.3, .3, w - .3, h - .3)))
    for f in range(4):
        with m.at(yaw=90 * f), m.at(-W / 2, 0, W / 2):
            if f < 2: m.extrude(m.S, lace(W, H, 2.7), -.35, 0, back=True)
            else: m.extrude(m.S, lace(W * .45, H, 2.7), -.35, 0, back=True); [m.box(m.S, (W * .47 + k * 1.6, 0, -.4), (.35, H, .8)) for k in range(24)]
        with m.at(yaw=90 * f), m.at(z=W / 2 - 2.4): [m.rod(m.S, (x, 0, 0), (x + r.uniform(-1.6, 1.6), H, 0), .28, .2, 7) for x in np.linspace(-32, 32, 13)] # poteaux arborescents
    with m.at(-W / 2, H + 1.6, W / 2, pitch=-90): m.extrude(m.S, lace(W, W, 4.2), -.3, 0, back=True) # résille du toit
    m.box("beton#6b665f", (0, H - .5, 0), (W - 6, .4, W - 6)); m.box(None, (0, 0, W / 2 - .3), (W, H, .5), True); m.box(None, (W / 2 - .3, 0, 0), (.5, H, W), True)
    m.box(m.S, (18, H - 1.4, W / 2 + 32), (2.6, .7, 66), True); [m.box(m.S, (18 + e * 1.3, H - .7, W / 2 + 32), (.12, 1.2, 66), True) for e in (-1, 1)]; return m


def ombriere():
    m = Model(); X, Z = 11., 24.
    for a in (-1, 1):
        for k in range(4): m.rod("inox", (a * 7.6, 0, -18 + k * 12), (a * 7.6, 6.2, -18 + k * 12), .13, .13, 12); m.box(None, (a * 7.6, 0, -18 + k * 12), (.4, 6, .4), True)
    m.quads("miroir", [[(-X, 6.2, -Z), (X, 6.2, -Z), (X, 6.2, Z), (-X, 6.2, Z)]]); m.sheet("inox", [[(-X, 6.2, -Z), (X, 6.2, -Z), (X, 6.2, Z), (-X, 6.2, Z), (-X, 6.2, -Z)], [(-X * .96, 6.42, -Z * .98), (X * .96, 6.42, -Z * .98), (X * .96, 6.42, Z * .98), (-X * .96, 6.42, Z * .98), (-X * .96, 6.42, -Z * .98)]][::-1], smooth=False); m.box("zinc", (0, 6.38, 0), (2 * X * .96, .05, 2 * Z * .98)); return m


def cite_du_vin():
    """Cité du Vin : anneau replié et tour en carafe, bandes d'aluminium doré et de verre sérigraphié."""
    m = Model(); N, K = 72, 46; A = np.linspace(TAU, 0, N + 1)
    def body(prof, seed):
        P = []
        for y, a, b, cx, cz, tw in prof: t = math.radians(tw); P.append([(cx + a * cos(q) * cos(t) - b * sin(q) * sin(t), y + (.10 * a * cos(q - .8) if y > 45 else 0), cz + a * cos(q) * sin(t) + b * sin(q) * cos(t)) for q in A])
        P = np.array(P); bands = {}
        for i in range(len(P) - 1):
            for j in range(N): k = (j * 2 + i * 3 + seed) % 26; bands.setdefault("verriere" if k < 5 else "alu_dore" if k < 14 else "alu_dore#a99a72" if k < 20 else "alu_dore#cfc6ad", []).append([P[i, j], P[i, j + 1], P[i + 1, j + 1], P[i + 1, j]])
        [m.quads(q, v) for q, v in bands.items()]; m.sheet("solide", P[::4, ::6]); return P
    u = np.linspace(0, 1, 22); body([(y, 36 * (1 - .06 * (1 - t) ** 2) * (1 - t ** 5) ** .5 + .01, 25 * (1 - .06 * (1 - t) ** 2) * (1 - t ** 5) ** .5 + .01, 2, 0, 8) for t, y in zip(u, u * 13.5)], 0)
    prof = []
    for t in np.linspace(0, 1, K): y = 4 + 51 * t; w = 23 * (1 - t) ** 2.6 + 9.4 + 2.6 * max(0, t - .72) / .28; prof.append((y, w * 1.12, w * .86, -11 + 6 * sin(t * PI * .7), -2 + 4 * t, 30 + 95 * t))
    P = body(prof, 7); c = P[-1]; m.add("verriere", [[c.mean(0) + [0, .6, 0], c[k], c[k + 1]] for k in range(N)]); [m.rod("acier", c[k], c[(k + 3) % N], .22, seg=5) for k in range(0, N, 3)]; m.lathe("dalles", [(44, .12), (0, .14)], 48); m.box("vitrine", (12, 0, 22.6), (14, 5, 4)); m.box("alu_dore", (12, 5, 23), (16, .5, 7)); return m


def chaban():
    """Pont Chaban-Delmas : quatre pylônes effilés, travée levante en treillis d'acier."""
    m = Model()
    for a in (-1, 1):
        for b in (-1, 1):
            with m.at(a * 58, -6, b * 13):
                m.lathe("beton", [(8.5, 0), (8.5, 5), (6.5, 6.5), (0, 6.5)], 28, squash=.7); o = Point(0, 0).buffer(1, 14); m.prism("beton#d9d8d3", affinity.scale(o, 3.1, 2.2), 5, 83); m.prism("rideau#5e7f93", affinity.scale(o, 3.2, 1.0), 9, 80, solid=False); [m.prism("neon#7fb8ff", affinity.scale(o, 3.24, 1.04), y, y + .35, solid=False) for y in range(12, 80, 6)]; m.prism("acier", affinity.scale(o, 3.5, 2.6), 82, 86, solid=False)
        for z in (-9, 9): [m.rod("acier", (a * 57, 77, z), (a * 55.5, 52, z * .95), .07, seg=4)]
    for z in (-6, 6): # travée levée à mi-hauteur
        for k in range(28): x0, x1 = -55 + k * 110 / 28, -55 + (k + 1) * 110 / 28; m.rod("blanc", (x0, 49.6, z), (x1, 52.6, z) if k % 2 else (x1, 49.6, z), .16, seg=5); m.rod("blanc", (x0, 52.6, z), (x1, 49.6 if k % 2 == 0 else 52.6, z), .16, seg=5)
        m.box("blanc", (0, 52.5, z), (111, .5, .6)); m.box("blanc", (0, 49.2, z), (111, .5, .6))
    m.box("acier", (0, 50, 0), (111, .8, 22)); [m.balustrade((-55, 50.8, z), (55, 50.8, z), 1.2, "blanc", 1.6) for z in (-10.6, 10.6)]; return m


def grande_roue():
    """Grande roue : double jante en treillis, haubans, cabines vitrées, pieds en A ; axe selon X."""
    m = Model(); Y, R = 31., 27.; n = 36; w = "blanc"
    with m.at(y=Y, yaw=90):
        for z in (-1.7, 1.7):
            for r, t in ((R, .16), (R - 2.2, .12)):
                with m.at(z=z): m.ring(w, r, t, 108, 6)
            with m.at(z=z * 1.12): m.ring("neon#bcd4ff", R + .1, .07, 108, 5)
            for k in range(n * 2): a, b = k * PI / n, (k + 1) * PI / n; ra, rb = (R, R - 2.2) if k % 2 else (R - 2.2, R); m.rod(w, (ra * cos(a), ra * sin(a), z), (rb * cos(b), rb * sin(b), z), .06, seg=4)
            for k in range(n): a = k * TAU / n; m.rod(w, ((R - 2.2) * cos(a), (R - 2.2) * sin(a), z), (.9 * cos(a + .5), .9 * sin(a + .5), z * 1.7), .035, seg=4); m.rod("neon#d9e6ff", (R * .5 * cos(a), R * .5 * sin(a), z), (R * .9 * cos(a), R * .9 * sin(a), z), .03, seg=4) if k % 3 == 0 else None
        for k in range(n):
            a = k * TAU / n; m.rod(w, (R * cos(a), R * sin(a), -1.7), (R * cos(a), R * sin(a), 1.7), .09, seg=5)
            with m.at((R + .4) * cos(a), (R + .4) * sin(a) - 2.4, 0): m.box(w, (0, 0, 0), (1.9, .75, 2.)); m.box("vitre", (0, .75, 0), (1.8, 1.15, 1.9)); m.box(w, (0, 1.9, 0), (2., .14, 2.1)); [m.box(w, (i * .92, .7, j * .97), (.08, 1.25, .08)) for i in (-1, 1) for j in (-1, 1)]; m.rod(w, (0, 2, 0), (0, 2.5, 0), .06)
        m.rod(w, (0, 0, -4.6), (0, 0, 4.6), .8, seg=20)
    for x in (-4.2, 4.2):
        for z in (-1, 1): m.truss(w, (x * 1.35, .8, z * 11), (x, Y, z * .5), 1., .8, 22, .05, .1)
        m.rod(w, (x * 1.25, 9, -8), (x * 1.25, 9, 8), .14, seg=6)
    m.box("beton", (0, 0, 0), (15, .8, 26), True); m.box("rouge", (0, .8, 0), (5, .5, 10)); m.box("blanc", (6.4, .8, 9), (2, 2.7, 2.4), True); m.text("neon#ffd27a", "8 € LE TOUR", (0, 2.2, 13), .7, .12); m.box("rouge", (0, .8, 12.8), (7.4, 2.5, .3)); return m


def theatre_romain():
    """Grand théâtre antique : gradins ruinés en demi-cercle, orchestre de marbres, mur de scène."""
    m = Model("pierre#b9ad97"); r = np.random.default_rng(6); n = 60
    with m.at(z=6):
        for k in range(26):
            R0, R1 = 13 + k * 1.25, 14.25 + k * 1.25; y = .5 + k * .46
            for j in range(n):
                a0, a1 = PI / 2 + PI * j / n, PI / 2 + PI * (j + 1) / n; ruin = k > 17 and (sin(j * .7) + sin(j * .31 + 2) + r.uniform(-.5, .5)) * 2.2 > 25.5 - k; h = y - (r.uniform(.5, 1.6) if ruin else 0); stair = j % 10 == 0 # gradins, cassures au sommet
                P = lambda a, R, y: (R * sin(a), y, R * cos(a)); hh = h - (.23 if stair else 0); m.quads(m.S if not stair else "pierre#8f8676", [[P(a0, R0, hh), P(a1, R0, hh), P(a1, R1, hh), P(a0, R1, hh)], [P(a0, R0, 0), P(a1, R0, 0), P(a1, R0, hh), P(a0, R0, hh)][::-1]])
                if j in (0, n - 1): a = a0 if j == 0 else a1; q = [P(a, R0, 0), P(a, R1, 0), P(a, R1, hh), P(a, R0, hh)]; m.quads(m.S, [q if j == 0 else q[::-1]])
                if k == 25: m.quads("roche", [[P(a0, R1, 0), P(a1, R1, 0), P(a1, R1, hh), P(a0, R1, hh)]])
        m.lathe("solide", [(13, .3), (45.5, 12.2), (45.5, 0)], 24, PI / 2, PI * 1.5, smooth=False); m.lathe("marbre", [(12.8, .1), (0, .12)], 40)
        for i in range(-5, 6):
            for j in range(0, 6): x, z = i * 2.1, -j * 2.1; m.box(("granit#8b5a4c", "granit#75806f", "marbre")[(i + 2 * j) % 3], (x, .11, z), (1.6, .04, 1.6)) if math.hypot(x, z) < 11.6 else None
        m.mass((0, 0, 7), (60, 1.5, 9)); [m.box(m.S, (-28 + k * 4, 0, 2.4), (2.4, 1.3, .7)) for k in range(15)]
        for k in range(13): # mur de scène et colonnes brisées
            x = -30 + k * 5; h = 2.2 + 3.4 * abs(sin(k * 1.9)); m.mass((x, 0, 13), (4.6, h, 1.8)); m.box(m.S, (x + r.uniform(-1, 1), h, 13), (2.2, r.uniform(.4, 1.2), 1.7))
            if k % 2 == 0 and k not in (6,): m.column((x, 1.5, 9.4), 6.4 if k in (2, 4, 8) else 2.4 + k % 3, .42, "marbre", flute=False)
        for k in range(26): a, d = r.uniform(0, TAU), r.uniform(16, 40); m.box(m.S, (d * sin(a) * .8, 0, 14 + abs(d * cos(a)) * .25), (r.uniform(.6, 1.6), r.uniform(.4, .9), r.uniform(.6, 1.4)))
    return m


def chateau_ducs():
    """Château des ducs de Bretagne : enceinte de granit sur le tracé réel des douves, tours, logis de tuffeau, pont d'entrée. x = est, z = sud."""
    g, t = "granit_mur#8d8679", "pierre#cfc5ae"; m = Model(t); O = (18, 16); J = lambda p: (p[0] - O[0], O[1] - p[1])
    ring = [J(p) for p in ((-33, -40), (-41, -8), (-48, -10), (-60, -8), (-62, 4), (-52, 8), (-48, 20), (-53, 28), (-45, 33), (-44, 41), (-46, 50), (-34, 49), (-29, 63), (-18, 71), (8, 71), (24, 71), (58, 67), (85, 64), (103, 61), (108, 52), (101, 41), (77, 40), (63, -1), (62, -12), (53, -12), (28, -24), (-21, -46))]
    H = 16.
    def crenel(a, b, y, d): # mâchicoulis tréflés et créneaux
        L = math.dist(a, b); yaw = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
        with m.at((a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2, yaw=yaw):
            n = max(1, round(L / 1.5)); m.extrude(g, rect(-L / 2, -1.6, L / 2, .2).difference(unary_union([arch(L / n * .66, .9, "ogive", -L / 2 + (k + .5) * L / n, -1.7) for k in range(n)])), d - .2, d + .75); m.box(g, (0, .2, d + .25), (L, .9, 1.)); [m.box(g, (-L / 2 + (k + .5) * L / n, 1.1, d + .45), (L / n * .58, 1., .55)) for k in range(n)]
    cx, cz = np.mean(ring, 0)
    for i, (a, b) in enumerate(zip(ring, ring[1:] + ring[:1])):
        L = math.dist(a, b); wall = LineSeg([a, b]).buffer(1.6, cap_style=3, join_style=2); yaw = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
        if i == 8: # porte
            with m.at((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2, yaw=yaw): m.extrude(g, rect(-L / 2 - 1, -3, L / 2 + 1, H).difference(arch(4.4, 3.6, "ogive")), -1.6, 1.6, back=True); m.extrude(t, arch(5.6, 3.6, "ogive").difference(arch(4.4, 3.6, "ogive")), -1.7, 1.75); [m.box(None, (e * (L / 4 + 1.6), 0, 0), (L / 2 - 1, H, 3.2), True) for e in (-1, 1)]; [m.box("noir", (e * 1.7, 5.9, 1.62), (.35, 6, .1)) for e in (-1, 1)]
        else: m.prism(g, wall, -4, H)
        side = 1 if (((a[0] + b[0]) / 2 - cx) * (b[1] - a[1]) - ((a[1] + b[1]) / 2 - cz) * (b[0] - a[0])) < 0 else -1
        crenel(a, b, H - .3, 1.6) if side > 0 else crenel(b, a, H - .3, 1.6)
    def tower(p, r, h, cone=0):
        x, z = J(p)
        with m.at(x, 0, z):
            m.lathe(g, [(r * 1.22, -4), (r * 1.04, 1.5), (r, 3), (r, h)], 40); m.lathe("solide", [(r * 1.1, -4), (r, 3), (r, h)], 14, smooth=False); n = round(TAU * r / 1.5); m.lathe(g, [(r, h), (r + .75, h), (r + .75, h + .9), (r, h + .9), (0, h + .9)], 40)
            for k in range(n):
                with m.at(yaw=k * 360 / n): m.box(g, (0, h - 1.7, r + .2), (.45, 1.8, 1.1)); m.box(t, (0, h - .1, r + .76), (1.2, .22, .12)); m.box(g, (0, h + .9, r + .45), (.85, 1.1, .55))
            for k in range(7):
                with m.at(yaw=k * 360 / 7 + 10), m.at(z=r): m.extrude("noir", rect(-.12, 6, .12, 8.4), -.2, .08); m.extrude(t, rect(-.7, 10.4, .7, 12.6).difference(rect(-.45, 10.7, .45, 12.3)), -.1, .14); m.extrude("vitre", rect(-.45, 10.7, .45, 12.3), -.1, .08)
            if cone: m.lathe("ardoise", [(r - .3, h + .9), (r - .6, h + 1.6), (.1, h + cone)], 32); m.ell("or", (0, h + cone, 0), (.2, .5, .2))
    for p, r, h, c in (((-57, -3), 8.4, 20, 0), ((-28, -51), 8., 17.5, 0), ((61, -9), 7.6, 18, 0), ((-50, 26), 6., 21, 11), ((-41, 47), 7., 19, 0), ((99, 52), 10.5, 15, 0), ((16, 78), 10., 13, 0)): tower(p, r, h, c)
    def logis(c, w, d, yaw, h, roof, n): # logis de tuffeau : croisées, lucarnes flamboyantes, grands combles d'ardoise
        x, z = J(c)
        with m.at(x, 0, z, yaw=yaw):
            m.mass((0, 0, 0), (w, h, d)); m.cornice((0, h - .8, 0), w, d, 1.); m.taper("ardoise", (0, h, 0), (w / 2 + .2, d / 2 + .2), roof, (w / 2 - 3.5, .25)); m.box("plomb", (0, h + roof, 0), (w - 7, .3, .6))
            for f in (0, 180):
                with m.at(yaw=f), m.at(z=d / 2):
                    for k in range(n):
                        x = -w / 2 + (k + .5) * w / n
                        for y in np.arange(1.4, h - 3.4, 4.9): m.extrude("vitre", rect(x - .95, y, x + .95, y + 3), -.2, .05); m.extrude(t, rect(x - 1.35, y - .3, x + 1.35, y + 3.4).difference(rect(x - .95, y, x + .95, y + 3)), -.1, .26); m.box(t, (x, y, .05), (.16, 3, .16)); m.box(t, (x, y + 1.9, .05), (1.9, .16, .16))
                        m.box(t, (x, h - .2, -1.3), (2.6, 5, 2.6)); m.extrude("vitre", rect(x - .75, h + .8, x + .75, h + 3.8), -.05, .04); m.box(t, (x, h + .8, .04), (.14, 3, .1)); m.extrude(t, Polygon([(x - 1.6, h + 4.6), (x + 1.6, h + 4.6), (x, h + 9)]), -2.4, .15, back=True); [m.pinnacle((x + e * 1.35, h + 3.4, 0), .5, 4) for e in (-1, 1)]; m.pinnacle((x, h + 8.4, -.1), .35, 2)
            for e in (-1, 1): m.box(t, (e * w * .28, h + roof * .5, 0), (1.6, roof * .5 + 4, 2.6)); m.cornice((e * w * .28, h + roof + 3.4, 0), 1.6, 2.6, .5)
    logis((-37, -12), 40, 12.5, 72, 17.5, 11, 6); logis((-37, 17), 17, 11, 96, 14.5, 9, 3); logis((-4, -31), 46, 9, -28, 11.5, 7, 7)
    x, z = J((51, 27)) # bâtiment du Harnachement
    with m.at(x, 0, z, yaw=72): block(m, (0, 0, 0), 46, 18, [(6.4, "plein", .4), (5.6, "rect", .34), (5.4, "rect", .3)], 11, 4, .9); m.taper("ardoise", (0, 17.6, 0), (23.2, 9.2), 7, (18, .3))
    x, z = J((22, 18))
    with m.at(x - 8, 0, z): m.lathe(t, [(2., 0), (2., 1.1), (1.6, 1.1), (1.6, .4)], 7, smooth=False); [m.rod("fer", (1.7 * cos(a), 1.1, 1.7 * sin(a)), (.4 * cos(a), 5, .4 * sin(a)), .06, seg=5) for a in np.linspace(0, TAU, 8)[:-1]]; m.box(None, (0, 0, 0), (3.4, 1.2, 3.4), True); m.ell("or", (0, 5.4, 0), (.35, .5, .35))
    a, b = J((-79, 45.5)), J((-43.5, 37)); c = np.array([(a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2]); L = math.dist(a, b) + 2 # pont dormant
    with m.at(*c, yaw=math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))): m.extrude(g, rect(-L / 2, -4, L / 2, 0).difference(unary_union([arch(6, 1., x=x, y=-4) for x in (-10, 0, 10)])), -2.8, 2.8, back=True); m.box("dalles", (0, -.02, 0), (L, .06, 5.6), True); [m.box(g, (0, 0, e * 2.7), (L - 3, 1., .4), True) for e in (-1, 1)]
    return m


# --- campagne -------------------------------------------------------------------------------------

def eolienne():
    m = Model(); w = "blanc"; m.lathe("beton", [(7, 0), (6.5, .4), (0, .5)], 24); m.lathe(w, [(2.1, .3), (1.9, 20), (1.2, 88)], 28); m.box("acier", (0, .5, 2.05), (1, 2.2, .1)); m.box(None, (0, 0, 0), (3.6, 40, 3.6), True)
    with m.at(0, 89.4, 0):
        m.ell(w, (0, 0, -1.2), (1.7, 1.75, 5.2)); m.ell(w, (0, 0, 4.4), (1.5, 1.5, 1.9))
        for k in range(3):
            with m.at(z=4.6, roll=120 * k + 17):
                R = np.linspace(0, 1, 15); ch = lambda t: .9 if t < .05 else 2.1 * (1 - t) ** .8 + .25; P = [[(ch(t) * (cos(q) * .5 + .12), 1.2 + 42 * t, ch(t) * .13 * sin(q) + .5 * t * t + (.35 * sin(q) if t < .05 else 0)) for q in np.linspace(TAU, 0, 13)] for t in R]; m.sheet(w, P, both=True)
        m.box("rouge", (0, 1.7, -3), (.3, .4, .3))
    return m


def house(m, c, w, d, h, roof, wall, tile, n, shutter, floors=1):
    """Maison à deux pans : baies à encadrement, volets, porte, souches."""
    with m.at(*c):
        m.mass((0, 0, 0), (w, h, d), wall)
        with m.at(0, h, 0, yaw=90): m.pitched(tile, wall, (0, 0, 0), d, roof, w)
        for f in (0, 180):
            with m.at(yaw=f), m.at(z=d / 2):
                for k in range(n):
                    x = -w / 2 + (k + .5) * w / n
                    for y in range(floors):
                        if f == 0 and y == 0 and k == n // 2: m.box("bois", (x, 0, .02), (1.05, 2.15, .1)); m.extrude(m.S, rect(x - .75, 0, x + .75, 2.45).difference(rect(x - .52, 0, x + .52, 2.15)), -.05, .1); continue
                        q = .95 + y * 2.75; m.box("vitre", (x, q, .0), (1, 1.3, .08)); m.extrude("blanc", rect(x - .5, q, x + .5, q + 1.3).difference(unary_union([rect(x - .45, q + .05, x - .03, q + 1.25), rect(x + .03, q + .05, x + .45, q + 1.25)])), 0, .08); m.extrude(m.S, rect(x - .68, q - .16, x + .68, q + 1.48).difference(rect(x - .5, q, x + .5, q + 1.3)), -.05, .07); [m.box(shutter, (x + e * .98, q, .05), (.52, 1.3, .06)) for e in (-1, 1)]
        for e in (-1, 1): m.box(wall, (e * (w / 2 - .5), h + roof * .55, 0), (.7, roof * .45 + 1., 1.1)); m.box("tuile", (e * (w / 2 - .5), h + roof + 1., 0), (.3, .35, .3))


def ferme():
    m = Model("pierre#c9bfa8"); house(m, (0, 0, -10), 21, 7.5, 3.4, 3.6, "enduit#ddd2bb", "ardoise", 7, "bleu"); house(m, (14, 0, 6), 9, 7, 3., 3., "pierre#b9ad95", "ardoise", 3, "bois")
    m.mass((-15, 0, 5), (12, 5.2, 20), "bardage#7d8a83"); m.pitched("zinc", "bardage#7d8a83", (-15, 5.2, 5), 12, 2.4, 20); m.extrude("noir", rect(-17.6, 0, -12.4, 4.4), 14.9, 15.06)
    for z in (-3, 2):
        with m.at(-24, 0, z): m.lathe("inox", [(2., 0), (2., 9), (0, 10.8)], 20); m.box(None, (0, 0, 0), (3.6, 9, 3.6), True)
    m.lathe("dalles", [(12, .04), (0, .05)], 24); return m


def maison():
    m = Model("pierre#d6cbb4"); house(m, (0, 0, 0), 11, 8, 5.6, 3.4, "enduit#e2d6bf", "tuile", 3, "bleu", 2); house(m, (7.6, 0, .6), 4.2, 6, 2.6, 1.6, "enduit#d8ccb6", "tuile", 1, "bois"); m.box("pierre#b9ad95", (0, 0, 9), (16, 1.1, .35), True); return m


def eglise():
    """Église de village : nef romane, abside, clocher à flèche d'ardoise et coq."""
    m = Model("pierre#c8bda4"); m.mass((0, 0, 3), (9.5, 7.5, 20)); m.pitched("ardoise", m.S, (0, 7.5, 3), 9.5, 4.6, 20)
    m.mass((0, 0, -11), (6.4, 17, 6.4)); m.cornice((0, 16.4, -11), 6.4, 6.4, .7); m.taper("ardoise", (0, 17, -11), (3.5, 3.5), 15, (.08, .08)); m.rod("fer", (0, 31.8, -11), (0, 33.6, -11), .05); m.box("or", (0, 33.3, -11), (.6, .4, .06))
    for f in range(4):
        with m.at(0, 0, -11, yaw=90 * f), m.at(z=3.2): [(m.extrude("noir", arch(1.1, 2, "plein", x, 11.6), -.1, .05), m.extrude(m.S, arch(1.6, 2.1, "plein", x, 11.4).difference(arch(1.1, 2.1, "plein", x, 11.6)), -.1, .16)) for x in (-1.2, 1.2)]
    with m.at(0, 0, -14.2, yaw=180): m.extrude("bois", arch(1.9, 2.2), -.1, .05); m.extrude(m.S, arch(3., 2.3).difference(arch(1.9, 2.2)), -.1, .3); m.extrude("blanc", Point(0, 9).buffer(.95), -.1, .12); m.box("noir", (0, 9, .13), (.08, .75, .03)); m.box("noir", (.28, 8.96, .13), (.56, .08, .03))
    for e in (-1, 1):
        with m.at(e * 4.75, 0, 3, yaw=90 * e): [(m.extrude("vitrail", arch(1., 2.2, y=2.6, x=x), -.1, .04), m.extrude(m.S, arch(1.5, 2.3, y=2.4, x=x).difference(arch(1., 2.2, y=2.6, x=x)), -.1, .14)) for x in (-7, -2.3, 2.3, 7)]; [m.taper(m.S, (x, 0, .45), (.4, .6), 5.4, (.4, .2)) for x in (-9.4, -4.6, 0, 4.6, 9.4)]
    return m


ALL = [eolienne, ferme, maison, eglise, titan_crane, titan_crane_grise, elephant, tour_bretagne, montparnasse, incity, part_dieu, cma_cgm, pyramide, pompidou, moulin, eiffel, stade_de_france, velodrome, beaujoire, mucem, ombriere, cite_du_vin, chaban, grande_roue, theatre_romain, chateau_ducs,
    notre_dame, cathedrale_nantes, cathedrale_bordeaux, saint_jean, basilique, arc, garnier, pantheon, invalides, sacre_coeur, concorde, trois_graces, girondins, pey_berland, grosse_cloche, porte_cailhau, grand_theatre, notre_dame_garde, major, longchamp, fourviere, bellecour, opera_lyon, confluences, tour_lu]


def _one(a):
    f, out = a; m = f(); n = m.save(out / (f.__name__ + ".glb")); return f"{f.__name__} : {n} triangles, {(out / (f.__name__ + '.glb')).stat().st_size // 1024} Ko"


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    with cf.ProcessPoolExecutor(4) as ex:
        for r in ex.map(_one, [(f, out) for f in ALL if not sys.argv[2:] or f.__name__ in sys.argv[2:]]): print(r)
