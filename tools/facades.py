"""Kit de façades : fenêtres, portes, devantures, corniches, lucarnes... modélisées à leur taille réelle, par ville.
    python tools/facades.py assets/props      (paquets : numpy, shapely, mapbox_earcut)
Repère : mur en z = 0, rue vers +Z, origine au milieu du bas de la baie. Une pièce = un seul maillage ; la matière (indice dans PARTS)
est dans UV.x et piece.gdshader la peint aux couleurs de l'immeuble. Les cotes des baies sont celles de CityGenerator.STYLES."""
import pathlib, sys
import numpy as np
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box as rect
from shapely.ops import unary_union
from monuments import PI, TAU, Glb, Model, cos, sin

PARTS = ["mur", "pierre", "menuiserie", "vitre", "fer", "volet", "zinc", "accent", "porte", "terre", "alu", "noir", "ardoise", "laiton", "boutique", "vitrine", "feuille", "fleur", "beton", "blanc"]
KIT = {}
Model.croisee = lambda *a: None # les fenêtres du kit ont leurs propres menuiseries


def piece(f):
    m = Model("pierre"); f(m); KIT[f.__name__] = m; return f


def mould(m, mat, prof, x0, x1, caps=True):
    """Profil [(saillie, hauteur)] tiré le long du mur."""
    with m.at((x0 + x1) / 2, yaw=-90): m.extrude(mat, Polygon(prof), (x0 - x1) / 2, (x1 - x0) / 2, back=caps)


def baie(w, h, rise=0., n=10):
    """Baie de w × h, linteau droit ou en arc surbaissé de flèche `rise`."""
    if rise <= 0: return rect(-w / 2, 0, w / 2, h)
    r = (w * w / 4 + rise * rise) / (2 * rise); a = np.arcsin(w / 2 / r)
    return Polygon([(-w / 2, 0), (w / 2, 0)] + [(r * sin(t), h - r + r * cos(t)) for t in np.linspace(a, -a, n + 1)])


def hole(m, O, w, h, depth, mat="mur"):
    """Tableau : épaisseur du mur, et écoinçons quand la baie est cintrée."""
    p = np.array(O.exterior.coords)[::-1] if O.exterior.is_ccw else np.array(O.exterior.coords); a, b = p[:-1], p[1:]; L = lambda q, z: np.concatenate([q, np.full((len(q), 1), z)], 1)
    m.quads(mat, np.stack([L(a, -depth), L(b, -depth), L(b, 0), L(a, 0)], 1))
    m.extrude(mat, rect(-w / 2, 0, w / 2, h).difference(O), -.01, 0)


def joinery(m, O, z, cols=2, rows=(), bar=.026, stile=.06, mat="menuiserie", glass="vitre", solid=0.):
    """Croisée : dormant, vantaux, petits bois, battement ; `solid` : panneau plein en bas."""
    x0, y0, x1, y1 = O.bounds; F = lambda g, a, b, k=mat: m.extrude(k, g, z + a, z + b)
    F(O.difference(O.buffer(-.045, join_style=2)), -.06, .0); inner = O.buffer(-.04, join_style=2); W = (x1 - x0 - .08) / cols
    for k in range(cols):
        leaf = inner.intersection(rect(x0 + .04 + k * W + .003, y0, x0 + .04 + (k + 1) * W - .003, y1)); F(leaf.difference(leaf.buffer(-stile, join_style=2)), -.03, .02)
        a, b = x0 + .04 + k * W + stile, x0 + .04 + (k + 1) * W - stile
        for r in rows: F(rect(a, y0 + (y1 - y0) * r - bar / 2, b, y0 + (y1 - y0) * r + bar / 2).intersection(inner), -.02, .008)
        if solid: F(rect(a, y0 + .04 + stile, b, y0 + solid), -.03, -.005); F(rect(a + .06, y0 + .1 + stile, b - .06, y0 + solid - .06), -.005, .008)
    if cols == 2: F(rect(-.022, y0 + .05, .022, y1 - .05).intersection(inner), .0, .036)
    F(O.buffer(-.03), -.04, -.012, glass)


def chambranle(m, O, w, h, k=.15, mat="pierre", crossette=False):
    """Encadrement mouluré à deux ressauts, posé sur l'appui."""
    top = rect(-9, 0, 9, 9); a = O.buffer(k, join_style=2).intersection(top)
    if crossette: a = a.union(rect(-w / 2 - k - .06, h - .22, w / 2 + k + .06, h + k))
    m.extrude(mat, a.difference(O), -.02, .035); m.extrude(mat, a.difference(O.buffer(k * .62, join_style=2)), .03, .065)


def appui(m, w, k=.12, mat="pierre", y=0.): mould(m, mat, [(-.1, y - .16), (.05, y - .16), (.07, y - .12), (.07, y - .1), (k, y - .07), (k, y - .015), (-.1, y + .005)], -w / 2 - .13, w / 2 + .13)


