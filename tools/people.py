"""Personnages : corps MakeHuman (CC0) morphés, habillés avec les vêtements et coiffures libres de la communauté
MakeHuman (CC0 et CC-BY, crédits dans le README), bras ramenés le long du corps et squelette réduit à 17 os.
    python tools/people.py <makehuman/data> <dossier des paquets> assets/people      (paquets : numpy, pillow, scipy, fast-simplification)
Produit un .glb par personnage, les textures partagées tex/<nom>_{c,n}.png et materials.json (teinte moyenne, relief).
Couleur de sommet de la peau : R = cuir chevelu, G = barbe."""
import concurrent.futures as cf, functools, glob, json, os, pathlib, random, struct, sys
import fast_simplification, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree

BONES = {"hanches": None, "ventre": "hanches", "buste": "ventre", "cou": "buste", "tete": "cou"}
for s in "GD":
    BONES |= {"bras" + s: "buste", "avant_bras" + s: "bras" + s, "main" + s: "avant_bras" + s, "cuisse" + s: "hanches", "tibia" + s: "cuisse" + s, "pied" + s: "tibia" + s}
HEADS = {"hanches": "root", "ventre": "spine04", "buste": "spine02", "cou": "neck01", "tete": "head", "bras": "upperarm01", "avant_bras": "lowerarm01", "main": "wrist", "cuisse": "upperleg01", "tibia": "lowerleg01", "pied": "foot"}
ORDER = list(BONES)

