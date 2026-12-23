"""Personnages : formes sculptées par champs de distance (numpy), maillées, réduites, puis liées à un
squelette commun. Vêtements, cheveux et coiffes sont des pièces séparées, choisies par le jeu.
Couleur de sommet : R = occlusion, G = masque (lèvres, sourcils, joints), B = zone claire. UV/UV2 = position au repos (tissu)."""
from common import *
from skimage import measure

OS = { # articulation -> (parent, position au repos) ; avant = +Y, gauche = -X (Godot : avant -Z, droite +X)
    "hanches": (None, (0, 0, .96)), "ventre": ("hanches", (0, -.005, 1.06)), "buste": ("ventre", (0, -.012, 1.24)),
    "cou": ("buste", (0, -.015, 1.485)), "tete": ("cou", (0, .0, 1.565)),
}
for s, n in ((-1, "G"), (1, "D")):
    OS["bras" + n] = ("buste", (s * .176, -.012, 1.412)); OS["avant_bras" + n] = ("bras" + n, (s * .262, -.022, 1.165)); OS["main" + n] = ("avant_bras" + n, (s * .315, .012, .925))
    OS["cuisse" + n] = ("hanches", (s * .094, 0, .925)); OS["tibia" + n] = ("cuisse" + n, (s * .105, .004, .505)); OS["pied" + n] = ("tibia" + n, (s * .108, -.018, .095))
J = {k: np.array(v[1], float) for k, v in OS.items()}


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def ell(P, c, r, rot=None):
    q = P - np.array(c)
    if rot is not None: q = q @ rot
    r = np.stack(np.broadcast_arrays(*r), -1); k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def cap(P, a, b, ra, rb, sq=(1, 1)):
    """Cône arrondi ; sq = aplatissement x, y de la section."""
    a, b = np.array(a, float), np.array(b, float); ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    d = P - a - t[..., None] * ab
    d = d / np.array([sq[0], sq[1], 1.0])
    return (np.linalg.norm(d, axis=-1) - (ra + (rb - ra) * t)) * min(sq)


def rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def wrinkle(P, amp, seed=0):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    return amp * (np.sin(38 * z + 9 * x + 3 * np.sin(11 * y + seed) + 4 * np.sin(7 * x + seed)) * .6 + np.sin(71 * z - 23 * y + 6 * np.sin(17 * x + seed)) * .4)


class Part:
    """Union lisse de primitives étiquetées par os : la proximité relative donne les poids du squelette."""
    def __init__(self): self.p = []
    def add(self, bone, fn, k=.03): self.p.append((bone, fn, k)); return self
    def field(self, P):
        d = None
        for _, fn, k in self.p:
            e = fn(P); d = e if d is None else smin(d, e, k)
        return d
    def weights(self, P, h):
        by = {}
        for b, fn, _ in self.p:
            e = fn(P); by[b] = np.minimum(by[b], e) if b in by else e
        n = list(by); D = np.stack([by[b] for b in n], 1); D = D - D.min(1, keepdims=True)
        W = np.exp(-(D / h) ** 1.0); W[W < .02] = 0
        return n, W / W.sum(1, keepdims=True)


def mc(name, field, lo, hi, step, mat, target, part=None, h=.022, bone=None, sm=2):
    lo, hi = np.array(lo, float), np.array(hi, float)
    ax = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32)
    F = field(G)
    v, f, _, _ = measure.marching_cubes(F, 0, spacing=(step,) * 3)
    ob = mesh_object(name, v + lo, f[:, ::-1], [mat])
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    if sm: modifier(ob, "SMOOTH", factor=.5, iterations=sm)
    t = tris(ob)
    if t > target: modifier(ob, "DECIMATE", ratio=target / t, use_symmetry=False)
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    ob["_"] = 0
    co = np.array([x.co for x in ob.data.vertices])
    if part is not None:
        n, W = part.weights(co, h)
    else:
        n, W = [bone], np.ones((len(co), 1))
    for j, b in enumerate(n):
        g = ob.vertex_groups.new(name=b)
        for i in np.nonzero(W[:, j] > .01)[0]: g.add([int(i)], float(W[i, j]), "REPLACE")
    return ob, co