def console(m, x, y, h, d, w=.13, mat="pierre"):
    """Console à volute, haute de h, saillante de d."""
    p = [(0, 0), (0, h), (d, h)] + [(d * (.98 - .72 * t + .13 * sin(t * PI * 2)), h * (1 - t) - .02) for t in np.linspace(.05, 1, 9)]
    with m.at(x, y, 0, yaw=-90): m.extrude(mat, Polygon(p).buffer(0), -w / 2, w / 2, back=True)


CORNICHE = [(0, -.04), (.04, -.04), (.05, .0), (.1, .03), (.1, .06), (.2, .09), (.22, .13), (.22, .16), (0, .19)]


def ribbon(m, mat, pts, r, z):
    """Fer plat vu de face le long d'une ligne brisée."""
    p = np.asarray(pts, float); d = np.gradient(p, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); o = np.column_stack([-d[:, 1], d[:, 0]]) * r; L = lambda q: np.column_stack([q, np.full(len(q), z)])
    a, b = L(p - o), L(p + o); m.quads(mat, np.stack([a[:-1], a[1:], b[1:], b[:-1]], 1))


def grille(m, w, h, z, step=.115, kind=0):
    """Garde-corps de fer forgé ou de fonte."""
    x = np.linspace(-w / 2 + .02, w / 2 - .02, max(2, round(w / step)) + 1)
    for a in x[::2] if kind == 1 else x: m.quads("fer", [[(a - .008, .05, z), (a + .008, .05, z), (a + .008, h - .02, z), (a - .008, h - .02, z)], [(a, .05, z + .009), (a, .05, z - .009), (a, h - .02, z - .009), (a, h - .02, z + .009)]])
    for y, t in ((.04, .026), (h - .13, .018)): m.box("fer", (0, y, z), (w, t, .022))
    m.box("fer", (0, h - .02, z), (w, .03, .055))
    if kind == 0: # frise de cercles et volutes
        for a, b in zip(x, x[1:]): c = (a + b) / 2; ribbon(m, "fer", [(c + .04 * cos(t), h - .067 + .04 * sin(t)) for t in np.linspace(0, TAU, 9)], .007, z + .012); ribbon(m, "fer", [(c + .05 * sin(t * 4.4) * (1 - t * .55), .11 + .3 * t) for t in np.linspace(0, 1, 7)], .008, z + .012)
    if kind == 1: # panse en cœur, au centre
        for e in (-1, 1): ribbon(m, "fer", [(e * (.02 + .3 * sin(t * PI) * (1 - .25 * t)), .1 + (h - .26) * t) for t in np.linspace(0, 1, 11)], .012, z + .014); ribbon(m, "fer", [(e * (.16 + .1 * (1 - t) * cos(t * 9)), .3 + .1 * (1 - t) * sin(t * 9)) for t in np.linspace(0, .9, 10)], .01, z + .014)


def visage(m, y, z, s=.2):
    """Mascaron : visage barbu en clef d'arc."""
    with m.at(0, y, z, s=s / .2):
        m.extrude("pierre", Polygon([(-.1, -.16), (.1, -.16), (.15, .16), (-.15, .16)]), -.03, .05); m.ell("pierre", (0, .02, .05), (.085, .115, .075), 10); m.ell("pierre", (0, .0, .125), (.018, .035, .022), 6); m.ell("pierre", (0, -.085, .075), (.06, .075, .05), 8); m.ell("pierre", (0, .045, .108), (.07, .014, .02), 8)
        for e in (-1, 1): m.ell("pierre", (e * .1, .03, .03), (.035, .11, .05), 6); m.ell("pierre", (e * .035, -.02, .105), (.024, .02, .02), 6)
        for k in range(-2, 3): m.ell("pierre", (k * .042, .125 - abs(k) * .016, .06), (.03, .04, .04), 6)


# --- fenêtres d'immeubles anciens ------------------------------------------------------------------
HW, HH, FW, FH, AW, AH = 1.15, 2.25, 1.05, 1.75, 1.10, 2.05


def haussmann(m, rail=True):
    O = baie(HW, HH); hole(m, O, HW, HH, .3, "pierre"); joinery(m, O, -.2, rows=(.36, .68), solid=.42); chambranle(m, O, HW, HH, .15, crossette=True); appui(m, HW)
    if rail: grille(m, HW + .04, .95, .02, kind=0)


@piece
def fen_h1(m): haussmann(m); m.extrude("pierre", Polygon([(-.09, HH - .02), (.09, HH - .02), (.13, HH + .24), (-.13, HH + .24)]), 0, .1)
@piece
def fen_h2(m):
    haussmann(m); m.extrude("pierre", rect(-HW / 2 - .15, HH + .15, HW / 2 + .15, HH + .34), -.01, .05); mould(m, "pierre", [(x * 1.25, y + HH + .36) for x, y in CORNICHE], -HW / 2 - .3, HW / 2 + .3)
    for e in (-1, 1): console(m, e * (HW / 2 + .1), HH - .12, .46, .2)