JEANS, SNEAKERS = "punkduck_male_classic_jeans", "culturalibre_sneakers"
M = dict(sex="male", age=28, race=dict(caucasian=1.), muscle=.55, weight=.5, height=0., eyes="brown", brows="eyebrow001")
F = dict(M, sex="female", muscle=.45, brows="eyebrow010")
PEOPLE = { # vêtements de l'intérieur vers l'extérieur
    "moussa": dict(M, race=dict(african=1.), age=27, muscle=.8, weight=.52, height=.45, skin="young_african_male", wear=["toigo_basic_tucked_t-shirt", "cortu_cargo_pants", SNEAKERS, "elvs_hooded_sweat_jacket1"]),
    "yanis": dict(M, race=dict(caucasian=.7, african=.3), age=25, muscle=.6, weight=.42, height=.1, skin="young_caucasian_male2", hair="short04", wear=[JEANS, "punkduck_tennis_shoes", "namuhekam_male_polo_shirt"]),
    "loic": dict(M, age=33, muscle=.72, weight=.58, height=.3, skin="young_caucasian_male", hair="short02", eyes="blue", wear=["male_casualsuit05", "shoes01"]),
    "police": dict(M, age=34, muscle=.7, height=.25, skin="young_caucasian_male", wear=["elvs_male_shirt_tie_tucked1", "cortu_cargo_pants", "shoes03", "mindfront_patrol_cap"]),
    "police_gilet": dict(M, race=dict(african=1.), age=30, muscle=.75, height=.3, skin="young_african_male", wear=["elvs_male_shirt_tie_tucked1", "cortu_cargo_pants", "shoes03", "mindfront_tactical_vest_male", "mindfront_patrol_cap"]),
    "bac": dict(M, age=38, muscle=.75, height=.2, skin="middleage_caucasian_male", hair="short04", wear=[JEANS, "shoes03", "toigo_basic_tucked_t-shirt", "mindfront_tactical_vest_male"]),
    "assaut": dict(M, age=32, muscle=.85, height=.4, skin="young_caucasian_male2", wear=["mindfront_knitted_sweater_01", "cortu_cargo_pants", "shoes03", "mindfront_tactical_vest_male", "mrgreaterthan_m1_helmet"]),
    "truand1": dict(M, age=36, muscle=.8, weight=.62, height=.3, skin="middleage_caucasian_male", wear=["toigo_basic_tucked_t-shirt", JEANS, "shoes03", "elvs_hooded_sweat_jacket1"]),
    "truand2": dict(M, race=dict(caucasian=.8, asian=.2), age=30, muscle=.7, height=.1, skin="young_caucasian_male2", hair="short03", wear=["toigo_male_suit_tie_and_jacket", "shoes04"]),
    "h_costume": dict(M, age=45, weight=.6, height=.2, skin="middleage_caucasian_male", hair="short02", eyes="green", wear=["toigo_male_suit_3", "shoes04"]),
    "h_polo": dict(M, race=dict(african=1.), age=40, weight=.62, skin="middleage_african_male", wear=[JEANS, "shoes02", "namuhekam_male_polo_shirt"]),
    "h_pull": dict(M, age=68, muscle=.35, weight=.62, height=-.2, skin="old_caucasian_male", eyes="blue", wear=["toigo_wool_pants", "shoes01", "toigo_fisherman_sweater", "elvs_male_flat_cap1"]),
    "h_ouvrier": dict(M, age=48, muscle=.7, weight=.65, skin="middleage_caucasian_male", wear=["male_worksuit01", "shoes01"]),
    "h_capuche": dict(M, race=dict(caucasian=.6, african=.4), age=22, weight=.4, height=.1, skin="young_caucasian_male2", hair="short01", wear=["toigo_basic_tucked_t-shirt", JEANS, SNEAKERS, "elvs_hooded_sweat_jacket1"]),
    "h_bonnet": dict(M, race=dict(african=1.), age=24, muscle=.6, height=.35, skin="young_african_male", wear=["cortu_cargo_pants", SNEAKERS, "mindfront_knitted_sweater_02", "mindfront_knitted_hat_01"]),
    "h_chemise": dict(M, race=dict(asian=1.), age=35, skin="young_asian_male", hair="short04", wear=["elvs_male_trouser", "shoes04", "elvs_male_shirt_untucked_bd1"]),
    "h_veste": dict(M, age=29, weight=.45, height=.2, skin="young_caucasian_male", hair="short02", eyes="grey", wear=["male_casualsuit05", "shoes05"]),
    "f_pull": dict(F, age=30, skin="young_caucasian_female", hair="long01", eyes="blue", wear=["punkduck_female_tight_jeans", "shoes06", "mindfront_knitted_sweater_01"]),
    "f_tailleur": dict(F, age=42, height=.1, skin="middleage_caucasian_female", hair="bob01", wear=["toigo_female_suit", "elvs_flatshoe_pointy1"]),
    "f_mariniere": dict(F, race=dict(caucasian=.7, african=.3), age=26, weight=.42, skin="young_caucasian_female2", hair="ponytail01", wear=["toigo_long_full_skirt", "elvs_flatshoe_plain1", "toigo_fisherman_sweater"]),
    "f_capuche": dict(F, race=dict(african=1.), age=23, height=.1, skin="young_african_female", hair="braid01", wear=["punkduck_female_tight_jeans", "punkduck_tennis_shoes", "elvs_hooded_sweat_jacket1"]),
    "f_agee": dict(F, age=74, muscle=.3, weight=.66, height=-.35, skin="old_caucasian_female", hair="bob02", eyes="grey", wear=["toigo_long_full_skirt", "shoes03", "janexx_old_female_sweater"]),
    "f_costume": dict(F, race=dict(african=1.), age=38, weight=.58, skin="middleage_african_female", hair="elvs_micky_afro", wear=["toigo_female_double-breasted_suit", "elvs_flatshoe_pointy1"]),
    "f_chemisier": dict(F, race=dict(asian=1.), age=29, height=-.2, weight=.4, skin="young_asian_female", hair="toigo_blunt_bob", wear=["female_elegantsuit01", "elvs_flatshoe_plain1"]),
    "f_col_roule": dict(F, age=50, weight=.6, skin="middleage_caucasian_female", hair="elvs_short_daisy_hair", eyes="green", wear=["toigo_wool_pants", "elvs_flatshoe_buckle_1", "mindfront_knitted_sweater_02"]),
    "f_debardeur": dict(F, race=dict(caucasian=.5, african=.5), age=24, weight=.45, skin="young_caucasian_female2", hair="elvs_wavy_bob", wear=["cortu_cargo_pants", SNEAKERS, "toigo_camisole_top"]),
}
BIG = {"moussa", "yanis", "loic"} # peau en 2048


class Human:
    def __init__(self, data, packs):
        self.data, self.packs = data, packs
        self.verts, _, faces, _, groups = obj(data + "/3dobjs/base.obj")
        self.obj = (self.verts, _, faces, _, groups)
        rig = json.load(open(data + "/rigs/default.mhskel"))
        self.joints, self.rig = {k: v for k, v in rig["joints"].items()}, rig["bones"]
        w = json.load(open(data + "/rigs/default_weights.mhw"))["weights"]
        self.mh = list(self.rig)
        self.weights = np.zeros((len(self.verts), len(self.mh)), np.float32)
        for b, l in w.items():
            a = np.array(l)
            self.weights[a[:, 0].astype(int), self.mh.index(b)] = a[:, 1]
        self.weights /= np.maximum(self.weights.sum(1, keepdims=True), 1e-6)