def colors(ob, fn):
    """fn(positions) -> (n, 3) ; couleurs de sommet + UV de repos."""
    co = np.array([x.co for x in ob.data.vertices]); c = np.clip(fn(co), 0, 1)
    a = ob.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
    a.data.foreach_set("color_srgb", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
    for n, (i, j) in (("UVMap", (0, 2)), ("UV2", (1, 2))):
        u = ob.data.uv_layers.new(name=n); idx = np.array([l.vertex_index for l in ob.data.loops])
        u.data.foreach_set("uv", co[idx][:, (i, j)].astype(np.float32).ravel())
    return ob


def white(co): return np.tile([1.0, 0.0, 0.0], (len(co), 1))


# --- Tête ------------------------------------------------------------------------------------------
# Trois visages d'homme : [largeur des ailes du nez, saillie de l'arête, épaisseur des lèvres, longueur du menton, pommettes]
FACES = ((1.0, 0.0, 1.0, 0.0, 0.0), (1.38, -.0035, 1.45, .002, .002), (.95, .0035, 1.08, -.005, -.001))


def head_field(P, fem, face=0):
    nw, nb, lt, ch, ck = FACES[face]
    w = .95 if fem else 1.0
    Q = P.copy(); Q[..., 0] = np.abs(Q[..., 0]) / w                                   # symétrie
    d = ell(Q, (0, -.018, 1.700), (.0775, .096, .088))                                 # crâne
    d = smin(d, ell(Q, (0, .032, 1.655), (.062, .060, .074)), .03)                      # massif facial
    d = smin(d, ell(Q, (0, .044, 1.606), (.046 if fem else .053, .046, .036)), .022)    # mandibule
    d = smin(d, ell(Q, (.036, .012, 1.622), (.024 if not fem else .02, .035, .032)), .025)  # angle de la mâchoire
    d = smin(d, ell(Q, (0, .078, 1.584 + ch), (.016, .013, .012)), .018)                     # menton
    d = smin(d, ell(Q, (.043 + ck, .060 + ck, 1.660), (.019, .017, .013)), .02)                   # pommette
    d = smin(d, cap(Q, (.012, .087, 1.703), (.044, .072, 1.702), .0075 if not fem else .005, .006), .014)  # arcade
    d = -smin(-d, ell(Q, (.0315, .097, 1.684), (.0165, .016, .0115)), .010)             # orbite
    d = smin(d, cap(Q, (0, .090 + nb, 1.692), (0, .110 + nb * .3, 1.653), .0062 * (1 + (nw - 1) * .6), .0095 * (1 + (nw - 1) * .5)), .010)         # arête du nez
    d = smin(d, ell(Q, (.0105 * nw, .099, 1.648), (.0072 * nw, .010, .0065)), .006)               # ailes du nez
    d = -smin(-d, ell(Q, (.0062 * nw, .102, 1.6415), (.0032 * nw, .006, .003)), .002)             # narines
    d = smin(d, ell(Q, (0, .083, 1.618), (.021, .012, .010)), .012)                     # philtrum
    d = smin(d, ell(Q, (.004, .0925 + (lt - 1) * .004, 1.6165 + (lt - 1) * .003), (.0195, .0068 * lt, .0042 * lt)), .004)             # lèvre supérieure
    d = smin(d, ell(Q, (0, .0915 + (lt - 1) * .004, 1.6065 - (lt - 1) * .003), (.0175, .0072 * lt, .0052 * lt)), .004)                # lèvre inférieure
    d = -smin(-d, ell(Q, (0, .101, 1.6118), (.024, .008, .0011)), .002)                 # bouche
    # paupières : bourrelet autour de l'œil, fendu
    lid = ell(Q, (.0315, .0785, 1.6835), (.0165, .0150, .0125))
    slit = ell(Q, (.0315, .094, 1.6828), (.0135, .020, .0050))
    d = smin(d, np.maximum(lid, -slit), .004)
    # oreille
    R = ry(.12) @ rx(-.15)
    e = ell(Q, (.0795, -.012, 1.668), (.0075, .018, .030), R); e = np.maximum(e, -ell(Q, (.0885, -.008, 1.670), (.0075, .0105, .018), R))
    d = smin(d, e, .008)
    # cou, trapèzes
    r = .047 if fem else .057
    d = smin(d, cap(P, (0, -.018, 1.44), (0, -.008, 1.62), r * 1.08, r, (1, 1.02)), .022)
    d = smin(d, cap(Q, (.02, .015, 1.462), (.045, -.025, 1.60), .012, .013), .02)
    return d


def head(M, fem, face=0):
    lt = FACES[face][2]
    p = Part().add("tete", lambda P: np.where(P[..., 2] > 1.575, -.02, (1.575 - P[..., 2]) - .02)).add("cou", lambda P: np.abs(P[..., 2] - 1.525) - .03).add("buste", lambda P: P[..., 2] - 1.468)
    ob, co = mc("tete", lambda P: head_field(P, fem, face), (-.105, -.135, 1.43), (.105, .13, 1.80), .0032, M["peau"], 5200, p, h=.02, sm=1)
    def col(co):
        x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
        lip = np.minimum(ell(np.stack([x, y, z], 1), (.003, .0935, 1.6165 + (lt - 1) * .003), (.021, .010 * lt, .0050 * lt)), ell(np.stack([x, y, z], 1), (0, .0925, 1.6065 - (lt - 1) * .003), (.019, .010 * lt, .0058 * lt)))
        lips = np.clip(-lip / .002 + .3, 0, 1)
        zb = 1.7065 + .10 * (x - .012) - 4.0 * np.maximum(x - .036, 0) ** 1.5
        brow = np.clip(1.4 - np.abs(z - zb) / (.0036 if fem else .0048), 0, 1) * (x > .011) * (x < .052) * (y > .05)
        ao = np.ones(len(co)); ao -= .45 * np.exp(-((x - .0315) ** 2 / .0003 + (z - 1.690) ** 2 / .00012)) * (y > .04)
        ao -= .35 * np.exp(-((z - 1.578) / .018) ** 2) * (y > .0) * (z < 1.60); ao -= .5 * np.exp(-((x - .0062) ** 2 / .00002 + (z - 1.6415) ** 2 / .00001)) * (y > .08)
        ao -= .5 * np.exp(-(((z - 1.6118) / .0012) ** 2)) * (x < .022) * (y > .08)
        # G : lèvres 0,5..., sourcils 1 ; B : zone de barbe
        beard = np.clip((1.632 - z) / .02, 0, 1) * np.clip((z - 1.555) / .02, 0, 1) * (y > -.01) * (0 if fem else 1) * (1 - lips)
        return np.stack([ao, np.where(brow > .3, .6 + .4 * brow, lips * .45), beard], 1)
    colors(ob, col)
    eyes = []
    for s in (-1, 1):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=.0122)
        e = bm_object("oeil", bm, [M["oeil"]]); e.rotation_euler = (-math.pi / 2, 0, 0); e.location = (s * .0315 * (.95 if fem else 1), .0775, 1.6828); apply(e)
        g = e.vertex_groups.new(name="tete"); g.add(list(range(len(e.data.vertices))), 1, "REPLACE"); 
        c = np.array(e.location) if False else np.array([s * .0315 * (.95 if fem else 1), .0775, 1.6828])
        def ec(co, c=c):
            r = np.hypot(co[:, 0] - c[0], co[:, 2] - c[2]); f = co[:, 1] > c[1]
            return np.stack([np.where(f & (r < .0026), 0, 1), np.where(f & (r < .0063), 1, 0), np.zeros(len(co))], 1)
        colors(e, ec); eyes.append(e)
    return [ob] + eyes