@piece
def fen_h3(m):
    haussmann(m); y = HH + .2; mould(m, "pierre", [(a, b + y) for a, b in CORNICHE], -HW / 2 - .3, HW / 2 + .3); t = Polygon([(-HW / 2 - .3, y + .16), (HW / 2 + .3, y + .16), (0, y + .5)]); m.extrude("pierre", t, -.02, .06); m.extrude("pierre", t.buffer(.02, join_style=2).difference(affinity.scale(t, .72, .6, origin=(0, y + .2))), 0, .22); m.ell("pierre", (0, y + .27, .08), (.11, .09, .05), 8)
    for e in (-1, 1): console(m, e * (HW / 2 + .1), HH - .16, .34, .18)
@piece
def fen_h4(m): haussmann(m, False)


def ancien(m, rise=.14, rows=(.2, .4, .6, .8), mat="pierre", k=.16, kind=1):
    O = baie(AW, AH, rise); hole(m, O, AW, AH, .3, mat); joinery(m, O, -.2, rows=rows, bar=.03); chambranle(m, O, AW, AH, k, mat); appui(m, AW, mat=mat)
    if kind is not None: grille(m, AW + .06, .98, .03, kind=kind)


@piece
def fen_a1(m): ancien(m); m.extrude("pierre", Polygon([(-.1, AH - .03), (.1, AH - .03), (.15, AH + .3), (-.15, AH + .3)]), 0, .11); mould(m, "pierre", [(a * .9, b + AH + .3) for a, b in CORNICHE], -.75, .75)
@piece
def fen_a2(m): ancien(m); visage(m, AH + .14, .06, .24); mould(m, "pierre", [(a, b + AH + .33) for a, b in CORNICHE], -.8, .8)
@piece
def fen_a3(m): ancien(m, 0., (.34, .67), k=.12, kind=0)
@piece
def fen_a4(m): # Lyon : lambrequin de bois découpé, jalousie relevée
    ancien(m, 0., (.34, .67), k=.17, kind=0); y = AH; x = np.linspace(-AW / 2 + .01, AW / 2 - .01, 61); g = Polygon([(x[0], y), (x[-1], y)][::-1] + [(a, y - .26 - .05 * abs(sin((a + AW / 2) / AW * PI * 5)) - .07 * (abs(a) < .11)) for a in x]).buffer(0)
    g = g.difference(unary_union([Point(-AW / 2 + AW * (k + .5) / 5, y - .2).buffer(.032, 3) for k in range(5)] + [rect(-AW / 2 + AW * (k + .5) / 5 - .01, y - .15, -AW / 2 + AW * (k + .5) / 5 + .01, y - .07) for k in range(5)])); m.extrude("accent", g, -.05, -.02, back=True); m.box("accent", (0, y - .05, -.06), (AW - .02, .05, .1))
    for k in range(5): m.box("volet", (0, y - .1 - k * .035, -.12), (AW - .06, .02, .05))
@piece
def fen_a5(m): # Marseille : bandeau d'enduit clair, appui mince
    O = baie(AW, AH); hole(m, O, AW, AH, .26, "mur"); joinery(m, O, -.18, rows=(.36, .68), solid=.38); a = O.buffer(.13, join_style=2).intersection(rect(-9, 0, 9, 9)); m.extrude("blanc", a.difference(O), -.02, .02); appui(m, AW, .1, "blanc"); grille(m, AW + .04, .95, .02, kind=0)


def simple(m, mat="pierre", k=.12, rows=(.34, .67)): O = baie(FW, FH); hole(m, O, FW, FH, .24, "mur"); joinery(m, O, -.17, rows=rows); m.extrude(mat, O.buffer(k, join_style=2).intersection(rect(-9, 0, 9, 9)).difference(O), -.02, .03); appui(m, FW, .1, mat)


@piece
def fen_f1(m): simple(m); grille(m, FW - .01, .42, -.05, kind=0)
@piece
def fen_f2(m): # arc de brique et sommiers de pierre
    O = baie(FW, FH, .12); hole(m, O, FW, FH, .24, "mur"); joinery(m, O, -.17, rows=(.34, .67)); big = O.buffer(.24, join_style=1).intersection(rect(-9, FH - .22, 9, 9)).difference(O); m.extrude("terre", big, -.02, .03); m.extrude("pierre", Polygon([(-.08, FH - .02), (.08, FH - .02), (.12, FH + .27), (-.12, FH + .27)]), 0, .06); [m.extrude("pierre", rect(e * (FW / 2 + .13) - .13, FH - .4, e * (FW / 2 + .13) + .13, FH - .2), 0, .045) for e in (-1, 1)]; appui(m, FW, .1); grille(m, FW - .01, .42, -.05, kind=0)
@piece
def barreaux(m): # grille de rez-de-chaussée, prise dans le tableau
    for k in range(7): m.rod("fer", (-.48 + k * .16, .0, -.06), (-.48 + k * .16, 1.75, -.06), .011, seg=5)
    for y in (.25, .9, 1.55): m.box("fer", (0, y, -.06), (1.08, .035, .012))


def louvres(m, x0, x1, y0, y1, z, n, mat="volet"):
    q = [];  d = (y1 - y0) / n
    for k in range(n): a = y0 + k * d; q += [[(x0, a, z + .016), (x1, a, z + .016), (x1, a + d * 1.15, z - .014), (x0, a + d * 1.15, z - .014)], [(x1, a, z + .016), (x0, a, z + .016), (x0, a - .001, z - .0), (x1, a - .001, z - .0)]]
    m.quads(mat, q)