def obj(path):
    v, vt, f, ft, g, cur = [], [], [], [], [], ""
    for l in open(path, encoding="utf-8", errors="replace"):
        p = l.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            cur = p[1] if len(p) > 1 else ""
        elif p[0] == "f":
            q = [x.split("/") for x in p[1:]]
            a, b = [int(x[0]) - 1 for x in q], [int(x[1]) - 1 if len(x) > 1 and x[1] else 0 for x in q]
            for i in range(1, len(a) - 1):
                f.append((a[0], a[i], a[i + 1])); ft.append((b[0], b[i], b[i + 1])); g.append(cur)
    return np.array(v), np.array(vt or [[0, 0]]), np.array(f), np.array(ft), np.array(g)


@functools.lru_cache(None)
def target(path):
    a = np.array([[float(x) for x in l.split()] for l in open(path) if l.strip() and l[0] != "#"]).reshape(-1, 4)
    return a[:, 0].astype(int), a[:, 1:]


def morph(h, name, p):
    v = h.verts.copy()
    def add(path, w):
        if w > 1e-3 and os.path.exists(path):
            i, d = target(path); v[i] += d * w
    T, old = h.data + "/targets/", min(max((p["age"] - 25) / 65, 0), 1)
    tri = lambda x: {"min": max(0, 1 - 2 * x), "average": 1 - abs(2 * x - 1), "max": max(0, 2 * x - 1)}
    for age, wa in (("young", 1 - old), ("old", old)):
        for race, wr in p["race"].items():
            add(f"{T}macrodetails/{race}-{p['sex']}-{age}.target", wa * wr)
        for mu, wm in tri(p["muscle"]).items():
            for we, ww in tri(p["weight"]).items():
                k = f"{p['sex']}-{age}-{mu}muscle-{we}weight"
                add(f"{T}macrodetails/universal-{k}.target", wa * wm * ww)
                add(f"{T}macrodetails/height/{k}-{'max' if p['height'] > 0 else 'min'}height.target", wa * wm * ww * abs(p["height"]) * .6)
                add(f"{T}macrodetails/proportions/{k}-idealproportions.target", wa * wm * ww * .5)
    r = random.Random(name) # traits du visage propres à chacun
    for part in ("nose", "chin", "mouth", "cheek", "eyes", "forehead", "ears"):
        kinds = sorted({os.path.basename(f)[:-7].removeprefix("l-").removeprefix("r-") for f in glob.glob(f"{T}{part}/*.target")})
        for k in kinds:
            w = max(0, r.gauss(-.12, .3)) * (.45 if part in ("eyes", "ears", "mouth") else .6)
            for f in (f"{T}{part}/{k}.target", f"{T}{part}/l-{k}.target", f"{T}{part}/r-{k}.target"):
                add(f, min(w, .6))
    add(f"{T}head/head-{r.choice(['oval', 'round', 'square', 'rectangular', 'diamond', 'triangular'])}.target", r.uniform(.1, .45))
    return v