def hair(M, kind, fem):
    def f(P):
        w = .95 if fem else 1; Q = P.copy(); Q[..., 0] = np.abs(Q[..., 0]) / w
        x, y, z = Q[..., 0], Q[..., 1], Q[..., 2]
        a = np.arctan2(P[..., 0], -P[..., 1] + .02)
        strand = .0022 * np.sin(a * 46 + 9 * np.sin(z * 31)) + .0016 * np.sin(a * 91 + z * 60)
        th = {"court": .012, "ras": .004, "long": .017, "carre": .018, "chignon": .010, "degrade": .0035, "boucle": .016}[kind]
        d = ell(Q, (0, -.018, 1.700), (.0775 + th, .096 + th, .088 + th)) + strand
        curl = .0032 * np.sin(P[..., 0] * 330 + 2 * np.sin(z * 210)) * np.sin(P[..., 1] * 310 + 2 * np.sin(P[..., 0] * 190)) * np.sin(z * 300)
        line = 1.735 + .012 * np.cos(x * 60) - np.clip((.052 - y) / .05, 0, 1) * .05 - np.clip((.0 - y) / .05, 0, 1) * (.075)   # implantation
        cut = (line - z) * .75
        d2 = np.maximum(d, cut)
        if kind == "court":
            d2 = smin(d2, ell(Q, (.0, .055, 1.772), (.055, .035, .018)) + strand, .02)
        if kind == "degrade":                                                               # côtés ras, dessus crépu
            d2 = smin(d2, np.maximum(ell(Q, (0, -.012, 1.722), (.076, .096, .082)) + curl * 1.3, 1.752 + .03 * np.clip(-y * 8, 0, 1) - z), .012)
        if kind == "boucle":                                                                # boucles sur le dessus et le front
            d2 = smin(np.maximum(ell(Q, (0, -.018, 1.700), (.0815, .100, .092)), cut), np.maximum(ell(Q, (0, -.008, 1.734), (.080, .096, .072)) + curl * 2.4, 1.738 + .04 * np.clip(-y * 8, 0, 1) - z), .012)
        if kind in ("long", "carre"):
            bot = 1.40 if kind == "long" else 1.565
            side = np.maximum(ell(Q, (0, -.030, 1.60), (.094 + .02 * np.clip((1.62 - z) * 5, 0, 1), .090, .25 if kind == "long" else .16)) + strand * 1.6, np.maximum(bot - z + .008 * np.sin(a * 13), z - 1.70))
            face = ell(Q, (0, .085, 1.63), (.066, .085, .115)); neck = np.linalg.norm(P[..., :2] - np.array([0, .03]), axis=-1) - .06
            d2 = np.minimum(d2, np.maximum(np.maximum(side, -face), np.where(z < 1.6, -neck, -1)))
        if kind == "chignon":
            d2 = smin(d2, ell(P, (0, -.125, 1.725), (.036, .032, .036)) + strand * 1.5, .012)
        return np.maximum(d2, -(ell(Q, (0, -.018, 1.700), (.074, .092, .084))))
    p = Part().add("tete", lambda P: 1.50 - P[..., 2]).add("buste", lambda P: P[..., 2] - 1.45)
    ob, co = mc("cheveux_" + kind, f, (-.13, -.175, 1.36), (.13, .12, 1.83), .0042, M["cheveux"], 1900 if kind != "long" else 2600, p, h=.03, sm=1)
    return [colors(ob, lambda co: np.stack([np.clip(.45 + (co[:, 2] - 1.55) * 3, .35, 1), np.zeros(len(co)), np.zeros(len(co))], 1))]