def persienne(m, w, h, x=0., z=.05, n=0):
    """Vantail à lames, centré en x."""
    s = .065; o = rect(x - w / 2, .02, x + w / 2, h - .02); mid = h * .46; m.extrude("volet", o.difference(unary_union([rect(x - w / 2 + s, .02 + s, x + w / 2 - s, mid - s / 2), rect(x - w / 2 + s, mid + s / 2, x + w / 2 - s, h - .02 - s)])), z - .017, z + .017, back=True)
    for a, b in ((.02 + s, mid - s / 2), (mid + s / 2, h - .02 - s)): louvres(m, x - w / 2 + s, x + w / 2 - s, a, b, z, n or round((b - a) / .055))
    for y in (.2, h - .25): m.box("fer", (x, y, z + .02), (w * .9, .035, .008))


for _n, _w, _h in (("a", AW, AH), ("f", FW, FH), ("p", 1.2, 1.25)): # ouvertes, mi-closes, fermées
    def pers_ouv(m, w=_w, h=_h): [persienne(m, w / 2, h, e * (w * .75 + .14), .075) for e in (-1, 1)]
    def pers_fer(m, w=_w, h=_h): [persienne(m, w / 2 - .01, h, e * w * .25, -.04) for e in (-1, 1)]
    def pers_mi(m, w=_w, h=_h):
        for e in (-1, 1):
            with m.at(e * (w / 2), 0, -.02, yaw=e * 58): persienne(m, w / 2 - .01, h, -e * w * .25, .0)
    for f in (pers_ouv, pers_fer, pers_mi): f.__name__ += "_" + _n; piece(f)


@piece
def volet_bois(m): # volets pleins à barre et écharpe
    for e in (-1, 1):
        x = e * (1.2 * .75 + .1); m.box("volet", (x, .0, .05), (.6, 1.25, .035))
        for y in (.18, .95): m.box("volet", (x, y, .078), (.54, .1, .022))
        a, b = (x - e * .25, .28), (x + e * .25, .95); m.extrude("volet", LineString([a, b]).buffer(.045, cap_style=2), .066, .086); [m.box("noir", (x - .3 + .1 * k, .01, .0685), (.006, 1.23, .002)) for k in range(1, 6)]


@piece
def jardiniere(m):
    m.box("terre", (0, .02, .02), (.8, .17, .17)); r = np.random.default_rng(4)
    for k in range(110): # feuilles et pétales : petits quadrilatères jetés au hasard
        c = np.array([r.uniform(-.42, .42), .19 + r.uniform(0, .2), .03 + r.uniform(-.08, .17)]); u, v = r.normal(size=(2, 3)); u *= .045 / np.linalg.norm(u); v *= .03 / np.linalg.norm(v); q = [c - u - v, c + u - v, c + u + v, c - u + v]; m.quads("fleur" if k % 3 == 0 else "feuille", [q, q[::-1]])


# --- portes et devantures --------------------------------------------------------------------------
def panels(m, w, h, z, mat="porte", rows=(.0, .3, .36, .94), x=0.):
    m.extrude(mat, rect(x - w / 2, 0, x + w / 2, h), z - .05, z)
    for a, b in zip(rows[::2], rows[1::2]):
        o = rect(x - w / 2 + .09, h * a + .1, x + w / 2 - .09, h * b - .02); m.extrude(mat, o.difference(o.buffer(-.035, join_style=2)), z, z + .025); m.extrude(mat, o.buffer(-.08, join_style=2), z - .001, z + .018)


@piece
def porte_h(m): # porte cochère cintrée, 1,9 × 3,3
    w, h = 1.9, 3.3; O = Polygon([(-w / 2, 0), (w / 2, 0)] + [(w / 2 * cos(t), 2.5 + .8 * sin(t)) for t in np.linspace(0, PI, 15)]); hole(m, O, w, h, .45, "pierre"); z = -.36
    for e in (-1, 1): panels(m, w / 2, 2.45, z, x=e * w / 4); m.ell("laiton", (e * .12, 1.15, z + .05), (.035, .035, .045), 8); m.box("laiton", (e * .47, .03, z + .01), (.8, .2, .012))
    m.box("porte", (0, 2.42, z + .02), (w, .14, .14)); fan = O.intersection(rect(-w, 2.56, w, 9)); m.extrude("vitre", fan, z - .05, z - .03); m.extrude("porte", fan.difference(fan.buffer(-.06)), z - .05, z + .02); [m.rod("fer", (.18 * cos(t), 2.58 + .12 * sin(t), z), (.86 * cos(t), 2.56 + .68 * sin(t), z), .012, seg=5) for t in np.linspace(.2, PI - .2, 9)]
    ring = O.buffer(.3, join_style=1).intersection(rect(-9, 0, 9, 9)).difference(O); m.extrude("pierre", ring, -.02, .05); m.extrude("pierre", O.buffer(.3).difference(O.buffer(.2)).intersection(rect(-9, 0, 9, 9)), .04, .1); m.extrude("pierre", Polygon([(-.13, h - .04), (.13, h - .04), (.2, h + .42), (-.2, h + .42)]), 0, .2); visage(m, h + .17, .16, .26); mould(m, "pierre", [(a * 1.4, b + h + .42) for a, b in CORNICHE], -1.35, 1.35)
    for e in (-1, 1): console(m, e * 1.1, h - .1, .5, .26, .18); m.extrude("pierre", rect(e * 1.12 - .17, 0, e * 1.12 + .17, .7), 0, .13)
    m.box("pierre", (0, 0, -.1), (w, .05, .5))
