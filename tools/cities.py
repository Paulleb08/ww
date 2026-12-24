"""Transforme les extraits BD TOPO® (tools/cities_fetch.py) en villes jouables à l'échelle 1:1.
Usage : cities.py dossier_cache dossier_sortie [ville...]       (paquets : shapely>=2.1, numpy, pillow)

Repère du jeu : x vers l'est, z vers le sud, origine au coin nord-ouest de l'emprise, sol plat à y = 0.
Sortie <ville>.bin : « HXC1 », tailles de l'index, index compressé, puis un bloc zlib par carré de CHUNK mètres.
Index et blocs sont des Variant Godot sérialisés (bytes_to_var), donc relus sans boucle côté jeu."""
import gzip, json, math, pathlib, random, struct, sys, zlib
from concurrent.futures import ProcessPoolExecutor, as_completed
import numpy as np
import shapely
from shapely import STRtree, affinity
from shapely.geometry import LineString, MultiLineString, MultiPolygon, Point, Polygon, box
from shapely.ops import linemerge, polygonize, unary_union
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from cities_fetch import AREAS
from cities_landmarks import LANDMARKS

CHUNK = 200.0
KERB = 0.15
FLOOR = {"haussmann": (4.4, 3.1), "faubourg": (3.8, 2.9), "ancien": (3.8, 3.0), "hall": (5.5, 5.0), "cite": (0.4, 2.8), "recent": (3.4, 2.8),
    "pavillon": (0.25, 2.7), "bureaux": (5.0, 3.5), "monument": (6.0, 7.0)} # rez-de-chaussée, étage : mêmes cotes que CityGenerator.STYLES
STYLES = list(FLOOR)
WALLS = ["pierre", "enduit", "brique", "beton", "crepi", "bardage"]
ROOFS = ["zinc", "ardoise", "tuile", "gravier"]

# Matière et palette des immeubles anciens de chaque ville
OLD = {
    "nantes": ("pierre", [(.93, .90, .82), (.88, .86, .79), (.95, .93, .87), (.84, .80, .70)]), # tuffeau
    "paris": ("pierre", [(.90, .84, .72), (.86, .80, .69), (.93, .88, .78), (.82, .77, .68)]),
    "bordeaux": ("pierre", [(.92, .82, .62), (.88, .78, .60), (.94, .86, .69), (.80, .71, .55)]), # pierre blonde
    "marseille": ("enduit", [(.90, .74, .52), (.88, .62, .46), (.92, .82, .66), (.83, .70, .55), (.93, .78, .58), (.80, .56, .42)]),
    "lyon": ("enduit", [(.87, .68, .50), (.84, .60, .45), (.90, .78, .60), (.78, .66, .55), (.86, .72, .48), (.74, .55, .45)]),
    "saint_denis": ("enduit", [(.86, .82, .74), (.80, .76, .69), (.88, .80, .66)]),
}
OLD |= {"nantes_nord": OLD["nantes"], "merignac": OLD["bordeaux"], "marseille_nord": OLD["marseille"], "lyon_est": OLD["lyon"]}
RENDER = [(.95, .94, .90), (.90, .88, .82), (.86, .84, .80), (.93, .89, .78), (.82, .83, .84)]
BRICK = [(1., .95, .9), (.92, .85, .8), (1.05, 1., .95)]
ACCENT = [(.78, .60, .50), (.62, .68, .72)]
SUBURBS = {"nantes_nord", "saint_denis", "merignac", "marseille_nord", "lyon_est"}
PARAPET = {"paris", "lyon"} # quais bordés d'un parapet de pierre ; ailleurs, quais ouverts
BED = -9.0
WATER = {"paris": -5.0, "lyon": -5.0, "nantes": -4.0, "bordeaux": -4.0} # niveau de l'eau ; ailleurs -1.2 (port, étangs)
DECK = -1.1 # dessous des tabliers de pont
WIDTH = {"1": 14., "2": 11., "3": 9., "4": 7., "5": 5., "6": 4.} # chaussée par défaut selon l'importance


# --- Variant binaire Godot -------------------------------------------------------------------------
def gd(v) -> bytes:
    if isinstance(v, (int, np.integer)):
        return struct.pack("<Iq", 2 | 1 << 16, int(v))
    if isinstance(v, (float, np.floating)):
        return struct.pack("<Id", 3 | 1 << 16, float(v))
    if isinstance(v, str):
        b = v.encode()
        return struct.pack("<II", 4, len(b)) + b + b"\0" * (-len(b) % 4)
    if isinstance(v, dict):
        return struct.pack("<II", 27, len(v)) + b"".join(gd(k) + gd(x) for k, x in v.items())
    if isinstance(v, (list, tuple)):
        return struct.pack("<II", 28, len(v)) + b"".join(map(gd, v))
    if v.dtype.kind == "u":
        return struct.pack("<II", 29, v.size) + v.tobytes() + b"\0" * (-v.size % 4)
    if v.dtype.kind == "i":
        return struct.pack("<II", 30, v.size) + v.astype("<i4").tobytes()
    kind = {2: 35, 3: 36}[v.shape[1]] if v.ndim == 2 else 32 # Vector2, Vector3 ou flottants
    return struct.pack("<II", kind, len(v)) + v.astype("<f4").tobytes()


def q(a) -> np.ndarray:
    return np.round(np.asarray(a, dtype=float) * 64.0) / 64.0 # 1,5 cm : se compresse deux fois mieux