# --- Vêtements ---------------------------------------------------------------------------------------
def top(M, kind, fem):
    sh = .92 if fem else 1.0
    p = Part()
    t = {"blouson": .016, "manteau": .020, "tshirt": .004, "chemise": .008, "uniforme": .018, "capuche": .021}[kind]
    bx = .150 * sh + t; wx = (.118 if fem else .142) + t; hx = (.158 if fem else .148) + t
    p.add("buste", lambda P: ell(P, (0, -.010, 1.335), (bx, .100 + t, .165)), .05)
    p.add("buste", lambda P: cap(P, (-.118 * sh, -.018, 1.418), (.118 * sh, -.018, 1.418), .046 + t * .7, .046 + t * .7), .07)
    if fem:
        for s in (-1, 1): p.add("buste", lambda P, s=s: ell(P, (s * .066, .050, 1.305), (.066, .056, .062)), .06)
    else:
        for s in (-1, 1): p.add("buste", lambda P, s=s: ell(P, (s * .072, .055, 1.355), (.080, .042 + t, .062)), .04)
    p.add("ventre", lambda P: ell(P, (0, .0, 1.12), (wx, .098 + t, .150)), .06)
    p.add("hanches", lambda P: ell(P, (0, -.008, .965), (hx, .106 + t, .110)), .06)
    p.add("cou", lambda P: cap(P, (0, -.018, 1.44), (0, -.012, 1.50), .072 + t * .4, .062 + t * .35), .035)
    for s, n in ((-1, "G"), (1, "D")):
        A, E, W = J["bras" + n], J["avant_bras" + n], J["main" + n]
        ra = (.046 if fem else .054) + t * .8
        p.add("bras" + n, lambda P, A=A, E=E, ra=ra: cap(P, A * [sh, 1, 1], E, ra * .94, ra * .84), .05)
        if kind != "tshirt":
            p.add("avant_bras" + n, lambda P, E=E, W=W, ra=ra: cap(P, E, W, ra * .86, ra * .70), .03)
    low = {"blouson": .925, "manteau": .60, "tshirt": .93, "chemise": .91, "uniforme": .90, "capuche": .89}[kind]
    if kind == "manteau":
        for s, n in ((-1, "G"), (1, "D")):
            p.add("cuisse" + n, lambda P, s=s: cap(P, (s * .070, -.004, .92), (s * .088, 0, .58), .118, .125, (1, .95)), .08)
    def f(P):
        z = P[..., 2]; x = np.abs(P[..., 0])
        d = p.field(P)
        d = d + wrinkle(P, .0055 if kind != "tshirt" else .0030) * np.clip((1.40 - z) * 6, .25, 1)
        inner = np.where(x < .24, low - z, -1)
        d = np.maximum(d, inner)
        col = np.linalg.norm(P[..., :2] - np.array([0, .004]), axis=-1)
        if kind in ("blouson", "manteau", "chemise", "uniforme"):                          # col relevé, ouvert devant
            ring = np.maximum(np.abs(col - (.070 + (z - 1.47) * .25)) - .0065, np.abs(z - 1.493) - .032)
            d = np.minimum(d, np.maximum(ring, -(P[..., 1] - .030 - x * .9)) * .8 if False else np.maximum(ring, (P[..., 1] - .055) + (.03 - x) * .9))
            d = np.maximum(d, -ell(P, (0, .095, 1.485), (.030 + 0 * z, .055, .085)))        # encolure en V
        d = np.maximum(d, np.where(z > 1.462, (.056 - col), -1))                            # passage du cou
        if kind == "capuche":                                                               # capuche tombée dans le dos, cordons, poche ventrale
            hood = np.maximum(ell(P, (0, -.062, 1.478), (.112, .072, .062)), -ell(P, (0, -.030, 1.520), (.078, .062, .060)))
            ring = np.maximum(ell(P, (0, -.004, 1.478), (.094, .086, .030)), .060 - col)
            d = smin(smin(d, hood, .02), ring, .015)
            d = np.minimum(d, np.minimum(cap(P, (-.028, .098, 1.462), (-.032, .108, 1.335), .0032, .0032), cap(P, (.028, .098, 1.462), (.030, .108, 1.350), .0032, .0032)))
            d = np.minimum(d, np.maximum(np.maximum(d - .006, np.abs(z - 1.03) - .055), np.maximum(x - .115 + np.clip(z - 1.03, 0, 1) * .8, .02 - P[..., 1])))
        if kind in ("tshirt", "capuche"):                                                   # bord côte de l'encolure
            d = np.minimum(d, np.hypot(np.hypot(P[..., 0], P[..., 1] - .006) - .066, z - 1.474 + .10 * (P[..., 1] - .006)) - .0085)
        if kind in ("blouson", "uniforme", "capuche"):                                                # bord côte
            d = np.minimum(d, np.maximum(np.abs(z - low - .022) - .022, np.abs(ell(P, (0, -.006, low + .02), (hx + .004, .112 + t, .3))) - .006))
        zip_ = np.maximum(np.maximum(np.abs(P[..., 0]) - .0045, .06 - P[..., 1]), z - 1.42)
        if kind not in ("tshirt", "capuche"): d = np.where((np.abs(P[..., 0]) < .006) & (P[..., 1] > .04) & (z < 1.42), d - .0025, d)
        if kind == "tshirt": 
            for s, n in ((-1, "G"), (1, "D")):
                pass
        return d
    ob, co = mc("haut_" + kind, f, (-.40, -.19, min(low, .88) - .02), (.40, .19, 1.55), .0070, M["haut"], 5200 if kind != "manteau" else 5800, p, h=.020)
    def c(co):
        x, y, z = co.T
        ao = np.ones(len(co)); ax = np.abs(x); ao -= .5 * np.exp(-((ax - .165) / .03) ** 2) * (z < 1.38) * (z > 1.0) * .8
        front = (np.abs(x) < .012) & (y > .03) & (z < 1.43) & (kind != "capuche")
        return np.stack([ao, front * 1.0, ((z < low + .04) | (z > 1.47)) * 1.0], 1)
    return [colors(ob, c)]