@piece
def porte_a(m): # porte d'allée à imposte, 1,3 × 2,95
    w, h = 1.3, 2.95; O = baie(w, h, .14); hole(m, O, w, h, .32, "pierre"); z = -.24; panels(m, w, 2.2, z, rows=(.0, .27, .31, .62, .66, .98)); m.box("noir", (0, .02, z + .003), (.008, 2.18, .01)); m.box("porte", (0, 2.2, z + .02), (w, .1, .1)); f = O.intersection(rect(-1, 2.3, 1, 9)); m.extrude("vitre", f, z - .05, z - .03); m.extrude("fer", unary_union([LineString([(x, 2.3), (x, 3)]).buffer(.009) for x in np.linspace(-.55, .55, 9)] + [Point(x, 2.55).buffer(.07, 4).difference(Point(x, 2.55).buffer(.055, 4)) for x in (-.4, -.13, .13, .4)]).intersection(f), z - .02, z)
    chambranle(m, O, w, h, .2); m.extrude("pierre", Polygon([(-.11, h - .03), (.11, h - .03), (.17, h + .33), (-.17, h + .33)]), 0, .13); mould(m, "pierre", [(a * 1.2, b + h + .32) for a, b in CORNICHE], -1., 1.); m.box("pierre", (0, 0, .04), (w + .3, .13, .42)); m.ell("laiton", (.1, 1.1, z + .05), (.03, .03, .045), 8); m.box("laiton", (-w / 2 - .3, 1.35, .045), (.13, .26, .02)); m.box("noir", (-w / 2 - .3, 1.38, .056), (.09, .14, .004))


def devanture(m, door=False, modern=False):
    """Travée de boutique large de 2,4 m, haute de 2,85 m ; peinte de la couleur de l'enseigne."""
    w, h = 2.4, 2.85; p = "alu" if modern else "boutique"; z = -.16; k = .07 if modern else .17; hole(m, rect(-w / 2, 0, w / 2, h), w, h, .3, "noir")
    for e in (-1, 1):
        x = e * (w / 2 - k / 2); m.box(p, (x, 0, -.02), (k, h, .24))
        if not modern: m.box(p, (x, .0, .0), (k + .03, .42, .28)); m.box(p, (x, h - .16, .0), (k + .03, .16, .28)); m.extrude(p, rect(x - .045, .52, x + .045, h - .26).difference(rect(x - .028, .54, x + .028, h - .28)), .1, .115)
    a, b = -w / 2 + k, w / 2 - k; d = .98; foot = .12 if modern else .5; xs = [(a, b)] if not door else [(a, -d / 2 - .04), (d / 2 + .04, b)]
    for x0, x1 in xs:
        o = rect(x0, 0, x1, h); m.box(p, ((x0 + x1) / 2, 0, z), (x1 - x0, foot, .1)); g = rect(x0, foot, x1, h); m.extrude("vitrine", g, z - .04, z - .02); m.extrude(p, g.difference(g.buffer(-.055, join_style=2)), z - .05, z + .03)
        if not modern: q = rect(x0 + .1, .1, x1 - .1, foot - .08); m.extrude(p, q.difference(q.buffer(-.04, join_style=2)), z + .04, z + .068); m.extrude(p, rect(x0, 2.2, x1, 2.27), z - .02, z + .035); [m.extrude(p, rect(x - .015, 2.24, x + .015, h - .04), z - .02, z + .02) for x in np.arange(x0 + .38, x1 - .2, .38)]
    if door: # porte en retrait
        zz = z - .1; o = rect(-d / 2, .03, d / 2, 2.2); m.extrude("vitrine", o, zz - .03, zz - .01); m.extrude(p, o.difference(rect(-d / 2 + .1, .4 if not modern else .14, d / 2 - .1, 2.08)), zz - .04, zz + .02); m.extrude("vitrine", rect(-d / 2, 2.27, d / 2, h), zz - .03, zz - .01); m.extrude(p, rect(-d / 2, 2.19, d / 2, 2.28), zz - .04, zz + .05); m.box("laiton", (d / 2 - .06, .95, zz + .06), (.03, .4, .03)); m.box("beton", (0, 0, -.1), (d, .04, .3)); m.extrude("vitre", rect(-.22, 1.3, -.02, 1.5), zz + .001, zz + .004)
    if modern: m.box("alu", (0, h - .2, .03), (w, .2, .2))