def garment(h, folder, v):
    """Vêtement .mhclo ajusté au corps v : sommets, uv, faces, poids, sommets du corps à cacher, matière."""
    path = sorted(glob.glob(glob.escape(folder) + "/*.mhclo"))[0]
    if folder.endswith("eyes/low-poly") or folder.endswith("high-poly"):
        path = folder + "/" + os.path.basename(folder) + ".mhclo"
    ref, w, off, scale, hide, mode, mat, mesh = [], [], [], np.ones(3), set(), "", "", ""
    for l in open(path, encoding="utf-8", errors="replace"):
        p = l.split()
        if not p or l[0] == "#":
            continue
        if p[0] in ("x_scale", "y_scale", "z_scale"):
            i = "xyz".index(p[0][0]); scale[i] = abs(v[int(p[1])][i] - v[int(p[2])][i]) / float(p[3])
        elif p[0] == "obj_file":
            mesh = " ".join(p[1:])
        elif p[0] == "material":
            mat = " ".join(p[1:])
        elif p[0] in ("verts", "delete_verts", "weights"):
            mode = p[0]
        elif mode == "verts" and p[0].lstrip("-").isdigit():
            if len(p) == 1:
                ref.append([int(p[0])] * 3); w.append([1, 0, 0]); off.append([0, 0, 0])
            else:
                ref.append([int(x) for x in p[:3]]); w.append([float(x) for x in p[3:6]]); off.append([float(x) for x in p[6:9]] if len(p) > 8 else [0, 0, 0])
        elif mode == "delete_verts":
            last = None
            q = l.replace("-", " - ").split(); i = 0
            while i < len(q):
                if q[i] == "-":
                    hide.update(range(last, int(q[i + 1]) + 1)); i += 2
                else:
                    last = int(q[i]); hide.add(last); i += 1
    ref, w = np.array(ref), np.array(w)
    pos = (v[ref] * w[..., None]).sum(1) + np.array(off) * scale
    wt = np.maximum((h.weights[ref] * w[..., None]).sum(1), 0); wt /= np.maximum(wt.sum(1, keepdims=True), 1e-6)
    _, vt, f, ft, _ = obj(os.path.join(folder, mesh))
    if not mat or not os.path.exists(os.path.join(folder, mat)):
        mat = os.path.basename((sorted(glob.glob(glob.escape(folder) + "/*.mhmat")) or [""])[0])
    return pos, vt, f, ft, wt, hide, os.path.join(folder, mat)


def material(path):
    out = {}
    for l in open(path, encoding="utf-8", errors="replace"):
        p = l.split()
        if len(p) > 1 and p[0] in ("diffuseTexture", "normalmapTexture"):
            f = os.path.join(os.path.dirname(path), " ".join(p[1:]))
            f = f if os.path.exists(f) else os.path.join(os.path.dirname(path), os.path.basename(p[-1]))
            if os.path.exists(f):
                out[p[0]] = f
        elif len(p) > 3 and p[0] == "diffuseColor":
            out["color"] = [float(x) for x in p[1:4]]
    return out


def normals(v, f):
    n = np.zeros_like(v); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def covered(v, n, f, outer, reach=.045):
    """Sommets cachés par un vêtement posé par-dessus ; un anneau de marge reste visible au bord."""
    d, i = cKDTree(outer).query(v, k=6, distance_upper_bound=reach)
    ok = np.isfinite(d); i = np.where(ok, i, 0)
    out = ((outer[i] - v[:, None]) * n[:, None]).sum(-1)
    side = outer[i] - v[:, None]; side -= out[..., None] * n[:, None]
    around = np.linalg.norm((side * ok[..., None]).sum(1), axis=1) / np.maximum((np.linalg.norm(side, axis=2) * ok).sum(1), 1e-9) < .75 # entouré, donc pas au bord du tissu
    hid = (ok.sum(1) >= 4) & ((out > -.004) | ~ok).all(1) & around
    seen = (~hid).astype(float); ring = np.zeros(len(v))
    for a, b in ((0, 1), (1, 2), (2, 0)):
        np.maximum.at(ring, f[:, a], seen[f[:, b]]); np.maximum.at(ring, f[:, b], seen[f[:, a]])
    return hid & (ring < .5)