def bottom(M, kind, fem):
    p = Part(); hx = .150 if fem else .140
    p.add("hanches", lambda P: ell(P, (0, -.012, .945), (hx, .108, .115)), .05)
    for s, n in ((-1, "G"), (1, "D")):
        H, K, F = J["cuisse" + n], J["tibia" + n], J["pied" + n]
        a, b, c = (.080, .054, .046) if fem else (.086, .062, .056)
        if kind == "jupe":
            continue
        p.add("cuisse" + n, lambda P, H=H, K=K: cap(P, H - [0, .006, .02], K, a, b), .04)
        p.add("tibia" + n, lambda P, K=K, F=F: cap(P, K, F + [0, .0, .035], b, c), .035)
        p.add("tibia" + n, lambda P, K=K: ell(P, K + [0, -.022, -.12], (b * .92, b * .95, .12)), .04)
    def f(P):
        z = P[..., 2]; d = p.field(P)
        kn = np.exp(-((z - .50) / .10) ** 2) + np.exp(-((z - .13) / .06) ** 2) * 1.3 + np.exp(-((z - .86) / .06) ** 2)
        d = d + wrinkle(P, .0042, 2) * (.35 + kn)
        crotch = np.maximum(np.abs(P[..., 0]) - .004, z - .84); d = np.maximum(d, -crotch)
        return np.maximum(np.maximum(d, z - 1.035), .068 - z)
    ob, co = mc("bas_" + kind, f, (-.21, -.17, .05), (.21, .17, 1.05), .0075, M["bas"], 3400, p, h=.020)
    def c(co):
        x, y, z = co.T
        return np.stack([1 - .55 * np.exp(-(x / .03) ** 2) * (z < .88), (np.abs(np.abs(x) - .165) < .006) * 1.0, np.exp(-((z - .5) / .1) ** 2) * (y > 0)], 1)
    return [colors(ob, c)]