@piece
def dev_a(m): devanture(m)
@piece
def dev_a_porte(m): devanture(m, True)
@piece
def dev_b(m): devanture(m, modern=True)
@piece
def dev_b_porte(m): devanture(m, True, True)
@piece
def enseigne(m): # encadre le bandeau peint par murs.gdshader (0,62 m), par mètre
    mould(m, "boutique", [(0, 0), (.1, .0), (.12, .03), (.1, .06), (0, .07)], -.5, .5, False); mould(m, "boutique", [(0, .69), (.08, .69), (.1, .73), (.2, .78), (.22, .83), (.22, .86), (0, .92)], -.5, .5, False); m.box("zinc", (0, .9, .1), (1, .02, .22))


def gouttiere(m, z, y, r=.075, mat="zinc"):
    t = np.linspace(PI, TAU, 8); out = [(z + r * cos(a), y + r * sin(a)) for a in t]; mould(m, mat, out + [(z + (r - .006) * cos(a), y + (r - .006) * sin(a)) for a in t[::-1]], -.5, .5, False); m.rod(mat, (-.5, y, z + r), (.5, y, z + r), .012, seg=5)


# --- lignes de façade, par mètre ---------------------------------------------------------------------
@piece
def corniche_h(m): # corniche haussmannienne à modillons et denticules, chéneau de zinc
    mould(m, "pierre", [(0, -.75), (.05, -.75), (.07, -.68), (.05, -.64), (.05, -.44), (.1, -.42), (.1, -.3), (.14, -.28), (.14, -.15), (.5, -.13), (.5, -.02), (.56, .04), (.58, .1), (0, .12)], -.5, .5, False); [m.box("pierre", (-.45 + .1 * k, -.41, .12), (.06, .1, .05)) for k in range(10)]; [console(m, x, -.32, .19, .44, .12) for x in (-.25, .25)]; mould(m, "zinc", [(.3, .1), (.6, .1), (.62, .2), (.6, .22), (.58, .14), (.3, .14)], -.5, .5, False)
@piece
def corniche_s(m): # corniche simple et gouttière pendante
    mould(m, "pierre", [(0, -.4), (.04, -.4), (.06, -.34), (.06, -.28), (.16, -.2), (.18, -.12), (.26, -.08), (.28, .0), (0, .04)], -.5, .5, False); gouttiere(m, .36, .06)


@piece
def genoise(m): # Marseille : trois rangs de tuiles canal en encorbellement
    for r in range(3):
        z = .1 * (r + 1); y = -.42 + r * .13; mould(m, "mur", [(0, y - .05), (z - .06, y - .05), (z - .06, y + .1), (0, y + .1)], -.5, .5, False)
        for k in range(5):
            t = np.linspace(PI, 0, 6); P = lambda q, R: [(-.4 + k * .2 + R * cos(a), y + R * .85 * sin(a), q) for a in t]; A, B, C, D = P(0, .092), P(z, .092), P(z, .068), P(0, .068); m.quads("terre", [[A[i], B[i], B[i + 1], A[i + 1]] for i in range(5)] + [[B[i], C[i], C[i + 1], B[i + 1]] for i in range(5)] + [[C[i], D[i], D[i + 1], C[i + 1]] for i in range(5)])
        m.box("terre", (0, y + .08, z / 2), (1, .022, z + .03))
    gouttiere(m, .42, .03)
@piece
def avant_toit(m): # débord de toit sur chevrons, sous-face de bois
    m.box("porte", (0, -.12, .25), (1, .03, .5)); [m.box("porte", (x, -.24, .22), (.08, .12, .42)) for x in (-.25, .25)]; m.box("porte", (0, -.2, .5), (1, .16, .025)); gouttiere(m, .58, -.05)
@piece
def rive(m): # pavillons : planche de rive, sous-face blanche, gouttière
    m.box("blanc", (0, -.15, .17), (1, .02, .36)); m.box("blanc", (0, -.17, .345), (1, .19, .02)); gouttiere(m, .43, -.02, .065)
@piece
def acrotere(m): m.box("mur", (0, -.02, -.11), (1, .5, .22)); m.box("alu", (0, .48, -.11), (1, .035, .29))
@piece
def bandeau_h(m): mould(m, "pierre", [(0, -.1), (.04, -.1), (.05, -.05), (.12, .0), (.15, .04), (.15, .1), (0, .14)], -.5, .5, False)
@piece
def soubassement(m): mould(m, "pierre", [(0, 0), (.06, 0), (.06, .62), (.03, .68), (0, .7)], -.5, .5, False)
@piece
def balcon_h(m): # balcon filant : dalle moulurée et garde-corps de fonte
    mould(m, "pierre", [(0, -.18), (.52, -.18), (.56, -.12), (.64, -.09), (.66, -.03), (.66, .0), (0, .02)], -.5, .5, True)
    with m.at(0, .03, .0): grille(m, 1., .98, .58, kind=0)