def rot(axis, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


def spin(axis, deg):
    a = np.radians(deg); K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def rest_pose(h, v):
    """Transformations des os MakeHuman qui ramènent les bras le long du corps, doigts un peu repliés. Repère MakeHuman (avant +Z)."""
    head = {b: v[h.joints[d["head"]]].mean(0) for b, d in h.rig.items()}
    xf = {}
    def solve(b):
        if b in xf:
            return xf[b]
        parent = h.rig[b]["parent"]
        R, t = solve(parent) if parent else (np.eye(3), np.zeros(3))
        side = 1 if b.endswith(".L") else -1
        turn = np.eye(3)
        if b.startswith("upperarm01"): # angle exact : le bras finit à 7° de la verticale
            d = head["lowerarm01" + b[-2:]] - head[b]
            turn = rot("z", -side * (np.degrees(np.arctan2(abs(d[0]), -d[1])) - 9 - 20)) @ rot("x", np.degrees(np.arctan2(d[2], abs(d[1]))) * .6)
        elif b.startswith("shoulder01"):
            turn = rot("z", -side * 14)
        elif b.startswith("clavicle"):
            turn = rot("z", -side * 6)
        elif b.startswith("lowerarm01"):
            d = head["wrist" + b[-2:]] - head[b]; u = head[b] - head["upperarm01" + b[-2:]]
            fwd = lambda q: np.degrees(np.arctan2(q[2], np.hypot(q[0], q[1])))
            turn = rot("z", -side * (np.degrees(np.arctan2(abs(d[0]), -d[1]) - np.arctan2(abs(u[0]), -u[1])) - 1)) @ rot("x", (fwd(d) - fwd(u)) * .75)
        elif b.startswith(("lowerarm02", "wrist")): # paume tournée vers la cuisse, moitié à l'avant-bras, moitié au poignet
            e = b[-2:]; k = head["finger3-1" + e] - head["wrist" + e]; along = head["wrist" + e] - head["lowerarm01" + e]; along /= np.linalg.norm(along)
            palm = np.cross(head["finger2-1" + e] - head["finger5-1" + e], k); palm *= np.sign(palm @ (head["finger1-3" + e] - head["finger1-1" + e]))
            goal = R.T @ np.array([-side, 0, -.25]); flat = lambda q: q - along * (q @ along)
            a, c = flat(palm), flat(goal)
            turn = spin(along, np.degrees(np.arctan2(np.cross(a, c) @ along, a @ c)) * (.5 if b[0] == "l" else 1))
            if b[0] == "w": # main dans l'axe de l'avant-bras
                k = turn @ (k / np.linalg.norm(k)); axis = np.cross(k, along); a = np.degrees(np.arcsin(np.linalg.norm(axis)))
                turn = spin(axis / np.linalg.norm(axis), a * .85) @ turn
        elif b.startswith("finger") and not b.startswith("finger1"):
            e = b[-2:]; row = lambda k, n=1: head[f"finger{k}-{n}{e}"]
            across = row(2) - row(5); across /= np.linalg.norm(across) # auriculaire → index : axe des phalanges
            palm = np.cross(across, row(3, 2) - row(3)); palm /= np.linalg.norm(palm)
            palm *= np.sign(palm @ (row(1, 3) - row(1, 1))) # le pouce part côté paume
            along = row(3, 2) - row(3); axis = np.cross(along, palm); axis /= np.linalg.norm(axis)
            turn = spin(axis, {"1": 20, "2": 26, "3": 18}[b[8]] + 3 * (int(b[6]) - 2) * (b[8] == "1"))
            if b[8] == "1": # doigts resserrés vers le majeur
                d = row(int(b[6]), 2) - head[b]; flat = lambda q: q - palm * (q @ palm)
                a, c = flat(d), flat(along)
                turn = turn @ spin(palm, .8 * np.degrees(np.arctan2(np.cross(a, c) @ palm, a @ c)))
        c = head[b]
        R2 = R @ turn
        xf[b] = (R2, R @ c + t - R2 @ c)
        return xf[b]
    for b in h.mh:
        solve(b)
    return np.stack([xf[b][0] for b in h.mh]), np.stack([xf[b][1] for b in h.mh]), head


def reduce_weights(h, w):
    out = np.zeros((len(w), len(ORDER)), np.float32)
    for i, b in enumerate(h.mh):
        s = {"L": "G", "R": "D"}.get(b[-1]) if b[-2:-1] == "." else ""
        k = b.split(".")[0]
        def put(n, f=1.): out[:, ORDER.index(n)] += w[:, i] * f
        if k.startswith("upperarm"): put("bras" + s)
        elif k == "shoulder01": put("bras" + s, .35); put("buste", .65)
        elif k.startswith("lowerarm"): put("avant_bras" + s)
        elif k.startswith(("wrist", "finger", "metacarpal")): put("main" + s)
        elif k.startswith("upperleg"): put("cuisse" + s)
        elif k.startswith("lowerleg"): put("tibia" + s)
        elif k.startswith(("foot", "toe")): put("pied" + s)
        elif k in ("root", "pelvis"): put("hanches")
        elif k == "spine05": put("hanches", .5); put("ventre", .5)
        elif k in ("spine04", "spine03"): put("ventre")
        elif k in ("spine02", "spine01", "clavicle", "breast"): put("buste")
        elif k in ("neck01", "neck02"): put("cou")
        elif k == "neck03": put("cou", .5); put("tete", .5)
        else: put("tete")
    j = np.argsort(-out, axis=1)[:, :4]; ww = np.take_along_axis(out, j, 1)
    return j.astype(np.uint8), (ww / np.maximum(ww.sum(1, keepdims=True), 1e-6)).astype(np.float32)


def find(packs, name):
    hit = [d for d in glob.glob(f"{packs}/**/{glob.escape(name)}", recursive=True) if glob.glob(glob.escape(d) + "/*.mhclo") or glob.glob(glob.escape(d) + "/*.mhmat")]
    if not hit:
        raise SystemExit("introuvable : " + name)
    return hit[0]


def build(h, name, p, out):
    v = morph(h, name, p)
    parts = [] # nom de matière, sommets, uv, faces, faces uv, poids, couleur
    used = {}
    _, vt, f, ft, g = h.obj
    body = g == "body"; f, ft = f[body], ft[body]
    hide = np.zeros(len(v), bool)
    layers = []
    for k, item in enumerate(p["wear"]):
        pos, cvt, cf_, cft, cw, dv, mat = garment(h, find(h.packs, item), v)
        n = normals(pos, cf_)
        if "patrol_cap" in item:
            pos[:, 1] += .2 # dégage les yeux
        if "hooded" in item:
            sh = v[h.joints["upperarm01.L____head"]].mean(0); base = v[h.joints["neck01____head"]].mean(0)
            hood = np.clip((pos[:, 1] - sh[1] - .25) / .35, 0, 1) * np.clip((abs(sh[0]) * 1.1 - abs(pos[:, 0])) / .3, 0, 1)
            cw = cw * (1 - hood[:, None]); cw[:, h.mh.index("spine01")] += hood
        pos = pos + n * .035 * k # 3 mm par couche, contre les tissus qui se traversent
        hide[[i for i in dv if i < len(v)]] = True
        layers.append([item, pos, cvt, cf_, cft, cw, mat, n])
    n = normals(v, f)
    for l in layers: # casque : 72 000 triangles pour une coque unie
        if len(l[3]) > 40000:
            l[1], l[3] = fast_simplification.simplify(l[1].astype(np.float32), l[3].astype(np.int32), 1 - 6000 / len(l[3]))
            l[2], l[4] = np.zeros((1, 2)), np.zeros_like(l[3])
            l[5] = np.tile(np.eye(len(h.mh), dtype=np.float32)[h.mh.index("head")], (len(l[1]), 1)); l[7] = normals(l[1], l[3])
    for l in layers:
        hide |= covered(v / 10, n, f, l[1] / 10)
    shown = ~hide[f].all(1)
    y = v[:, 1]; top = v[f.reshape(-1), 1].max()
    joint = lambda b: v[h.joints[h.rig[b]["head"]]].mean(0)
    eye, jaw = (joint("eye.L") + joint("eye.R")) / 2, joint("jaw")
    size = top - joint("head")[1]
    local = (v - eye) / size # repère du visage : y 0 aux yeux
    col = np.zeros((len(v), 4), np.float32); col[:, 3] = 1
    s = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    line = -.23 - .10 * s(-.45, -.1, local[:, 2]) * (np.abs(local[:, 0]) > .12) # bord haut de la barbe
    face = (np.arange(len(v)) < 13380)
    lips = np.exp(-((local[:, 0] / .17) ** 2 + ((local[:, 1] + .44) / .045) ** 2) ** 2) * (local[:, 2] > -.05)
    col[:, 1] = face * s(line + .05, line - .05, local[:, 1]) * s(-1.02, -.86, local[:, 1]) * s(-.62, -.45, local[:, 2]) * (1 - np.clip(lips * 1.6, 0, 1))
    col[:, 0] = face * np.maximum(s(.30, .42, local[:, 1]), s(-.42, -.56, local[:, 2]) * s(-.42, -.2, local[:, 1]))
    parts.append(["peau__" + p["skin"], v, vt, f[shown], ft[shown], h.weights, col])
    used["peau__" + p["skin"]] = (find(h.packs, p["skin"]) + "/" + p["skin"] + ".mhmat", 2048)
    extra = [("oeil", h.packs + "/sys/eyes/low-poly", h.packs + f"/sys/eyes/materials/{p['eyes']}.mhmat", p["eyes"] + "_eye"), ("poil", find(h.packs, p["brows"]), "", p["brows"]), ("poil", find(h.packs, "eyelashes02"), "", "eyelashes02")]
    if p.get("hair"):
        extra.append(("cheveux", find(h.packs, p["hair"]), "", p["hair"]))
    for kind, folder, mat, key in extra:
        pos, cvt, cf_, cft, cw, _, m = garment(h, folder, v)
        parts.append([kind + "__" + key, pos, cvt, cf_, cft, cw, None]); used[kind + "__" + key] = (mat or m, 512 if kind != "cheveux" else 1024)
    for k, (item, pos, cvt, cf_, cft, cw, mat, cn) in enumerate(layers):
        hid = np.zeros(len(pos), bool)
        for o in layers[k + 1:]:
            hid |= covered(pos / 10, cn, cf_, o[1] / 10)
        keep = ~hid[cf_].all(1)
        parts.append(["tissu__" + item, pos, cvt, cf_[keep], cft[keep], cw, None]); used["tissu__" + item] = (mat, 1024, cvt[cft], np.linalg.norm(np.cross(pos[cf_[:, 1]] - pos[cf_[:, 0]], pos[cf_[:, 2]] - pos[cf_[:, 0]]), axis=1))
    R, t, head = rest_pose(h, v)
    ground = min(q[1][q[3].reshape(-1), 1].min() for q in parts)
    meters = (1.77 if p["sex"] == "male" else 1.65) + .16 * p["height"]
    flip = np.array([-1, 1, -1]) * meters / (top - ground) # avant -Z
    def posed(pos, w):
        return np.einsum("vb,bij,vj->vi", w, R, pos, optimize=True) + w @ t
    glb = Glb()
    for mat, pos, uv, tri, tuv, w, c in parts:
        if len(tri) == 0:
            continue
        q = posed(pos, w)
        nn = normals(q, tri) * np.sign(flip)
        q = (q - [0, ground, 0]) * flip
        key, inv = np.unique(np.stack([tri.reshape(-1), tuv.reshape(-1)], 1), axis=0, return_inverse=True)
        vi, ti = key[:, 0], key[:, 1]
        j, jw = reduce_weights(h, w[vi])
        glb.surface(mat, q[vi], nn[vi], np.stack([uv[ti, 0], 1 - uv[ti, 1]], 1), c[vi] if c is not None else np.ones((len(vi), 4), np.float32), j, jw, inv.reshape(-1))
    joints = {}
    for b in ORDER:
        k, side = (b[:-1], {"G": ".L", "D": ".R"}[b[-1]]) if b[-1] in "GD" else (b, "")
        i = h.mh.index(HEADS[k] + side); c = head[HEADS[k] + side]
        joints[b] = (R[i] @ c + t[i] - [0, ground, 0]) * flip
    glb.save(out / f"{name}.glb", joints)
    tris = sum(len(q[3]) for q in parts)
    print(f"{name}: {tris} triangles, {meters:.2f} m", flush=True)
    return used


class Glb:
    def __init__(self):
        self.bin, self.views, self.acc, self.prims, self.mats = b"", [], [], [], []

    def put(self, a, kind, comp, norm=False, bounds=False):
        b = a.tobytes(); b += b"\0" * (-len(b) % 4)
        self.views.append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(b)}); self.bin += b
        d = {"bufferView": len(self.views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if norm: d["normalized"] = True
        if bounds: d |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
        self.acc.append(d); return len(self.acc) - 1

    def surface(self, mat, v, n, uv, c, j, w, idx):
        f = np.float32
        at = {"POSITION": self.put(v.astype(f), "VEC3", 5126, bounds=True), "NORMAL": self.put(n.astype(f), "VEC3", 5126), "TEXCOORD_0": self.put(uv.astype(f), "VEC2", 5126),
              "COLOR_0": self.put((c * 255).astype(np.uint8), "VEC4", 5121, norm=True), "JOINTS_0": self.put(j, "VEC4", 5121), "WEIGHTS_0": self.put(w, "VEC4", 5126)}
        self.mats.append({"name": mat})
        self.prims.append({"attributes": at, "indices": self.put(idx.astype(np.uint32), "SCALAR", 5125), "material": len(self.mats) - 1})

    def save(self, path, joints):
        nodes = [{"name": b, "translation": (joints[b] - (joints[BONES[b]] if BONES[b] else 0)).tolist()} for b in ORDER]
        for i, b in enumerate(ORDER):
            kids = [k for k, c in enumerate(ORDER) if BONES[c] == b]
            if kids: nodes[i]["children"] = kids
        ibm = np.tile(np.eye(4, dtype=np.float32), (len(ORDER), 1, 1))
        for i, b in enumerate(ORDER):
            ibm[i, 3, :3] = -joints[b]
        nodes += [{"name": "corps", "mesh": 0, "skin": 0}, {"name": "personnage", "children": [0, len(ORDER)]}]
        doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [len(nodes) - 1]}], "nodes": nodes, "meshes": [{"name": "corps", "primitives": self.prims}],
               "materials": self.mats, "skins": [{"joints": list(range(len(ORDER))), "skeleton": 0, "inverseBindMatrices": self.put(ibm, "MAT4", 5126)}]}
        doc |= {"accessors": self.acc, "bufferViews": self.views, "buffers": [{"byteLength": len(self.bin)}]}
        js = json.dumps(doc).encode(); js += b" " * (-len(js) % 4)
        path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(self.bin)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(self.bin), 0x004E4942) + self.bin)