def hands(M, fem, arms=False):
    out = []
    k = .88 if fem else 1
    for s, n in ((-1, "G"), (1, "D")):
        W = J["main" + n]; E = J["avant_bras" + n]; d = (W - E) / np.linalg.norm(W - E)
        X = np.array([0., 1, 0]); X = X - d * (X @ d); X /= np.linalg.norm(X); N = np.cross(d, X) * s      # X = vers le pouce (avant), N = dos de la main
        L = lambda a, b, c: W + (d * a + X * b + N * c) * k
        p = Part()
        p.add("main" + n, lambda P: cap(P, L(-.02, 0, 0), L(.03, 0, 0), .026 * k, .030 * k, (.80, 1.0)), .02)
        for i, (b, l) in enumerate(((.027, .070), (.009, .078), (-.009, .072), (-.026, .056))):
            curl = -.012 - .004 * i
            q = [L(.05, b * .95, 0), L(.05 + l * .42 + .02, b * 1.05, curl * .5), L(.05 + l * .95, b * 1.05, curl * 2.6)]
            p.add("main" + n, lambda P, q=q: cap(P, L(.02, b * .8, 0), q[0], .013 * k, .0105 * k), .010) if False else None
            p.add("main" + n, lambda P, a=L(.018, b * .85, 0), q=q: cap(P, a, q[0], .0125 * k, .0100 * k), .010)
            p.add("main" + n, lambda P, q=q: cap(P, q[0], q[1], .0098 * k, .0088 * k), .004)
            p.add("main" + n, lambda P, q=q: cap(P, q[1], q[2], .0088 * k, .0072 * k), .003)
        t = [L(.0, .022, -.006), L(.032, .048, -.014), L(.066, .056, -.022)]
        p.add("main" + n, lambda P: cap(P, t[0], t[1], .0145 * k, .011 * k), .012); p.add("main" + n, lambda P: cap(P, t[1], t[2], .0108 * k, .0085 * k), .004)
        r = .031 * k
        p.add("avant_bras" + n, lambda P: cap(P, W - d * (.24 if arms else .06), W - d * .01, .043 * k if arms else r, .0255 * k), .02)
        if arms: p.add("bras" + n, lambda P: cap(P, E + (J["bras" + n] - E) * .6, E, .038 * k, .039 * k), .03)
        P0 = np.array([W, L(.17, 0, 0), E if arms else W, E + (J["bras" + n] - E) * .62 if arms else W]); lo, hi = P0.min(0) - .075, P0.max(0) + .075
        ob, co = mc("bras_nus" if arms else "mains", p.field, lo, hi, .0038 if not arms else .0045, M["peau"], 1100 if not arms else 1500, p, h=.012, sm=1)
        out.append(colors(ob, white))
    o = join(out, "bras_nus" if arms else "mains")
    return [o]


def shoes(M, fem):
    out = []
    for s, n in ((-1, "G"), (1, "D")):
        F = J["pied" + n]; x = F[0] + s * .006
        def f(P, x=x, s=s):
            q = P.copy(); q[..., 0] = q[..., 0] - x - s * .10 * np.clip(q[..., 1], 0, .2)
            z = q[..., 2]
            d = cap(q, (0, -.045, .052), (0, .125, .036), .046, .036, (.92, 1)); d = smin(d, ell(q, (0, .13, .035), (.044, .055, .030)), .03)
            d = smin(d, cap(q, (0, -.030, .06), (0, -.026, .125), .044, .043), .03)
            sole = np.maximum(np.maximum(ell(q, (0, .045, .02), (.049, .148, .2)), z - .024), -z + .001)
            d = np.minimum(np.maximum(d, .018 - z), sole)
            return np.maximum(d, z - .135)
        ob, co = mc("chaussures", f, (x - .08, -.13, -.01), (x + .08, .22, .15), .0055, M["chaussure"], 700, None, bone="pied" + n, sm=1)
        out.append(colors(ob, lambda co: np.stack([np.ones(len(co)), (co[:, 2] < .024) * 1.0, np.zeros(len(co))], 1)))
    return [join(out, "chaussures")]