@piece
def corniche_loin(m): mould(m, "pierre", [(0, -.6), (.06, -.55), (.1, -.28), (.42, -.12), (.44, .06), (0, .08)], -.5, .5, False)
@piece
def balcon_loin(m): mould(m, "pierre", [(0, -.18), (.6, -.14), (.66, .0), (0, .02)], -.5, .5, True); [m.quads("fer", [[(-.5, y, .58), (.5, y, .58), (.5, y + .04, .58), (-.5, y + .04, .58)]]) for y in (.08, .88, .98)]; [m.quads("fer", [[(x - .01, .1, .58), (x + .01, .1, .58), (x + .01, .98, .58), (x - .01, .98, .58)]]) for x in np.linspace(-.45, .45, 9)]
@piece
def console_h(m): console(m, 0, -.75, .57, .5, .2); m.box("pierre", (0, -.2, .27), (.24, .04, .54))
@piece
def harpe(m): # chaîne d'angle : besaces alternées, hauteur d'un étage de 3 m
    for k in range(8): m.box("pierre", (0 if k % 2 else -.09, k * .375 + .008, .015), (.44 if k % 2 else .62, .359, .05))
@piece
def descente(m): # tuyau de descente, par 3 m
    m.rod("zinc", (0, 0, .11), (0, 3, .11), .05, seg=8); [m.box("zinc", (0, y, .08), (.13, .05, .13)) for y in (.6, 2.2)]


# --- toits ------------------------------------------------------------------------------------------
@piece
def lucarne_zinc(m): # Paris : lucarne cintrée de zinc
    w, h = .95, 1.55; O = baie(w, h, .16); joinery(m, O, .0, rows=(.36, .68)); hole(m, O, w, h, .1, "blanc"); a = O.buffer(.17, join_style=1).intersection(rect(-9, -.1, 9, 9)); m.extrude("zinc", a.difference(O), -1.7, .06); m.extrude("zinc", O.buffer(.24, join_style=1).intersection(rect(-9, h - .2, 9, 9)).difference(O.buffer(.1)), -1.7, .16, back=True); mould(m, "zinc", [(-.1, -.12), (.14, -.12), (.16, -.05), (-.1, .0)], -.7, .7); grille(m, w, .42, .06, kind=0)
@piece
def lucarne_pierre(m): # Nantes : lucarne de tuffeau à fronton, joues d'ardoise
    w, h = 1.0, 1.75; O = baie(w, h, .12); hole(m, O, w, h, .28, "pierre"); joinery(m, O, -.18, rows=(.25, .5, .75), bar=.03); f = rect(-.82, -.1, .82, h + .22).difference(O); m.extrude("pierre", f, -.3, 0); [m.extrude("pierre", rect(e * .7 - .1, -.1, e * .7 + .1, h + .1), 0, .07) for e in (-1, 1)]
    for e in (-1, 1): m.extrude("pierre", Polygon([(e * .8, -.1), (e * 1.22, -.1), (e * 1.18, .12), (e * .98, .3), (e * .9, .62), (e * .8, .72)]), -.22, .02)
    y = h + .2; mould(m, "pierre", [(a, b + y) for a, b in CORNICHE], -1., 1.); t = Polygon([(1. * cos(s), y + .17 + .52 * sin(s)) for s in np.linspace(0, PI, 13)]); m.extrude("pierre", t, -.3, .04, back=True); m.extrude("pierre", t.difference(affinity.scale(t, .8, .7, origin=(0, y + .17))), 0, .18); m.ell("pierre", (0, y + .4, .06), (.17, .12, .06), 8)
    m.box("ardoise", (0, -.1, -1.35), (1.55, h + .3, 2.2)); m.extrude("ardoise", affinity.scale(t, .96, .94, origin=(0, y + .17)), -2.6, -.2); m.box("pierre", (0, y + .66, -.05), (.16, .12, .16)); m.ell("pierre", (0, y + .86, -.05), (.1, .11, .1), 8)
def lucarne_loin(m, mat, w, h, side, deep): # silhouette : corps, vantaux clairs, vitres
    O = baie(w, h, .14, 4); m.extrude(mat, O.buffer(side, join_style=2).intersection(rect(-9, -.1, 9, 9)), -deep, .04)
    for x0, x1 in ((-w / 2, -.03), (.03, w / 2)): m.quads("vitre", [[(x0 + .04, .06, .06), (x1 - .04, .06, .06), (x1 - .04, h - .14, .06), (x0 + .04, h - .14, .06)]])
    m.quads("menuiserie", [[(-w / 2, 0, .05), (w / 2, 0, .05), (w / 2, h - .1, .05), (-w / 2, h - .1, .05)]])
@piece
def lucarne_zinc_loin(m): lucarne_loin(m, "zinc", .95, 1.55, .22, 1.7)
@piece
def lucarne_pierre_loin(m): lucarne_loin(m, "pierre", 1., 1.75, .3, .3); m.box("ardoise", (0, -.1, -1.35), (1.55, 2.05, 2.2)); m.extrude("pierre", Polygon([(-.95, 2.02), (.95, 2.02), (0, 2.6)]), -2.4, .1)
@piece
def souche_mur(m): # mur de souches sur mitoyen, le long de X
    m.box("mur", (0, -1.5, 0), (2.7, 3., .52)); m.box("pierre", (0, 1.42, 0), (2.86, .14, .66))
    for k in range(7):
        with m.at(-1.14 + k * .38, 1.56, 0): m.lathe("terre", [(.13, 0), (.11, .08), (.1, .42), (.125, .44), (.125, .5), (.09, .5), (.08, .3)], 9)
    m.rod("fer", (1.2, 1.5, .1), (1.2, 3.6, .1), .018, seg=5); [m.box("fer", (1.2, 2.9 + k * .16, .1), (.02, .012, .9 - k * .14)) for k in range(4)]