# --- Lecture -----------------------------------------------------------------------------------------
class City:
    def __init__(self, cache: pathlib.Path, name: str):
        self.name, self.cache = name, cache / name
        x0, y0, x1, y1 = AREAS[name]
        self.x0, self.y1, self.w, self.h = x0, y1, float(x1 - x0), float(y1 - y0)
        self.frame = box(0, 0, self.w, self.h)
        self.rng = random.Random(name)
        self.chunks: dict = {}
        self.lights: list = []
        self.party: list = [] # murs mitoyens portant des souches : x, z, lacet, immeuble

    def layer(self, name: str) -> list:
        out = []
        for f in json.loads(gzip.decompress((self.cache / f"{name}.json.gz").read_bytes())):
            if f["g"] is not None:
                g = shapely.force_2d(shapely.geometry.shape(f["g"]))
                out.append((shapely.transform(g, lambda c: np.column_stack([c[:, 0] - self.x0, self.y1 - c[:, 1]])), f["p"]))
        return out

    def chunk(self, x: float, z: float) -> dict:
        k = (int(min(max(x, 0), self.w - 1) // CHUNK), int(min(max(z, 0), self.h - 1) // CHUNK))
        return self.chunks.setdefault(k, {"walls": [], "roofs": {}, "ground": {}, "props": {}})

    def prop(self, kind: str, x: float, z: float, yaw: float = 0.0, scale: float = 1.0, y: float = KERB) -> None:
        if 0 < x < self.w and 0 < z < self.h:
            self.chunk(x, z)["props"].setdefault(kind, []).append((x, y, z, yaw, scale))


def polys(g) -> list:
    if g.is_empty:
        return []
    if g.geom_type == "Polygon":
        return [g]
    return [p for s in g.geoms for p in polys(s)] if hasattr(g, "geoms") else []


def lines(g) -> list:
    if g.is_empty:
        return []
    if g.geom_type in ("LineString", "LinearRing"):
        return [g]
    return [l for s in g.geoms for l in lines(s)] if hasattr(g, "geoms") else []


def union(gs) -> object:
    gs = list(gs)
    return unary_union(gs) if gs else Polygon()


class Near:
    """Y a-t-il quelque chose à moins de d mètres ? Index spatial : la distance à toute la ville serait trop lente."""
    def __init__(self, gs: list):
        self.tree = STRtree(gs)

    def __call__(self, p, d: float) -> bool:
        return len(self.tree.query(p, predicate="dwithin", distance=d)) > 0


def above(p: dict) -> bool:
    return not p.get("position_par_rapport_au_sol", "0").startswith("-")


# --- Bâtiments -----------------------------------------------------------------------------------------
def classify(c: City, g, p: dict, h: float) -> tuple:
    """(style, matière, couleur, toit, pente) d'après l'année, l'usage, la hauteur et le toit réels."""
    r = random.Random(int(g.centroid.x * 7 + g.centroid.y * 131))
    year = int((p.get("date_d_apparition") or "0")[:4])
    use, nature, code = p.get("usage_1", ""), p.get("nature", ""), (p.get("materiaux_de_la_toiture") or "")[:1]
    area, suburb = g.area, c.name in SUBURBS
    wall, colors = OLD[c.name]
    pick = lambda l: tuple(np.clip(np.array(r.choice(l)) * r.uniform(.94, 1.05), 0, 1.2))
    default = {"nantes": "ardoise", "nantes_nord": "ardoise", "paris": "zinc"}.get(c.name, "tuile")
    pitch = {"ardoise": .85, "zinc": .5, "tuile": .45, "gravier": 0.}
    roof = {"1": "tuile", "2": "ardoise", "3": "zinc", "4": "gravier"}.get(code, "")
    if nature in ("Eglise", "Chapelle", "Monument", "Château", "Tour, donjon", "Arc de triomphe", "Fort, blockhaus, casemate", "Arène ou théâtre antique"):
        roof = roof or ("ardoise" if c.name in ("nantes", "paris") else "tuile")
        return "monument", "pierre", pick([(.86, .82, .74), (.80, .76, .68)]), roof, .9 if nature in ("Eglise", "Chapelle") and roof != "gravier" else pitch[roof]
    if use in ("Industriel", "Sportif", "Agricole") or nature.startswith("Industriel") or (area > 1500 and h < 12 and year > 1950):
        wall = r.choice(["bardage", "bardage", "beton", "brique"]) if year == 0 or year > 1945 else "brique"
        return "hall", wall, pick(BRICK if wall == "brique" else [(.75, .77, .78), (.62, .66, .70), (.85, .84, .80), (.50, .55, .60)]), "gravier", 0.
    if h > 32 and (use == "Commercial et services" or area > 900) and (year == 0 or year > 1960) and not suburb:
        return "bureaux", "beton", pick([(.42, .48, .54), (.30, .34, .38), (.60, .62, .62)]), "gravier", 0.
    if year == 0: # année inconnue : déduite du toit et de la hauteur
        year = 1900 if not suburb and (code in ("1", "2", "3") or h > 7) else 1965 if h > 14 else 1970
    if h < 9.5 and area < 320 and (suburb or year > 1945):
        roof = default if roof in ("", "zinc") else roof
        if year < 1940 and r.random() < .35:
            brick = c.name == "saint_denis"
            return "pavillon", "brique" if brick else "pierre", pick(BRICK if brick else colors), roof, pitch[roof]
        return "pavillon", "crepi", pick(RENDER + colors[:2]), roof, pitch[roof]
    if year < 1915:
        if c.name == "paris":
            return ("haussmann" if h > 13.5 else "faubourg"), ("pierre" if h > 13.5 or r.random() < .3 else "enduit"), pick(colors), roof or "zinc", (1.9 if h > 13.5 else .5) if roof != "gravier" else 0.
        roof = roof or default
        if r.random() < .12:
            return "faubourg", "enduit", pick(colors), roof, pitch[roof]
        style = "haussmann" if h > 17 and area > 220 and r.random() < .55 else "ancien"
        return style, wall if r.random() < .85 else "enduit", pick(colors), roof, pitch[roof]
    if year < 1948:
        roof = roof or default
        brick = r.random() < (.7 if c.name in ("paris", "saint_denis") else .15)
        return "faubourg", "brique" if brick else "enduit", pick(BRICK if brick else colors), roof, pitch[roof]
    roof = roof if roof in ("tuile", "ardoise") else "gravier"
    if year < 1982 and h > 10:
        return "cite", r.choice(["beton", "crepi", "crepi"]), pick(RENDER), "gravier", 0.
    if h > 8 or area > 500:
        wall = r.choice(["crepi", "crepi", "bardage", "brique"])
        return "recent", wall, pick(BRICK if wall == "brique" else RENDER + ACCENT), roof, pitch[roof]
    return "pavillon", "crepi", pick(RENDER), roof, pitch[roof]


def buildings(c: City, holes) -> tuple:
    geoms, info = [], []
    for g, p in c.layer("batiment"):
        for b in polys(shapely.make_valid(g.simplify(.3))):
            b = Polygon(b.exterior, [r for r in b.interiors if Polygon(r).area > 6])
            m = b.centroid
            if b.area < (25 if p.get("construction_legere") else 14) or not c.frame.contains(m) or holes.contains(m):
                continue
            h = max(2.6, float(p.get("hauteur") or (p.get("nombre_d_etages") or 1) * 3.0))
            style, wall, color, roof, slope = classify(c, b, p, h)
            gh, fh = FLOOR[style]
            if style not in ("monument", "hall"): # recalée sur un nombre entier d'étages
                h = gh + max(1 if gh < 1 else 0, round((h - gh - (1.2 if slope else 0.)) / fh)) * fh + .35
            b = shapely.set_precision(b, 0.02)
            if b.geom_type == "Polygon" and not b.is_empty:
                geoms.append(b)
                info.append({"h": round(h, 2), "style": style, "wall": wall, "color": color, "roof": roof, "slope": slope, "use": p.get("usage_1", "")})
    return geoms, info


def walls(c: City, geoms: list, info: list, roads: Near) -> None:
    """Un mur par arête : les parties mitoyennes disparaissent, ou ne gardent que ce qui dépasse du voisin."""
    a, b, own = [], [], []
    for i, g in enumerate(geoms):
        g = shapely.orient_polygons(g) # extérieur anti-horaire : la normale sortante est à droite du parcours
        for ring in [g.exterior, *g.interiors]:
            xy = np.asarray(ring.coords)
            keep = np.hypot(*(xy[1:] - xy[:-1]).T) > .05
            a.append(xy[:-1][keep]); b.append(xy[1:][keep]); own.append(np.full(int(keep.sum()), i))
    a, b, own = np.concatenate(a), np.concatenate(b), np.concatenate(own)
    d = b - a
    length = np.hypot(d[:, 0], d[:, 1])
    d /= length[:, None]
    n = np.column_stack([d[:, 1], -d[:, 0]])
    probe = shapely.linestrings(np.stack([a + n * .35 + d * .02, b + n * .35 - d * .02], axis=1))
    e, j = STRtree(geoms).query(probe, predicate="intersects")
    e, j = e[own[e] != j], j[own[e] != j]
    parts, idx = shapely.get_parts(shapely.intersection(probe[e], np.array(geoms, dtype=object)[j]), return_index=True)
    flat = shapely.get_type_id(parts) == 1
    parts, idx = parts[flat], idx[flat]
    ee = e[idx]
    t0 = np.einsum("ij,ij->i", shapely.get_coordinates(shapely.get_point(parts, 0)) - a[ee], d[ee])
    t1 = np.einsum("ij,ij->i", shapely.get_coordinates(shapely.get_point(parts, -1)) - a[ee], d[ee])
    hs = np.array([i["h"] for i in info])
    spans: dict = {}
    for k, lo, hi, hh in zip(ee, np.minimum(t0, t1), np.maximum(t0, t1), hs[j[idx]]):
        if hi - lo > .15:
            spans.setdefault(int(k), []).append((lo, hi, hh))
    street = np.zeros(len(a), dtype=bool)
    street[roads.tree.query(shapely.points((a + b) * .5 + n * 5.0), predicate="dwithin", distance=5.0)[0]] = True
    mid = (a + b) * .5
    view = shapely.linestrings(np.stack([mid + n * .6, mid + n * 14.0], axis=1)) # façade dégagée (place, parc, quai) : aussi soignée que sur rue
    clear = np.ones(len(a), dtype=bool)
    clear[STRtree(geoms).query(view, predicate="intersects")[0]] = False
    street |= clear
    for k, lo, hi, hh, other in zip(ee, np.minimum(t0, t1), np.maximum(t0, t1), hs[j[idx]], j[idx]): # souches de cheminées sur les murs mitoyens
        i = int(own[k])
        if hi - lo > 6 and i < other and abs(hh - hs[i]) < 4 and all(info[x]["style"] in ("haussmann", "faubourg", "ancien") for x in (i, int(other))):
            c.party.append((*(a[k] + d[k] * (lo + hi) * .5), math.atan2(-d[k][1], d[k][0]), int(other) if hh > hs[i] else i))
    shop, seed = [], []
    for i, f in enumerate(info):
        r = random.Random(i * 7919 + 13)
        old = f["style"] in ("haussmann", "faubourg", "ancien")
        odds = (.75 if f["use"] == "Commercial et services" else .2 if c.name in SUBURBS else .4) if old else .25 if f["style"] == "recent" else 0.
        shop.append(r.random() < odds)
        seed.append(r.uniform(.02, .98))
    for k in range(len(a)):
        i = int(own[k]); f = info[i]
        cuts, end = spans.get(k, []), float(length[k])
        marks = sorted({0.0, end, *(min(max(v, 0.), end) for s in cuts for v in s[:2])})
        pieces: list = []
        for lo, hi in zip(marks, marks[1:]):
            if hi - lo < .12:
                continue
            m = (lo + hi) * .5
            base = max([hh for s0, s1, hh in cuts if s0 <= m <= s1], default=0.)
            if pieces and abs(pieces[-1][2] - base) < .3 and abs(pieces[-1][1] - lo) < .2:
                pieces[-1][1] = hi
            else:
                pieces.append([lo, hi, base])
        front = bool(street[k])
        for lo, hi, base in pieces:
            if base > f["h"] - .25:
                continue
            p, r = q(a[k] + d[k] * lo), q(a[k] + d[k] * hi)
            flags = (1 if base > 0 or hi - lo < 1.6 else 0) | (2 if shop[i] and front else 0) | (4 if front else 0) # 1 aveugle, 2 boutique, 4 sur rue
            red, green, blue = (round(v * 100) for v in f["color"])
            c.chunk(*((p + r) * .5))["walls"].append((*p, *r, base + KERB, f["h"] + KERB, STYLES.index(f["style"]) * 16 + WALLS.index(f["wall"]), flags, red + green * 256 + blue * 65536, round(seed[i], 3)))


def triangulate(g) -> np.ndarray:
    """(n, 3, 2) : triangles de Delaunay contraints, horaires vus du ciel."""
    ps = [p for p in polys(g) if p.area > .02]
    t = shapely.get_parts(shapely.constrained_delaunay_triangles(np.array(ps, dtype=object))) if ps else []
    if len(t) == 0:
        return np.zeros((0, 3, 2))
    xy = shapely.get_coordinates(shapely.get_exterior_ring(t)).reshape(-1, 4, 2)[:, :3].copy()
    u, v = xy[:, 1] - xy[:, 0], xy[:, 2] - xy[:, 0]
    area = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    xy[area < 0] = xy[area < 0][:, ::-1]
    return xy[np.abs(area) > 1e-3]


def minus(a, b):
    """a - b ; certains contours presque dégénérés demandent d'être nettoyés d'abord."""
    for grid in (.01, .02, .05):
        try:
            return shapely.difference(a, b, grid_size=grid)
        except shapely.GEOSException:
            a, b = (shapely.make_valid(shapely.set_precision(g.buffer(0), grid)) for g in (a, b))
    return a


def roofs(c: City, geoms: list, info: list) -> None:
    """Les maisons mitoyennes de même hauteur partagent leur toit : le faîtage court le long de la rue."""
    groups: dict = {}
    party: dict = {}
    for x, z, yaw, i in c.party:
        party.setdefault(i, []).append((x, z, yaw))
    for i, f in enumerate(info):
        groups.setdefault((f["h"], f["roof"], f["slope"]), []).append(i)
    for (h, roof, slope), ids in groups.items():
        h += KERB
        merged = union(geoms[i].buffer(.06, join_style="mitre") for i in ids).buffer(-.05, join_style="mitre")
        for p in polys(merged):
            p = p.simplify(.35)
            if p.geom_type != "Polygon" or p.area < 6:
                continue
            rise = lambda x: np.zeros_like(x)
            edge = p.boundary
            tris, zs = [], []
            if slope <= 0:
                tris.append(triangulate(p)); zs.append(np.full(tris[0].shape[:2], h))
            else:
                eave = p.buffer(.35, join_style="mitre")
                edge = eave.boundary
                lo, hi = 0., 16. # demi-largeur du bâtiment, par dichotomie
                for _ in range(9):
                    mid = (hi + lo) * .5
                    lo, hi = (lo, mid) if eave.buffer(-mid, join_style="mitre").is_empty else (mid, hi)
                # Mansarde : brisis raide de 1,5 m puis terrasson presque plat
                rise = (lambda x: np.where(x < 1.5, x * 1.9, 2.85 + (x - 1.5) * .22)) if slope > 1.5 else (lambda x: x * slope)
                outer = eave
                for s in [v for v in sorted({1.5 if slope > 1.5 else lo * .5, lo * .96}) if v < lo] + [None]:
                    inner = eave.buffer(-s, join_style="mitre") if s else Polygon()
                    t = triangulate(minus(outer, inner))
                    dist = shapely.distance(shapely.points(t.reshape(-1, 2)), edge).reshape(t.shape[:2])
                    tris.append(t); zs.append(h - .12 + rise(dist))
                    outer = inner
            t, y = np.concatenate(tris), np.concatenate(zs)
            if not len(t):
                continue
            m = p.representative_point()
            c.chunk(m.x, m.y)["roofs"].setdefault(roof, []).append(np.stack([t[..., 0], y, t[..., 1]], axis=-1))
            r = random.Random(int(p.area * 97))
            stacks = [v for i in ids for v in party.get(i, []) if p.contains(Point(v[:2]))]
            for x, z, yaw in stacks:
                c.prop("souche_mur", x, z, yaw, 1., h + (float(rise(np.array(Point(x, z).distance(edge)))) if slope > 0 else 0.))
            x0, z0, x1, z1 = p.bounds
            inside = p.buffer(-1.6)
            for _ in range(min(int(p.area / (110 if slope > 0 else 260)) + 1, 30)): # souches de cheminée, climatiseurs, antennes
                pt = Point(r.uniform(x0, x1), r.uniform(z0, z1))
                if inside.contains(pt):
                    top = h + (float(rise(np.array(pt.distance(edge)))) - .5 if slope > 0 else 0.)
                    kind = ("souche" if not stacks and r.random() < .8 else "antenne") if slope > 0 else ("clim" if r.random() < .75 else "antenne")
                    c.prop(kind, pt.x, pt.y, r.choice([0., math.pi / 2]), 1., top)


# --- Sol ---------------------------------------------------------------------------------------------
def cells(c: City, g, i0: int = 0, j0: int = 0, i1: int = 0, j1: int = 0) -> list:
    """[(i, j, morceau)] : découpe par moitiés successives, bien plus vite que carré par carré."""
    i1, j1 = i1 or math.ceil(c.w / CHUNK), j1 or math.ceil(c.h / CHUNK)
    g = MultiPolygon(polys(g)) # les découpes laissent parfois des lignes
    if g.is_empty:
        return []
    if i1 - i0 == 1 and j1 - j0 == 1:
        return [(i0, j0, g)]
    out = []
    im, jm = (i0 + i1) // 2, (j0 + j1) // 2
    halves = [(i0, j0, im, j1), (im, j0, i1, j1)] if i1 - i0 >= j1 - j0 else [(i0, j0, i1, jm), (i0, jm, i1, j1)]
    for k in halves:
        out += cells(c, shapely.intersection(g, box(k[0] * CHUNK, k[1] * CHUNK, min(k[2] * CHUNK, c.w), min(k[3] * CHUNK, c.h)), grid_size=.01), *k)
    return out


def add_ground(c: City, kind: str, g, y: float, down: bool = False) -> None:
    for i, j, part in cells(c, g):
        t = triangulate(part)
        if len(t):
            t = t[:, ::-1] if down else t
            c.chunk(i * CHUNK + 1, j * CHUNK + 1)["ground"].setdefault(kind, []).append(np.stack([t[..., 0], np.full(t.shape[:2], y), t[..., 1]], axis=-1))


def add_quad(c: City, kind: str, x: float, z: float, dx: float, dz: float, along: float, across: float, y: float = .012) -> None:
    """Rectangle peint au sol, centré en (x, z), orienté selon (dx, dz)."""
    u, v = np.array([dx, dz]) * along / 2, np.array([-dz, dx]) * across / 2
    p = [np.array([x, z]) + s * u + t * v for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    q3 = [(a[0], y, a[1]) for a in p]
    c.chunk(x, z)["ground"].setdefault(kind, []).append(np.array([[q3[0], q3[1], q3[2]], [q3[0], q3[2], q3[3]]]))


def add_faces(c: City, kind: str, g, y0: float, y1: float, outward: bool, only=None) -> None:
    """Faces verticales le long du contour : bordures de trottoir, murs de quai, parapets."""
    for p in polys(g):
        p = shapely.orient_polygons(p)
        for ring in [p.exterior, *p.interiors]:
            xy = np.asarray(ring.coords)
            for u, v in zip(xy[:-1], xy[1:]):
                m = (u + v) * .5
                if not (.3 < m[0] < c.w - .3 and .3 < m[1] < c.h - .3):
                    continue
                if only is not None and not only(m):
                    continue
                if not outward:
                    u, v = v, u
                quad = [[(u[0], y0, u[1]), (v[0], y1, v[1]), (u[0], y1, u[1])], [(u[0], y0, u[1]), (v[0], y0, v[1]), (v[0], y1, v[1])]]
                c.chunk(*m)["ground"].setdefault(kind, []).append(np.array(quad))


def sea(c: City, bld) -> list:
    """La BD TOPO n'a pas de polygone de mer : on découpe la zone par le trait de côte, l'eau est ce qui n'est pas bâti."""
    if c.name not in ("marseille", "marseille_nord"):
        return []
    frame = box(-50, -50, c.w + 50, c.h + 50)
    cells = polygonize(union([frame.boundary] + [g.intersection(frame) for g, _ in c.layer("limite_terre_mer")]))
    return [p for p in cells if p.area > 400 and bld.intersection(p).area / p.area < .012]


def ways(c: City) -> tuple:
    drive, walk = [], []
    for g, p in c.layer("troncon_de_route"):
        if p.get("fictif") or not above(p) or p["nature"] == "Bac ou liaison maritime":
            continue
        for l in lines(g.intersection(c.frame)):
            l = l.simplify(.25)
            if l.length < 1:
                continue
            if p["nature"] in ("Sentier", "Escalier", "Chemin") or p.get("acces_vehicule_leger") == "Physiquement impossible":
                walk.append(l)
                continue
            imp = p.get("importance", "6")
            one = {"Sens direct": 1, "Sens inverse": -1}.get(p.get("sens_de_circulation"), 0)
            w = max(float(p.get("largeur_de_chaussee") or 0) or WIDTH.get(imp, 5.), 3.6)
            if imp in "2345":
                w += 2.0 if one else 1.0 # file de stationnement
            room = w - (3.0 if one else 6.0) # ce qui reste une fois les voies dégagées : stationnement à gauche, puis à droite
            left, right = (l.length > 26 and imp in "345" and room >= m for m in (1.6, 3.6))
            free, shift = w - 2.1 * (left + right), 1.05 * (left - right)
            lane = min(free / (1 if one else 2), 3.6)
            drive.append({"line": l, "w": w, "one": one, "imp": int(imp), "left": left, "right": right, "shift": shift, "free": free, "fwd": shift + (free - lane) / 2, "back": -shift + (free - lane) / 2, "name": p.get("nom_voie_ban_gauche") or p.get("cpx_numero") or "", "nature": p["nature"]})
    return drive, walk


def network(drive: list) -> tuple:
    """Graphe des rues, réduit à sa plus grande partie où chaque carrefour mène à tous les autres."""
    nodes: dict = {}
    points, edges = [], []
    def node(p) -> int:
        k = (round(p[0], 1), round(p[1], 1))
        if k not in nodes:
            nodes[k] = len(points); points.append(p)
        return nodes[k]
    fwd: dict = {}
    back: dict = {}
    for r in drive:
        xy = [tuple(v) for v in r["line"].coords]
        if r["one"] < 0:
            xy.reverse()
        a, b = node(xy[0]), node(xy[-1])
        edges.append((a, b, xy, r))
        for u, v in [(a, b)] + ([(b, a)] if r["one"] == 0 else []):
            fwd.setdefault(u, []).append(v); back.setdefault(v, []).append(u)
    def reach(start: int, adj: dict) -> set:
        seen, todo = {start}, [start]
        while todo:
            for n in adj.get(todo.pop(), []):
                if n not in seen:
                    seen.add(n); todo.append(n)
        return seen
    best: set = set()
    for start in sorted(fwd, key=lambda n: -len(fwd[n]))[:12]:
        if start not in best:
            best = max(best, reach(start, fwd) & reach(start, back), key=len)
    kept = [e for e in edges if e[0] in best and e[1] in best and e[0] != e[1]]
    remap = {n: k for k, n in enumerate(sorted({n for e in kept for n in e[:2]}))}
    return [points[n] for n in remap], [(remap[a], remap[b], xy, r) for a, b, xy, r in kept]


def dress(c: City, points: list, edges: list, road, walkway, near_bld: Near, near_road: Near, water, clear) -> None:
    """Le long des vraies bordures : lampadaires, arbres, voitures garées. Aux carrefours : passages piétons, feux. Sur l'axe : marquages."""
    r = c.rng
    for g in (road, walkway, water, clear):
        shapely.prepare(g)
    free = lambda p, m: walkway.contains(p) and not near_bld(p, m) and not near_road(p, .25) and not clear.contains(p)
    around: dict = {}
    for k, (a, b, xy, e) in enumerate(edges):
        e["end"] = {}
        for n, end in ((a, 0), (b, 1)):
            l = LineString(xy)
            q0 = l.interpolate(min(8., l.length) if end == 0 else max(l.length - 8., 0.))
            dx, dz = points[n][0] - q0.x, points[n][1] - q0.y
            m = math.hypot(dx, dz) or 1.
            e["end"][n] = (dx / m, dz / m) # sens d'arrivée au carrefour
            around.setdefault(n, []).append(e)
    # Carrefours : rayon dégagé, présence d'une rue vraiment transversale, feux sur les grands axes
    cross = lambda u, v: abs(u[0] * v[1] - u[1] * v[0]) > .55
    c.radius = np.full(len(points), 3.0)
    crossing, lit = set(), []
    for n, es in around.items():
        c.radius[n] = max(e["w"] for e in es) / 2 + 1.2
        if len(es) >= 3 and any(cross(es[0]["end"][n], e["end"][n]) for e in es[1:]) and not any(e["nature"] in ("Rond-point", "Type autoroutier", "Bretelle") for e in es):
            if sum(e["imp"] <= 5 for e in es) >= 2:
                crossing.add(n)
            x, z = points[n]
            if sum(e["imp"] <= 4 for e in es) >= 2 and all((x - u) ** 2 + (z - v) ** 2 > 900 for _, u, v in lit) and not clear.contains(Point(x, z)):
                lit.append((n, x, z))
    c.lights = [n for n, _, _ in lit]
    has_light = set(c.lights)
    for a, b, xy, e in edges:
        l = LineString(xy)
        if l.length < 14:
            continue
        half, big = e["w"] / 2, e["nature"] == "Type autoroutier"
        def at(s: float, off: float = 0.): # off > 0 : à droite du sens de la rue
            p, p2 = l.interpolate(max(s - .3, 0.)), l.interpolate(min(s + .3, l.length))
            m = math.hypot(p2.x - p.x, p2.y - p.y) or 1.
            dx, dz = (p2.x - p.x) / m, (p2.y - p.y) / m
            return (p.x + p2.x) / 2 - dz * off, (p.y + p2.y) / 2 + dx * off, dx, dz
        ra, rb = c.radius[a], c.radius[b]
        for n, rad, rev in ((a, ra, True), (b, rb, False)): # passages piétons, lignes d'arrêt, feux
            if l.length < rad + 12 or big or n not in crossing:
                continue
            s = rad + 2.2 if rev else l.length - rad - 2.2
            x, z, dx, dz = at(s)
            if road.contains(Point(x, z).buffer(min(half, 2.) * .8)):
                for k in range(int(e["w"])):
                    off = k + .5 - int(e["w"]) / 2
                    px, pz, dx, dz = at(s, off)
                    if road.contains(Point(px, pz)):
                        add_quad(c, "marquage", px, pz, dx, dz, 3.0, .5)
            if n in has_light and e["one"] == 0 or (n in has_light and not rev):
                s2 = rad + 4.6 if rev else l.length - rad - 4.6
                off = (e["back"] if rev else e["fwd"]) * (-1 if rev else 1)
                px, pz, dx, dz = at(s2, off)
                add_quad(c, "marquage", px, pz, dx, dz, .4, min(e["free"], 3.4))
                px, pz, dx, dz = at(s2, (half + .55) * (-1 if rev else 1))
                fx, fz = (dx, dz) if rev else (-dx, -dz) # vers les voitures qui arrivent
                if walkway.contains(Point(px, pz)):
                    c.prop("feu", px, pz, math.atan2(fx, fz), 0. if abs(dx) > abs(dz) else 1.)
        lanes = [e["shift"]] if e["one"] == 0 and e["free"] >= 5.5 else []
        if e["free"] >= 6.6 and e["one"]:
            lanes = [e["shift"] - e["free"] / 2 + e["free"] * k / int(e["free"] / 3.2) for k in range(1, int(e["free"] / 3.2))]
        if e["imp"] <= 4 and lanes:
            s = ra + 6.
            while s < l.length - rb - 6.:
                for off in lanes:
                    x, z, dx, dz = at(s, off)
                    if road.contains(Point(x, z)):
                        add_quad(c, "marquage", x, z, dx, dz, 3.0, .13)
                s += 7.5
        if big:
            continue
        trees = e["imp"] <= 4 and r.random() < (.75 if e["w"] >= 9 else .25)
        for side, park in ((-1, e["left"]), (1, e["right"])):
            s, k = 7.0 + r.uniform(0, 3), 0
            while s < l.length - 7:
                x, z, dx, dz = at(s, side * (half + .6))
                face = math.atan2(dz * side, -dx * side) # regarde la chaussée
                kerb = Point(x, z)
                if k % 4 == 0 and (side == 1 or e["w"] > 10):
                    if free(kerb, .5):
                        c.prop("lampadaire", x, z, face)
                elif trees and k % 2 == 1:
                    tx, tz, _, _ = at(s, side * (half + .8))
                    if free(Point(tx, tz), 2.6):
                        c.prop("arbre", tx, tz, r.uniform(0, 6.28), r.uniform(.8, 1.2))
                elif r.random() < .34 and free(kerb, .9):
                    kinds = ["poubelle", "potelet", "potelet", "potelet", "banc", "boite_lettres", "horodateur", "armoire", "scooter"]
                    if e["imp"] <= 4:
                        kinds += ["abribus"] + (["morris"] if c.name == "paris" else [])
                    c.prop(r.choice(kinds), x, z, face)
                if park and r.random() < .74 and ra + 8 < s < l.length - rb - 8:
                    x, z, dx, dz = at(s, side * (half - 1.08))
                    if road.contains(Point(x, z).buffer(.8)) and not water.contains(Point(x, z)):
                        c.prop("voiture", x, z, math.atan2(dx, dz) + (math.pi if r.random() < .3 else 0.) + r.uniform(-.03, .03), 1., 0.)
                s += 6.2
                k += 1


def parkings(c: City, area) -> None:
    """Places de 2,5 × 5 m en rangées dos à dos, orientées comme le parking."""
    r = c.rng
    for p in polys(area):
        rect = p.minimum_rotated_rectangle
        if p.area < 250 or rect.geom_type != "Polygon":
            continue
        shapely.prepare(p)
        xy = np.asarray(rect.exterior.coords)
        u, v = xy[1] - xy[0], xy[2] - xy[1]
        o = xy[0]
        if np.hypot(*u) < np.hypot(*v):
            o, u, v = xy[1], v, -u
        lu, lv = np.hypot(*u), np.hypot(*v)
        u, v = u / lu, v / lv
        y = 3.2
        row = 0
        while y < lv - 2:
            for k in range(int(lu / 2.5)):
                m = o + u * (k * 2.5 + 1.25) + v * y
                if p.contains(Point(m).buffer(2.4)):
                    line = m + u * 1.25
                    add_quad(c, "marquage", line[0], line[1], v[0], v[1], 4.8, .1, KERB + .012)
                    if r.random() < .5:
                        c.prop("voiture", m[0], m[1], math.atan2(v[0], v[1]) + (math.pi if r.random() < .5 else 0.) + r.uniform(-.04, .04), 1., KERB)
            y += 5.0 if row % 2 else 11.0
            row += 1


def sports(c: City) -> list:
    """Sols et lignes des vrais terrains : [(nature de sol, emprise)]."""
    out = []
    for g, p in c.layer("terrain_de_sport"):
        rect = g.minimum_rotated_rectangle
        if rect.geom_type != "Polygon" or not c.frame.contains(rect) or g.area < 120:
            continue
        kind = {"Terrain de tennis": "tennis", "Petit terrain multi-sports": "stade", "Piste de sport": "tennis", "Grand terrain de sport": "herbe"}.get(p["nature"])
        if kind is None:
            continue
        out.append((kind, g.buffer(0)))
        if p["nature"] == "Piste de sport":
            continue
        xy = np.asarray(rect.exterior.coords)
        m, u, v = xy[:4].mean(axis=0), xy[1] - xy[0], xy[2] - xy[1]
        if np.hypot(*u) < np.hypot(*v):
            u, v = v, u
        lu, lv = np.hypot(*u) - 1.6, np.hypot(*v) - 1.6
        u, v = u / np.hypot(*u), v / np.hypot(*v)
        for a, b, along, across in ((0, 1, lu, .1), (0, -1, lu, .1), (1, 0, .1, lv), (-1, 0, .1, lv), (0, 0, .1, lv)):
            q0 = m + u * a * lu / 2 + v * b * lv / 2
            add_quad(c, "marquage", q0[0], q0[1], u[0], u[1], along, across, KERB + .012)
        for s in (-1, 1): # buts
            q0 = m + u * s * (lu / 2)
            if kind != "tennis":
                c.prop("but", q0[0], q0[1], math.atan2(-u[0] * s, -u[1] * s), 1.)
    return out


def gardens(c: City, lawn, edge, geoms: list, info: list, near_bld: Near, foot) -> None:
    """Clôtures des pavillons sur rue : haies, murets, grilles, coupés par les portails."""
    r = c.rng
    houses = [g for g, f in zip(geoms, info) if f["style"] == "pavillon" and g.area > 45]
    if not houses:
        return
    near = Near(houses)
    for g in (lawn, foot):
        shapely.prepare(g)
    for l in lines(edge):
        s, left, kind, step = 1., 0., "", 1.5
        while s < l.length - 1:
            if left <= 0.:
                kind = "" if kind else r.choice(["haie", "haie", "haie", "muret", "muret", "grillage"]) # une ouverture entre deux clôtures
                left = 3.6 if not kind else r.uniform(9., 17.)
            p, p2 = l.interpolate(s), l.interpolate(s + .5)
            if kind and near(p, 16.) and not near_bld(p, .8) and not foot.contains(p) and lawn.contains(p.buffer(.9)) is False and lawn.intersects(p.buffer(.9)):
                c.prop(kind, p.x, p.y, math.atan2(-(p2.y - p.y), p2.x - p.x))
            s += step
            left -= step


def plant(c: City, ground, near_bld: Near, foot) -> None:
    """Alignements d'arbres réels (« haies ») et bois."""
    r = c.rng
    shapely.prepare(ground); shapely.prepare(foot)
    for g, p in c.layer("zone_de_vegetation"):
        x0, z0, x1, z1 = g.bounds
        if p["nature"] == "Haie":
            rect = g.minimum_rotated_rectangle
            if rect.geom_type != "Polygon":
                continue
            xy = np.asarray(rect.exterior.coords)
            u, v = xy[1] - xy[0], xy[2] - xy[1]
            along, across, start = (u, v, xy[0]) if np.hypot(*u) > np.hypot(*v) else (v, -u, xy[1])
            n = max(int(np.hypot(*along) / 8.5), 1)
            spots = [Point(start + along * (k + .5) / n + across * .5) for k in range(n)]
            g = g.buffer(1.)
        else:
            spots = [Point(r.uniform(x0, x1), r.uniform(z0, z1)) for _ in range(min(int(g.envelope.area / 75), 2500))]
        for pt in spots:
            if g.contains(pt) and ground.contains(pt) and not foot.contains(pt) and not near_bld(pt, 1.8):
                c.prop("arbre", pt.x, pt.y, r.uniform(0, 6.28), r.uniform(.8, 1.3))


def site(lm: dict):
    """Emprise du monument : yaw Godot, positif dans le sens anti-horaire vu du ciel (z vers le sud)."""
    w, d = lm["size"]
    return affinity.translate(affinity.rotate(box(-w / 2, -d / 2, w / 2, d / 2), -lm["yaw"], origin=(0, 0)), *lm["pos"])


def paint(size: tuple, scale: float, g) -> "Image.Image":
    """Masque raster d'une géométrie, trous compris."""
    from PIL import Image, ImageDraw
    im = Image.new("L", size, 0)
    d = ImageDraw.Draw(im)
    for p in sorted(polys(g), key=lambda p: -p.area):
        d.polygon([(x * scale, z * scale) for x, z in p.exterior.coords], fill=255)
        for h in p.interiors:
            d.polygon([(x * scale, z * scale) for x, z in h.coords], fill=0)
    return im


def bake(cache: pathlib.Path, out: pathlib.Path, name: str) -> str:
    from PIL import Image
    c = City(cache, name)
    frame, level = c.frame, WATER.get(name, -1.2)
    marks = [{**lm, "pos": (lm["at"][0] - c.x0, c.y1 - lm["at"][1])} for lm in LANDMARKS.get(name, [])]
    clear = union(site(l) for l in marks if not l.get("keep")).intersection(frame)
    geoms, info = buildings(c, clear)
    bld, near_bld = union(geoms), Near(geoms)
    drive, walk = ways(c)
    # Eau, chaussées, tabliers de pont
    water = union([g for g, p in c.layer("surface_hydrographique") if above(p) and not p["nature"].endswith("orage")] + sea(c, bld)).intersection(frame)
    water = union(p for p in polys(water) if p.area > 60).simplify(.4).difference(clear).buffer(0)
    road = union(r["line"].buffer(r["w"] / 2, quad_segs=4) for r in drive)
    road = union([road] + [Polygon(h) for p in polys(road) for h in p.interiors if Polygon(h).area < 14]) # îlots minuscules
    road = road.difference(bld.buffer(1.3, quad_segs=2)).difference(clear).intersection(frame)
    road = union(p for p in polys(road.buffer(-.4).buffer(.4, quad_segs=3)) if p.area > 25).simplify(.12).buffer(0)
    deck = union([r["line"].buffer(r["w"] / 2 + 2.0, cap_style="flat") for r in drive] + [l.buffer(2.0, cap_style="flat") for l in walk]).intersection(water)
    deck = union(p for p in polys(deck.buffer(.5, join_style="mitre").intersection(water)) if p.area > 20)
    open_water = water.difference(deck)
    near_road = Near([p for _, _, g in cells(c, road) for p in polys(g)])
    # Tout ce qui n'est ni chaussée, ni bâti, ni eau : partagé entre trottoirs, places, pelouses, cours, voies ferrées
    ground = frame.difference(open_water).difference(road).difference(bld)
    foot = union(l.buffer(2.0, quad_segs=2) for l in walk)
    pitches = sports(c)
    green = union([g.buffer(0) for g, p in c.layer("zone_de_vegetation") if p["nature"] != "Haie"] + [g.buffer(0) for g, _ in c.layer("cimetiere")] + [g for k, g in pitches if k == "herbe"]
        + [g.buffer(0) for g, p in c.layer("zone_d_activite_ou_d_interet") if p.get("nature") in ("Parc", "Espace public", "Jardin", "Parc de loisirs", "Parc zoologique")])
    rails = union(l.buffer(1.9 * max(1, int(p.get("nombre_de_voies") or 1)), cap_style="flat") for g, p in c.layer("troncon_de_voie_ferree")
        if above(p) and p["nature"] in ("Voie ferrée principale", "Voie de service", "LGV") for l in lines(g)).intersection(ground)
    kerb = ground.intersection(road.buffer(.28, quad_segs=2)).difference(clear)
    rest = ground.difference(kerb).difference(clear)
    walkway = rest.intersection(union([road.buffer(4.0, quad_segs=2), deck])).difference(rails)
    rest = rest.difference(walkway).difference(rails)
    parts = {}
    for kind, area in (("stade", union(g for k, g in pitches if k == "stade")), ("tennis", union(g for k, g in pitches if k == "tennis")),
            ("parking", union(g.buffer(0) for g, p in c.layer("equipement_de_transport") if p["nature"] == "Parking" and g.area < 60000))):
        parts[kind] = rest.intersection(area)
        rest = rest.difference(area)
    lawn = rest.intersection(green).difference(foot)
    rest = rest.difference(lawn)
    paved = rest.intersection(foot.buffer(1.5))
    court = rest.difference(paved)
    if name in SUBURBS: # au pied des barres et autour des pavillons : pelouse
        near = bld.buffer(2.0, quad_segs=1)
        lawn, court = union([lawn, court.difference(near)]), court.intersection(near)
    add_ground(c, "route", road, 0.0)
    parts |= {"trottoir": walkway, "bordure": kerb, "place": union([clear.difference(open_water), paved]), "herbe": lawn, "cour": court, "ballast": rails}
    for kind, g in parts.items():
        add_ground(c, kind, g, KERB)
    parkings(c, parts["parking"])
    add_ground(c, "eau", water, level)
    add_faces(c, "bordure", road, 0.0, KERB, False, lambda m: not near_edge(c, m))
    # Quais : le mur s'arrête au niveau de la chaussée là où un pont débouche
    joint = deck.buffer(.6)
    shapely.prepare(joint)
    add_faces(c, "quai", water, BED, KERB, False, lambda m: not joint.contains(Point(m)))
    add_faces(c, "quai", water, BED, -.05, False, lambda m: joint.contains(Point(m)))
    # Ponts : dessous, rives, piles, garde-corps
    add_ground(c, "quai", deck, DECK, True)
    shore = water.buffer(-.05)
    shapely.prepare(shore)
    add_faces(c, "quai", deck, DECK, -.02, True, lambda m: shore.contains(Point(m)))
    if level < -2:
        for l, w in [(r["line"], r["w"]) for r in drive] + [(l, 3.) for l in walk]:
            for part in lines(l.intersection(water)):
                for k in range(1, int(part.length / 30.) + 1):
                    s = part.length * k / (int(part.length / 30.) + 1)
                    p, p2 = part.interpolate(s), part.interpolate(s + .5)
                    m = math.hypot(p2.x - p.x, p2.y - p.y) or 1.
                    d = np.array([(p2.x - p.x) / m, (p2.y - p.y) / m]) * 1.5
                    pier = LineString([(p.x - d[0], p.y - d[1]), (p.x + d[0], p.y + d[1])]).buffer(w / 2 + 1.2, cap_style="flat")
                    if water.contains(pier):
                        add_faces(c, "quai", pier, BED, DECK, True)
    rim = open_water.buffer(.4, join_style="mitre").intersection(frame).difference(open_water).difference(road)
    if name not in PARAPET: # garde-corps sur les ponts seulement
        rim = rim.intersection(deck.buffer(.01))
    rim = union(p for p in polys(rim) if p.area > .3)
    add_ground(c, "parapet", rim, KERB + .95)
    add_faces(c, "parapet", rim, KERB, KERB + .95, True)
    walls(c, geoms, info, near_road)
    roofs(c, geoms, info)
    points, edges = network(drive)
    dress(c, points, edges, road, union([walkway, kerb]), near_bld, near_road, open_water, clear)
    gardens(c, lawn, road.buffer(4.0, quad_segs=2).boundary.intersection(frame), geoms, info, near_bld, foot)
    plant(c, ground.difference(union([parts["parking"], *(g for _, g in pitches)])), near_bld, foot)
    # Cheminement des passants : à 1,5 m de la bordure, là où il reste de la place
    path = road.buffer(1.5, quad_segs=2).simplify(.3).boundary.difference(bld.buffer(.5, quad_segs=1)).difference(open_water).difference(clear).intersection(frame.buffer(-3))
    paths = [l for l in lines(linemerge(MultiLineString(lines(path)))) if l.length > 30]
    spots = [] # pieds d'immeubles où l'on discute
    shapely.prepare(ground)
    for g, f in zip(geoms, info):
        if f["style"] == "cite" and f["h"] > 12 and c.rng.random() < .5:
            pt = g.minimum_rotated_rectangle.buffer(3.2, join_style="mitre").exterior.interpolate(c.rng.random(), normalized=True)
            if ground.contains(pt) and not near_bld(pt, 1.2):
                spots.append((pt.x, pt.y))
    districts = {}
    for g, p in c.layer("zone_d_habitation"):
        n, m = p.get("toponyme"), g.centroid
        if n and p["nature"] in ("Quartier", "Lieu-dit habité", "Château") and frame.buffer(200).contains(m):
            districts[n[0].upper() + n[1:]] = (m.x, m.y)
    names: dict = {}
    flat, start, meta = [], [], []
    for a, b, xy, e in edges:
        start.append(len(flat)); flat += xy
        meta += [a, b, int(e["one"] != 0), names.setdefault(e["name"], len(names)), e["imp"], round(e["w"] * 100), round(e["fwd"] * 100), round(e["back"] * 100)]
    steps, first = [], []
    for l in paths:
        first.append(len(steps)); steps += list(l.coords)
    pts = lambda l: q(l) if len(l) else np.zeros((0, 2))
    # Masque à 4 m : 1 eau, 2 esplanade, 4 bâtiment ; carte du radar à 2 m
    small = (math.ceil(c.w / 4), math.ceil(c.h / 4))
    mask = sum((np.asarray(paint(small, .25, g)) > 0).astype(np.uint8) * bit for g, bit in ((open_water, 1), (clear, 2), (bld, 4)))
    size = (int(c.w / 2), int(c.h / 2))
    chart = Image.new("RGB", size, (56, 58, 57))
    main = union(r["line"].buffer(r["w"] / 2 + .5) for r in drive if r["imp"] <= 3)
    for g, col in ((lawn, (52, 72, 50)), (water, (40, 72, 104)), (bld, (84, 86, 86)), (clear, (112, 96, 74)), (road, (164, 166, 162)), (main.intersection(road), (222, 188, 112))):
        chart.paste(col, (0, 0), paint(size, .5, g))
    index = {"size": [c.w, c.h], "water_level": level, "buildings": len(geoms), "nodes": pts(points), "radius": np.round(c.radius, 2), "lights": np.array(c.lights, dtype=int), "names": list(names),
        "edge_points": pts(flat), "edge_start": np.array(start + [len(flat)]), "edge_meta": np.array(meta), "paths": pts(steps), "path_start": np.array(first + [len(steps)]), "spots": pts(spots),
        "district_names": list(districts), "district_points": pts(list(districts.values())), "mask_w": small[0], "mask": mask.reshape(-1),
        "landmarks": [{"type": l["type"], "x": float(l["pos"][0]), "z": float(l["pos"][1]), "yaw": float(l["yaw"]), "size": [float(v) for v in l["size"]],
            "scale": [float(v) for v in l.get("scale", (1, 1, 1))]} for l in marks], "chunks": []}
    blobs, offset, stats = [], 0, {"murs": 0, "triangles": 0, "objets": 0}
    for (i, j), ch in sorted(c.chunks.items()):
        data = {"walls": np.array(ch["walls"], dtype=float).reshape(-1), "roofs": {}, "ground": {}, "props": {}}
        stats["murs"] += len(ch["walls"])
        for part in ("roofs", "ground"):
            for kind, tris in ch[part].items():
                v, idx = np.unique(q(np.concatenate(tris).reshape(-1, 3)) if kind != "marquage" else np.concatenate(tris).reshape(-1, 3), axis=0, return_inverse=True)
                data[part][kind] = [v, idx.reshape(-1).astype(int)]
                stats["triangles"] += len(idx) // 3
        for kind, items in ch["props"].items():
            data["props"][kind] = np.round(np.array(items), 2).reshape(-1)
            stats["objets"] += len(items)
        plain = gd(data)
        blob = zlib.compress(plain, 9)
        index["chunks"].append([i, j, offset, len(blob), len(plain)])
        offset += len(blob); blobs.append(blob)
    plain = gd(index)
    head = zlib.compress(plain, 9)
    out.mkdir(parents=True, exist_ok=True)
    (out / f"{name}.bin").write_bytes(b"HXC1" + struct.pack("<II", len(head), len(plain)) + head + b"".join(blobs))
    chart.quantize(48, dither=Image.Dither.NONE).save(out / f"{name}_carte.png", optimize=True)
    gates = sorted({(round(x), round(z)) for r in drive if r["imp"] <= 3 for x, z in (r["line"].coords[0], r["line"].coords[-1]) if near_edge(c, (x, z))}) # débouchés d'autoroute possibles (World.HIGHWAYS)
    return f"{name}: {len(geoms)} bâtiments, {len(edges)} tronçons, {len(names)} rues, {len(paths)} trottoirs, {len(c.lights)} feux, {stats}, {(12 + len(head) + offset) / 1e6:.1f} Mo\n   sorties {gates}"


def near_edge(c: City, m) -> bool:
    return min(m[0], m[1], c.w - m[0], c.h - m[1]) < .5


if __name__ == "__main__":
    cache, out = map(pathlib.Path, sys.argv[1:3])
    todo = sys.argv[3:] or sorted(AREAS, key=lambda n: -(AREAS[n][2] - AREAS[n][0]) * (AREAS[n][3] - AREAS[n][1]))
    with ProcessPoolExecutor(min(4, len(todo))) as ex:
        jobs = {ex.submit(bake, cache, out, n) for n in todo}
        for f in as_completed(jobs):
            print(f.exception() or f.result(), flush=True)