def headgear(M, kind):
    if kind == "casquette":
        def f(P):
            Q = P.copy(); Q[..., 0] = np.abs(Q[..., 0]); z = Q[..., 2]
            d = np.maximum(ell(Q, (0, -.018, 1.712), (.093, .113, .092)), 1.727 - z)
            v = np.maximum(ell(Q, (0, .085, 1.728 + 0), (.078, .095, .03)), np.abs(z - 1.733 + .30 * np.maximum(Q[..., 1] - .08, 0) + 2.2 * Q[..., 0] ** 2) - .003); v = np.maximum(v, .06 - Q[..., 1])
            return np.minimum(d, v)
    else: # casquette plate de police
        def f(P):
            Q = P.copy(); Q[..., 0] = np.abs(Q[..., 0]); z = Q[..., 2] - .10 * Q[..., 1]
            band = np.maximum(ell(Q, (0, -.018, 1.72), (.092, .111, .3)), np.abs(z - 1.747) - .020)
            crown = ell(Q, (0, -.012, 1.782), (.128, .138, .024), rx(-.12))
            v = np.maximum(ell(Q, (0, .088, 1.73), (.075, .075, .03)), np.abs(Q[..., 2] - 1.736 + .55 * np.maximum(Q[..., 1] - .08, 0) + 2.2 * Q[..., 0] ** 2) - .003); v = np.maximum(v, .062 - Q[..., 1])
            return np.minimum(smin(band, crown, .012), v)
    ob, co = mc("coiffe_" + kind, f, (-.15, -.17, 1.68), (.15, .20, 1.84), .0045, M["coiffe"], 1300, None, bone="tete", sm=1)
    return [colors(ob, lambda co: np.stack([np.ones(len(co)), ((co[:, 1] > .065) & (co[:, 2] < 1.742)) * 1.0, np.zeros(len(co))], 1))]


def belt(M):
    parts = [lathe("ceinture", [(.150, .955), (.158, .955), (.158, 1.0), (.150, 1.0)], M["cuir"], seg=28)]
    parts[0].scale = (1.06, .78, 1); parts[0].location = (0, -.006, 0); apply(parts[0])
    parts += [box("etui", (.045, .08, .16), (.182, .0, .925), M["cuir"], bevel=.012), box("crosse", (.028, .045, .07), (.184, -.01, 1.02), M["cuir"], bevel=.008),
        box("radio", (.035, .05, .11), (-.182, .0, .97), M["cuir"], bevel=.008), box("boucle", (.05, .012, .035), (0, .122, .977), M["metal"], bevel=.004), box("menottes", (.05, .03, .06), (-.10, -.128, .96), M["cuir"], bevel=.01)]
    o = join(parts, "ceinturon"); g = o.vertex_groups.new(name="hanches"); g.add(list(range(len(o.data.vertices))), 1, "REPLACE")
    return [colors(o, white)]


def armature():
    a = bpy.data.armatures.new("squelette"); ob = bpy.data.objects.new("squelette", a); bpy.context.scene.collection.objects.link(ob)
    active(ob); bpy.ops.object.mode_set(mode="EDIT")
    for n, (par, pos) in OS.items():                                                       # orientations identiques : rotations = axes du modèle
        b = a.edit_bones.new(n); b.head = pos; b.tail = Vector(pos) + Vector((0, .05, 0)); b.roll = 0
        if par: b.parent = a.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def build(fem):
    M = dict(peau=material("peau", (.52, .31, .22), .5), oeil=material("oeil", (.75, .73, .70), .08), cheveux=material("cheveux", (.05, .03, .02), .55), haut=material("haut", (.055, .045, .04), .5),
        bas=material("bas", (.045, .07, .13), .9), chaussure=material("chaussure", (.03, .02, .015), .5), coiffe=material("coiffe", (.02, .03, .07), .7), cuir=material("cuir", (.012, .012, .013), .45), metal=material("metal", (.7, .7, .7), .2, 1))
    obs = [join(head(M, fem), "visage")] # « tete » est déjà le nom de l'os
    if not fem: obs += [join(head(M, fem, k), "visage%d" % (k + 1)) for k in (1, 2)]
    for k in (("long", "carre", "chignon") if fem else ("court", "ras", "degrade", "boucle")): obs += hair(M, k, fem)
    for k in (("blouson", "manteau", "tshirt", "capuche") if fem else ("blouson", "manteau", "tshirt", "uniforme", "capuche")): obs += top(M, k, fem)
    obs += bottom(M, "pantalon", fem) + hands(M, fem) + hands(M, fem, True) + shoes(M, fem)
    if not fem: obs += headgear(M, "casquette") + headgear(M, "police") + belt(M)
    return obs