IMPORT = """[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n"""


def texture(job):
    key, (mat, size, *cover), out = job
    m = material(mat); info = {"normal": "normalmapTexture" in m}
    kind, name = key.split("__")
    im = Image.open(m["diffuseTexture"]) if "diffuseTexture" in m else Image.new("RGB", (64, 64), tuple(int(255 * x) for x in m.get("color", (.6, .6, .6))))
    im = im.convert("RGBA")
    if max(im.size) > size: im = im.resize((size, size), Image.LANCZOS)
    a = np.asarray(im).copy()
    if cover: # tissu : teinte moyenne pesée par la surface portée ; hors des pièces cousues, prolonge le bord
        uv, area = cover; W, H = im.size; mid = uv.mean(1) % 1
        c = (a[((1 - mid[:, 1]) * H).astype(int) % H, (mid[:, 0] * W).astype(int), :3] / 255.) ** 2.2
        o = np.argsort(c.sum(1)); w = np.cumsum(area[o]) / area.sum(); o = o[(w > .25) & (w < .8)]
        mean = np.average(c[o], axis=0, weights=area[o] + 1e-9)
        if uv.min() > -.01 and uv.max() < 1.01:
            mask = Image.new("L", im.size); d = ImageDraw.Draw(mask)
            for t in uv: d.polygon([(x * W, (1 - y) * H) for x, y in t], fill=255, outline=255)
            k = distance_transform_edt(np.asarray(mask) == 0, return_distances=False, return_indices=True); a = a[k[0], k[1]]
        im = Image.fromarray(a[..., :3])
    else:
        mean = ((a[a[..., 3] > 128][:, :3] / 255.) ** 2.2).mean(0)
        if kind in ("peau", "oeil"): im = im.convert("RGB")
    info["mean"] = [round(float(x), 5) for x in mean]
    im.save(out / "tex" / f"{name}_c.png"); (out / "tex" / f"{name}_c.png.import").write_text(IMPORT % 2)
    if info["normal"] and kind in ("cheveux", "poil"):
        info["normal"] = False # le jeu n'en a pas l'usage
    if info["normal"]:
        im = Image.open(m["normalmapTexture"]).convert("RGB")
        if max(im.size) > size: im = im.resize((size, size), Image.LANCZOS)
        im.save(out / "tex" / f"{name}_n.png"); (out / "tex" / f"{name}_n.png.import").write_text(IMPORT % 1)
    return key, info


H = None
def _one(a):
    return build(H, a[0], a[1], a[2])


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[3]); (out / "tex").mkdir(parents=True, exist_ok=True)
    H = Human(sys.argv[1], sys.argv[2])
    chosen = sys.argv[4:] or list(PEOPLE)
    used = {}
    with cf.ProcessPoolExecutor(3) as ex:
        for u in ex.map(_one, [(n, PEOPLE[n], out) for n in chosen]):
            used |= u
        info = json.loads((out / "materials.json").read_text()) if (out / "materials.json").exists() else {}
        info |= dict(ex.map(texture, [(k, v, out) for k, v in used.items()]))
    (out / "materials.json").write_text(json.dumps(info, indent=1, sort_keys=True))