# --- immeubles modernes, pavillons, bureaux, églises -------------------------------------------------
@piece
def fen_c(m): # cité : PVC blanc, coffre de volet roulant, appui béton
    w, h = 1.6, 1.35; O = baie(w, h); hole(m, O, w, h, .2); joinery(m, O.intersection(rect(-9, 0, 9, h - .17)), -.13, stile=.065, mat="blanc"); m.box("blanc", (0, h - .18, -.08), (w - .01, .17, .13)); mould(m, "beton", [(-.1, -.07), (.06, -.07), (.06, -.03), (-.1, .01)], -w / 2 - .06, w / 2 + .06); [m.box("alu", (e * (w / 2 - .02), .0, -.09), (.035, h - .17, .05)) for e in (-1, 1)]
@piece
def volet_roulant(m): # tablier d'un mètre
    m.box("blanc", (0, -1., -.095), (1.55, 1, .02)); [m.box("alu", (0, -1. + k * .055, -.083), (1.55, .008, .008)) for k in range(18)]
@piece
def fen_r(m): # récent : porte-fenêtre d'aluminium et garde-corps à barreaux
    w, h = 1.4, 2.1; O = baie(w, h); hole(m, O, w, h, .24); joinery(m, O, -.17, stile=.055, mat="alu"); mould(m, "alu", [(-.1, -.05), (.05, -.05), (.05, -.02), (-.1, .0)], -w / 2 - .03, w / 2 + .03); m.box("alu", (0, 1.0, .05), (w + .1, .045, .045)); m.box("alu", (0, .06, .05), (w + .1, .03, .03)); [m.box("alu", (-w / 2 + k * w / 12, .06, .05), (.014, .95, .014)) for k in range(13)]
@piece
def fen_p(m): # pavillon : petits bois, appui de pierre
    w, h = 1.2, 1.25; O = baie(w, h); hole(m, O, w, h, .2); joinery(m, O, -.13, rows=(.5,), mat="blanc"); mould(m, "beton", [(-.1, -.1), (.07, -.1), (.08, -.04), (-.1, .01)], -w / 2 - .09, w / 2 + .09); m.extrude("blanc", rect(-w / 2 - .1, h, w / 2 + .1, h + .14), -.02, .012)
@piece
def meneau(m): m.box("alu", (0, 0, .06), (.055, 3.5, .15)); m.box("alu", (0, -.03, .02), (1.8, .09, .07)); m.box("alu", (0, .78, .01), (1.8, .05, .05))
@piece
def fen_m(m): # église : baie en arc brisé, remplage, vitrail
    w, h = 1.5, 4.2; a = np.arccos((1.42 - w / 2) / 1.42); O = Polygon([(-w / 2, 0), (w / 2, 0)] + [(w / 2 - 1.42 + 1.42 * cos(t), h - 1.42 * sin(a) + 1.42 * sin(t)) for t in np.linspace(0, a, 8)] + [(-w / 2 + 1.42 - 1.42 * cos(t), h - 1.42 * sin(a) + 1.42 * sin(t)) for t in np.linspace(a, 0, 8)[1:]]); hole(m, O, w, h, .5, "pierre"); cut = [Polygon([(e * .36 - .3, .1), (e * .36 + .3, .1), (e * .36 + .3, 2.5), (e * .36, 2.95), (e * .36 - .3, 2.5)]) for e in (-1, 1)] + [Point(0, 3.3).buffer(.32, 5)]; m.extrude("pierre", O.difference(unary_union(cut)), -.42, -.3); m.extrude("noir", O, -.42, -.4)
    [m.extrude("fer", rect(-.7, y, .7, y + .02).intersection(O), -.4, -.38) for y in np.arange(.4, 3.4, .4)]; b = O.buffer(.2).intersection(rect(-9, 0, 9, 9)); m.extrude("pierre", b.difference(O), -.02, .05); m.extrude("pierre", O.buffer(.32).difference(O.buffer(.2)).intersection(rect(-9, 2.6, 9, 9)), -.02, .13); appui(m, w, .2)


if __name__ == "__main__":
    out = Glb()
    for name, m in KIT.items():
        v, n, uv = [], [], []
        for mat, l in m.parts.items():
            for a, b in l: v.append(a.reshape(-1, 3)); n.append(b.reshape(-1, 3)); uv.append(np.tile([PARTS.index(mat), 0.], (len(v[-1]), 1)))
        v, n, uv = (np.concatenate(x).astype(np.float32) for x in (v, n, uv))
        _, idx, inv = np.unique(np.round(np.concatenate([v * 2000, n * 100, uv], 1)).astype(np.int32), axis=0, return_index=True, return_inverse=True)
        out.mesh(name, [("piece", v[idx], n[idx], inv.reshape(-1), uv[idx])]); print(f"{name} {len(v) // 3}", end=", ")
    out.save(pathlib.Path(sys.argv[1]) / "facades.glb"); print()