if __name__ == "__main__":
    sexe = sys.argv[1]; shots = sys.argv[2] if len(sys.argv) > 2 else ""
    fem = sexe == "femme"; reset(); obs = build(fem)
    if shots: # aperçu : couleurs de sommet appliquées grossièrement
        for n, ex in (("peau", 1), ("oeil", 2)):
            nt = bpy.data.materials[n].node_tree; a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"; sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(a.outputs[0], sp.inputs[0])
            m1 = nt.nodes.new("ShaderNodeMix"); m1.data_type = "RGBA"; b = nt.nodes["Principled BSDF"].inputs["Base Color"]
            m1.inputs[6].default_value = b.default_value[:]; m1.inputs[7].default_value = (.10, .05, .035, 1) if ex == 1 else (.07, .05, .03, 1); nt.links.new(sp.outputs[1], m1.inputs[0])
            m2 = nt.nodes.new("ShaderNodeMix"); m2.data_type = "RGBA"; m2.blend_type = "MULTIPLY"; m2.inputs[0].default_value = 1; nt.links.new(m1.outputs[2], m2.inputs[6]); cb = nt.nodes.new("ShaderNodeCombineColor")
            for q in range(3): nt.links.new(sp.outputs[0], cb.inputs[q])
            nt.links.new(cb.outputs[0], m2.inputs[7]); nt.links.new(m2.outputs[2], b)
        keep = {"visage", "cheveux_long" if fem else "cheveux_court", "haut_manteau" if fem else "haut_blouson", "bas_pantalon", "mains", "chaussures"}
        for o in obs: o.hide_render = o.name not in keep
        preview(shots + f"_{sexe}_0.png", (1.2, 3.2, 1.35), (0, 0, .92), size=(420, 720), samples=8, lens=52, sun=(.6, .8, .7))
        preview(shots + f"_{sexe}_1.png", (.28, .62, 1.68), (0, 0, 1.65), size=(620, 720), samples=12, lens=52)
        preview(shots + f"_{sexe}_2.png", (-1.6, -3.0, 1.3), (0, 0, .92), size=(420, 720), samples=8, lens=52)
        if not fem:
            for o in obs: o.hide_render = o.name not in {"visage", "cheveux_ras", "haut_uniforme", "bas_pantalon", "mains", "chaussures", "coiffe_police", "ceinturon"}
            preview(shots + f"_{sexe}_3.png", (.7, 3.2, 1.35), (0, 0, .92), size=(420, 720), samples=8, lens=52)
            for i, (v, hr, tp) in enumerate((("visage2", "degrade", "capuche"), ("visage3", "boucle", "tshirt"))):
                for o in obs: o.hide_render = o.name not in {v, "cheveux_" + hr, "haut_" + tp, "bas_pantalon", "chaussures", "bras_nus" if tp == "tshirt" else "mains"}
                preview(shots + f"_{sexe}_{4 + i}.png", (.28, .72, 1.62), (0, 0, 1.58), size=(620, 720), samples=12, lens=46)
                preview(shots + f"_{sexe}_{6 + i}.png", (-1.4, -2.9, 1.5), (0, 0, .95), size=(420, 720), samples=8, lens=52)
        else:
            for o in obs: o.hide_render = o.name not in {"visage", "cheveux_carre", "haut_tshirt", "bas_pantalon", "bras_nus", "chaussures"}
            preview(shots + f"_{sexe}_3.png", (.7, 3.2, 1.35), (0, 0, .92), size=(420, 720), samples=8, lens=52)
        for o in obs: o.hide_render = False
    arm = armature()
    for o in obs:
        o.parent = arm; m = o.modifiers.new("Armature", "ARMATURE"); m.object = arm
    bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True)
    for o in obs: o.select_set(True)
    path = os.path.join(ASSETS, "people", sexe + ".glb"); os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_image_format="NONE", export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_skins=True, export_def_bones=False)
    print("export", sexe, [(o.name, tris(o)) for o in obs], os.path.getsize(path) // 1024, "Ko")
