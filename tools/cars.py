"""Voitures : carrosserie par sections lissées (Catmull-Clark), passages de roue découpés, optiques et
garnitures posées sur la surface, habitacle visible, roues sculptées. Usage : python cars.py [aperçu.png]"""
from common import *

# Sections de l'arrière vers l'avant : y (avant positif), bas, ceinture, dessus, demi-largeurs bas, milieu, ceinture, toit, bombé
# drapeaux : c = vitre latérale jusqu'à la section suivante, w = pare-brise / lunette, p = montant
CARS = {
    "berline": dict(wheel_r=0.335, wheels=(-1.36, 1.38), track=0.78, seats=(0.28, -0.62), doors=(1.02, 0.02, -0.98), hood=1.2, trunk=-1.62, st=[
        (-2.27, .42, .70, .74, .62, .66, .66, .52, .02, ""), (-2.24, .30, .84, .90, .76, .82, .80, .62, .03, ""),
        (-2.12, .24, .93, 1.02, .82, .885, .855, .70, .04, ""), (-1.72, .22, .965, 1.075, .84, .905, .87, .70, .05, "w"),
        (-1.02, .20, .965, 1.38, .85, .912, .875, .60, .06, "wc"), (-.82, .20, .963, 1.425, .85, .912, .876, .60, .06, "c"),
        (-.06, .20, .95, 1.462, .85, .912, .876, .61, .06, "p"), (.04, .20, .948, 1.462, .85, .912, .876, .61, .06, "c"),
        (.42, .20, .94, 1.435, .85, .912, .876, .60, .06, "wc"), (1.28, .20, .915, .985, .85, .908, .87, .70, .05, ""),
        (1.42, .20, .905, .965, .85, .906, .866, .70, .05, ""), (1.95, .22, .80, .865, .83, .89, .83, .64, .05, ""),
        (2.18, .25, .68, .745, .77, .83, .755, .55, .04, ""), (2.27, .32, .58, .62, .66, .71, .64, .46, .02, "")]),
    "citadine": dict(wheel_r=0.31, wheels=(-1.2, 1.24), track=0.73, seats=(0.2, -0.62), doors=(.9, -0.12, -0.95), hood=1.08, trunk=None, st=[
        (-1.86, .44, .74, .80, .62, .67, .66, .54, .02, ""), (-1.84, .28, .90, .97, .74, .80, .78, .62, .03, ""),
        (-1.76, .22, .965, 1.06, .79, .845, .815, .64, .04, "w"), (-1.46, .20, .97, 1.46, .80, .852, .82, .58, .06, "wc"),
        (-1.3, .20, .965, 1.50, .80, .855, .822, .58, .06, "c"), (-.24, .20, .945, 1.515, .80, .855, .822, .585, .06, "p"),
        (-.13, .20, .943, 1.512, .80, .855, .822, .585, .06, "c"), (.34, .20, .93, 1.475, .80, .855, .822, .57, .06, "wc"),
        (1.12, .20, .91, .99, .80, .852, .815, .64, .05, ""), (1.24, .20, .90, .97, .80, .85, .81, .64, .05, ""),
        (1.62, .22, .80, .87, .78, .83, .77, .58, .05, ""), (1.80, .25, .66, .73, .71, .77, .70, .50, .04, ""),
        (1.88, .32, .56, .60, .60, .65, .59, .42, .02, "")]),
    "suv": dict(wheel_r=0.37, wheels=(-1.35, 1.38), track=0.8, seats=(0.25, -0.65), doors=(1.0, -0.02, -1.02), hood=1.2, trunk=None, st=[
        (-2.24, .52, .86, .92, .68, .72, .72, .58, .02, ""), (-2.22, .36, 1.04, 1.12, .82, .87, .85, .68, .03, ""),
        (-2.12, .30, 1.12, 1.22, .87, .93, .90, .72, .04, "w"), (-1.82, .28, 1.12, 1.62, .88, .94, .905, .66, .06, "wc"),
        (-1.6, .28, 1.115, 1.68, .88, .94, .905, .66, .06, "c"), (-.1, .28, 1.09, 1.715, .88, .94, .905, .67, .06, "p"),
        (.02, .28, 1.088, 1.712, .88, .94, .905, .67, .06, "c"), (.42, .28, 1.075, 1.675, .88, .94, .905, .66, .06, "wc"),
        (1.18, .28, 1.05, 1.14, .88, .936, .90, .74, .05, ""), (1.32, .28, 1.045, 1.12, .88, .935, .895, .74, .05, ""),
        (1.95, .30, .96, 1.04, .86, .915, .86, .68, .05, ""), (2.16, .33, .84, .91, .80, .86, .79, .60, .04, ""),
        (2.24, .42, .70, .74, .70, .74, .68, .52, .02, "")]),
    "utilitaire": dict(wheel_r=0.345, wheels=(-1.5, 1.6), track=0.84, seats=(0.75, None), doors=(1.5, 0.35, None), hood=1.72, trunk=None, st=[
        (-2.56, .50, 1.2, 2.0, .80, .84, .86, .74, .03, ""), (-2.54, .32, 1.15, 2.14, .90, .94, .95, .82, .05, ""),
        (-2.40, .27, 1.15, 2.20, .92, .965, .965, .84, .06, ""), (-1.0, .26, 1.15, 2.24, .92, .97, .965, .84, .06, ""),
        (.30, .26, 1.15, 2.22, .92, .97, .965, .84, .06, "p"), (.40, .26, 1.15, 2.21, .92, .97, .965, .84, .06, "c"),
        (1.02, .26, 1.13, 2.08, .92, .97, .96, .80, .06, "wc"), (1.86, .26, 1.08, 1.22, .92, .965, .945, .80, .06, ""),
        (1.96, .26, 1.06, 1.19, .92, .96, .935, .79, .06, ""), (2.36, .28, .92, 1.03, .89, .93, .87, .70, .05, ""),
        (2.54, .32, .74, .82, .81, .85, .78, .60, .04, ""), (2.60, .42, .62, .66, .70, .74, .68, .50, .02, "")]),
}


def ring(s):
    y, z0, zb, zt, wl, wm, wb, wt, cr, _ = s
    h = zb - z0
    top = zt - zb
    g = zb + min(0.015, top * 0.2)
    zr = zt - cr
    return [(0, z0), (wl * .72, z0), (wl, z0 + .035), (wm - .012, z0 + h * .30), (wm, z0 + h * .62), (wb, zb),
        (wb - .03, g), ((wb - .03) * .52 + wt * .48 + min(top, .4) * .04, g + (zr - .02 - g) * .52), (wt, max(zr - .02, g)), (wt * .84, zt - cr * .38), (wt * .44, zt - .004), (0, zt)]


def build_body(c, M):
    st = c["st"]
    n = 12
    verts, faces, fm = [], [], []
    for s in st:
        r = ring(s)
        verts += [(x, -s[0], z) for x, z in r]                        # avant = -Y
    left = len(verts)
    def vid(i, k, side):
        return i * n + k if side > 0 or k in (0, n - 1) else left + i * n + k
    for s in st:
        verts += [(-x, -s[0], z) for x, z in ring(s)]
    PAINT, GLASS, TRIM = 0, 1, 2
    for i in range(len(st) - 1):
        fl = st[i][9]
        for k in range(n - 1):
            m = PAINT
            if k <= 1: m = TRIM
            if "c" in fl and k in (6, 7): m = GLASS
            if "p" in fl and k in (6, 7): m = TRIM
            if "w" in fl and k in (9, 10): m = GLASS
            for side in (1, -1):
                q = [vid(i, k, side), vid(i, k + 1, side), vid(i + 1, k + 1, side), vid(i + 1, k, side)]
                faces.append(q if side < 0 else q[::-1]); fm.append(m)
    for i, flip in ((0, 1), (len(st) - 1, -1)):                          # bouts : quads bas/haut
        for k in range(n // 2 - 1):
            for side in (1, -1):
                q = [vid(i, k, side), vid(i, n - 1 - k, side), vid(i, n - 2 - k, side), vid(i, k + 1, side)]
                faces.append(q if side * flip < 0 else q[::-1]); fm.append(TRIM if k == 0 and False else PAINT)
    ob = mesh_object("caisse", verts, faces, [M["paint"], M["glass"], M["trim"]], fm)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.verts.index_update()
    key = {(round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)): v.index for v in bm.verts}
    pick = lambda k: {key.get((round(sx * ring(q)[k][0], 4), round(-q[0], 4), round(ring(q)[k][1], 4))) for q in st for sx in (1, -1)}
    shoulder, fold = pick(5), pick(4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    for e in bm.edges:
        ms = {f.material_index for f in e.link_faces}
        if GLASS in ms and len(ms) > 1: e[cl] = 0.75
        z = [v.co.z for v in e.verts]
        ks = sorted(abs(v.co.x) for v in e.verts)
        if TRIM in ms and PAINT in ms: e[cl] = 0.5
        if ms == {PAINT} and any(v.index in shoulder for v in e.verts) and all(v.index in shoulder for v in e.verts): e[cl] = max(e[cl], .42) # ligne d'épaule
        if ms == {PAINT} and all(v.index in fold for v in e.verts): e[cl] = max(e[cl], .3) # pli de flanc
    # arête d'épaule (ceinture) légèrement marquée
    bm.to_mesh(ob.data); bm.free()
    modifier(ob, "SUBSURF", levels=2, render_levels=2, subdivision_type="CATMULL_CLARK")
    return ob


def cut_arches(ob, c, M):
    """Supprime les faces dans le cercle de roue, recale le bord sur le cercle, ajoute lèvre et puits de roue."""
    R = c["wheel_r"] + 0.055
    zc = c["wheel_r"] + 0.005
    bm = bmesh.new(); bm.from_mesh(ob.data)
    for wy in c["wheels"]:
        cy = -wy
        for _ in range(1): # raffine autour de l'arche
            es = [e for e in bm.edges if any(abs(math.hypot(v.co.y - cy, v.co.z - zc) - R) < .09 and abs(v.co.x) > .5 for v in e.verts)]
            bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True)
        inside = [f for f in bm.faces if all(math.hypot(v.co.y - cy, v.co.z - zc) < R for v in f.verts) and abs(f.calc_center_median().x) > .45]
        # toute face dont le centre est dans le cercle
        inside = [f for f in bm.faces if math.hypot(f.calc_center_median().y - cy, f.calc_center_median().z - zc) < R and abs(f.calc_center_median().x) > .5]
        bmesh.ops.delete(bm, geom=inside, context="FACES")
    bm.verts.ensure_lookup_table()
    border = [e for e in bm.edges if e.is_boundary]
    seen = set()
    for e in border:
        for v in e.verts:
            if v in seen: continue
            seen.add(v)
            wy = min(c["wheels"], key=lambda w: abs(-w - v.co.y))
            d = Vector((v.co.y + wy, v.co.z - zc))
            if d.length > 1e-4 and v.co.z > c["st"][5][1] + .02:
                d = d.normalized() * R
                v.co.y, v.co.z = d.x - wy, d.y + zc
    # lèvre rentrante puis puits
    for depth, grow, mat in ((.018, -.012, 0), (.30, 0, 2)):
        r = bmesh.ops.extrude_edge_only(bm, edges=[e for e in bm.edges if e.is_boundary])
        for v in [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]:
            v.co.x -= math.copysign(depth, v.co.x)
            wy = min(c["wheels"], key=lambda w: abs(-w - v.co.y))
            if grow:
                d = Vector((v.co.y + wy, v.co.z - zc)); d *= 1 + grow / d.length
                v.co.y, v.co.z = d.x - wy, d.y + zc
        for f in [g for g in r["geom"] if isinstance(g, bmesh.types.BMFace)]:
            f.material_index = mat
    for e in [e for e in bm.edges if e.is_boundary]:
        pass
    be = [e for e in bm.edges if e.is_boundary]
    if be:
        r = bmesh.ops.contextual_create(bm, geom=be) if False else bmesh.ops.holes_fill(bm, edges=be, sides=0)
        for f in r["faces"]: f.material_index = 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()


def seals(ob, M):
    """Joint noir autour des vitres et léger retrait du verre."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    gl = [f for f in bm.faces if f.material_index == 1]
    r = bmesh.ops.inset_region(bm, faces=gl, thickness=.016, depth=-.006, use_even_offset=True)
    for f in r["faces"]: f.material_index = 2
    bm.to_mesh(ob.data); bm.free()


class Skin:
    """Pose des pièces épousant la carrosserie : contour 2D projeté sur la surface."""
    def __init__(self, ob):
        bm = bmesh.new(); bm.from_mesh(ob.data)
        self.t = BVHTree.FromBMesh(bm); bm.free()
    def hit(self, view, u, v):
        o, d = {"F": ((u, -4, v), (0, 1, 0)), "B": ((u, 4, v), (0, -1, 0)), "L": ((3, u, v), (-1, 0, 0)), "R": ((-3, u, v), (1, 0, 0)), "T": ((u, v, 4), (0, 0, -1))}[view]
        p, n, _, _ = self.t.ray_cast(Vector(o), Vector(d))
        if p is None: # hors silhouette : point le plus proche de la caisse
            p, n, _, _ = self.t.find_nearest(Vector({"F": (u, -2.3, v), "B": (u, 2.2, v), "L": (.9, u, v), "R": (-.9, u, v), "T": (u, v, 1.4)}[view]))
        return p, n, -Vector(d)
    def patch(self, name, view, outline, mat, out=.006, bevel=.008, res=.03, uv=True, flat=None):
        """outline = polygone convexe ou non [(u, v)] ; remplissage en éventail raffiné, bords rabattus vers la caisse."""
        pts = [Vector((a, b)) for a, b in outline]
        dense = []
        for i, p in enumerate(pts):
            q = pts[(i + 1) % len(pts)]; k = max(1, int((q - p).length / res))
            dense += [p.lerp(q, t / k) for t in range(k)]
        c = sum(dense, Vector((0, 0))) / len(dense)
        rings = [1.0, 1 - bevel / max((p - c).length for p in dense), .66, .33]
        v, f = [], []
        last = None
        us = [p.x for p in dense]; vs = [p.y for p in dense]
        uvs = []
        for ri, k in enumerate(rings):
            for p in dense:
                q = c + (p - c) * k
                h, nn, back = self.hit(view, q.x, q.y)
                if h is None:
                    h, nn = last
                last = (h, nn)
                off = -.004 if ri == 0 else out
                v.append(h + nn * off)
                uvs.append(((q.x - min(us)) / (max(us) - min(us)), (q.y - min(vs)) / (max(vs) - min(vs))))
        h, nn, _ = self.hit(view, c.x, c.y)
        if h is None: h, nn = last
        v.append(h + nn * out); uvs.append(((c.x - min(us)) / (max(us) - min(us)), (c.y - min(vs)) / (max(vs) - min(vs))))
        n = len(dense)
        for ri in range(len(rings) - 1):
            for i in range(n):
                f.append([ri * n + i, ri * n + (i + 1) % n, (ri + 1) * n + (i + 1) % n, (ri + 1) * n + i])
        for i in range(n):
            f.append([(len(rings) - 1) * n + i, (len(rings) - 1) * n + (i + 1) % n, len(v) - 1])
        ob = mesh_object(name, v, f, [mat])
        bm = bmesh.new(); bm.from_mesh(ob.data)
        nview = self.hit(view, c.x, c.y)[2]
        bm.normal_update()
        if sum((x.normal for x in bm.faces), Vector()).dot(nview) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        l = bm.loops.layers.uv.new("UVMap")
        for x in bm.faces:
            for lo in x.loops: lo[l].uv = uvs[lo.vert.index]
        bm.to_mesh(ob.data); bm.free()
        return sharp(ob, 45)
    def strip(self, name, view, pts, width, mat, out=.012, res=.06):
        pts = [Vector(p) for p in pts]; d = []
        for p, q in zip(pts, pts[1:]):
            k = max(1, int((q - p).length / res)); d += [p.lerp(q, t / k) for t in range(k)]
        d.append(pts[-1])
        v, f = [], []
        for i, p in enumerate(d):
            t = (d[min(i + 1, len(d) - 1)] - d[max(i - 1, 0)]).normalized(); s = Vector((-t.y, t.x)) * width / 2
            for a, o in ((-1, -.003), (-.7, out), (.7, out), (1, -.003)):
                q = p + s * a; h, n, back = self.hit(view, q.x, q.y)
                if h is None: h, n, back = self.hit(view, p.x, p.y)
                v.append(h + n * o)
        for i in range(len(d) - 1):
            for k in range(3): f.append([i * 4 + k, i * 4 + k + 1, i * 4 + k + 5, i * 4 + k + 4])
        ob = mesh_object(name, v, f, [mat])
        bm = bmesh.new(); bm.from_mesh(ob.data); bm.normal_update()
        if sum((x.normal for x in bm.faces), Vector()).dot(self.hit(view, *d[len(d) // 2])[2]) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(ob.data); bm.free()
        return sharp(ob, 40)


def rrect(cx, cy, w, h, r, n=4, skew=0.0):
    out = []
    for qx, qy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            x = qx * (w / 2 - r) + r * math.cos(a); y = qy * (h / 2 - r) + r * math.sin(a)
            out.append((cx + x + skew * y, cy + y))
    return out


def z_at(c, y, k=2):
    ys = [s[0] for s in c["st"]]; return float(np.interp(y, ys, [s[k] for s in c["st"]]))


def furniture(c, skin, M, kind):
    st = c["st"]; front = st[-1][0]; back = st[0][0]; obs = []
    zf = z_at(c, front - .1); zbk = z_at(c, back + .1)
    van = kind == "utilitaire"; hatch = kind in ("citadine", "suv")
    wf = z_at(c, front - .12, 5)
    hz = zf - (.075 if not van else .07)
    for s in (1, -1):
        w = .36 if kind != "citadine" else .31
        cx = s * (wf - w * .47)
        out = [(cx - s * w * .5, hz - .05), (cx + s * w * .42, hz - .035), (cx + s * w * .52, hz + .075), (cx + s * .02, hz + .062), (cx - s * w * .44, hz + .025)]
        obs.append(skin.patch("phare", "F", out, M["headlight"], out=.008, res=.03))
        obs.append(skin.patch("antibrouillard", "F", rrect(s * (wf - .2), st[-3][1] + .115, .15, .07, .03), M["trim"], out=.004))
        if van or hatch:
            zz = zbk + (.0 if hatch else -.05); hh = .30 if not van else .42
            w2 = z_at(c, back + .02, 6 if van else 5)
            obs.append(skin.patch("feu", "B", rrect(s * (w2 - .10), zz - (.06 if hatch else .1), .13, hh - .06, .035), M["taillight"], out=.01, res=.03))
        else:
            w2 = z_at(c, back + .06, 5)
            out = [(s * (w2 - .40), zbk - .13), (s * (w2 - .02), zbk - .14), (s * (w2 - .015), zbk - .005), (s * (w2 - .36), zbk - .02)]
            obs.append(skin.patch("feu", "B", out, M["taillight"], out=.01, res=.03))
    # calandre, prise d'air, plaques
    obs.append(skin.patch("calandre", "F", rrect(0, hz + .005, .78 if not van else .9, .105 if kind != "suv" else .17, .04), M["grille"], out=.003, res=.05))
    obs.append(skin.patch("prise_air", "F", rrect(0, st[-3][1] + .13, 1.0, .12, .04), M["grille"], out=.002, res=.05))
    for view, z, y in (("F", st[-3][1] + .245, 1), ("B", (zbk - (.24 if not hatch else .33)) if not van else .62, -1)):
        h, n, b = skin.hit(view, 0, z)
        obs.append(box("plaque", (.52, .012, .11), h + b * .012, M["plate"]))
        ob = obs[-1]; uv = ob.data.uv_layers.new(name="UVMap")
        for l in ob.data.loops:
            co = ob.data.vertices[l.vertex_index].co - h
            uv.data[l.index].uv = ((.5 + co.x / .52 * (1 if view == "F" else -1)), .5 + (co.z) / .11)
    for view, s in (("L", 1), ("R", -1)):
        # baguette, bas de caisse, poignées
        y0, y1 = -c["wheels"][1] + c["wheel_r"] + .1, -c["wheels"][0] - c["wheel_r"] - .1
        z = st[5][1] + (st[5][2] - st[5][1]) * .30
        obs.append(skin.strip("baguette", view, [(y0, z), (y1, z)], .045, M["trim"], out=.010))
        d = [x for x in c["doors"] if x is not None]
        zb = st[5][2]
        for a, b in zip(d, d[1:]):
            h, n, bk = skin.hit(view, -(b + .13), zb - .115)
            obs.append(box("poignee", (.022, .17, .026), h + bk * .024, M["handle"], bevel=.009))
            for dy in (-.07, .07):
                obs.append(box("poignee", (.03, .022, .02), h + bk * .008 + Vector((0, dy, 0)), M["handle"], bevel=.004))
        # rétroviseur : pied + coque profilée + miroir
        ym = -(d[0] - (.16 if not van else .1)); h, n, bk = skin.hit(view, ym, zb - .02)
        p = Vector((h.x, ym, zb + .055))
        obs.append(box("retro", (.12, .05, .035), p + Vector((s * .03, 0, -.03)), M["trim"], bevel=.012))
        big = 1.55 if van else 1.0
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=1)
        for v in bm.verts:
            v.co.y = v.co.y * .075 if v.co.y < 0 else v.co.y * .012
            v.co.x *= .105; v.co.z *= .068 * big
        o = bm_object("retro", bm, [M["paint"]]); o.location = p + Vector((s * .15, 0, .02 * big)); apply(o); obs.append(o)
        obs.append(box("miroir", (.165, .006, .10 * big), p + Vector((s * .15, .014, .02 * big)), M["mirror"], bevel=.003))
    # essuie-glaces, antenne, échappement
    i = [k for k, s in enumerate(st) if "w" in s[9]][-1]
    ys = st[i + 1][0]
    for x0, x1 in ((.55, .02), (-.05, -.55)):
        pts = []
        for t in np.linspace(0, 1, 6):
            x = x0 + (x1 - x0) * t; h, n, _ = skin.hit("T", x, -(ys - .03 - .10 * t - .03))
            pts.append(h + n * .018)
        obs.append(tube("essuie", pts, .007, M["trim"], seg=5))
    h, n, _ = skin.hit("T", 0, -(st[4][0] + .12))
    obs.append(tube("antenne", [h, h + Vector((0, .10, .16))], [.006, .003], M["trim"], seg=5))
    if not van:
        obs.append(lathe("echappement", [(.03, 0), (.034, 0), (.034, .2), (.028, .2), (.028, .02)], M["chrome"], seg=12, axis="Y", pos=(-.48, -back + .02, st[2][1] + .03)))
        pass
    return obs


def interior(c, M, kind):
    st = c["st"]; obs = []
    zb = st[5][2]; fl = st[5][1] + .1
    obs.append(box("plancher", (1.5, 2.6 if c["seats"][1] is not None else 1.4, .04), (0, -.0 if c["seats"][1] is not None else -1.0, fl), M["interior"]))
    dy = c["hood"] - .28
    obs.append(box("planche", (1.5, .38, .26), (0, -dy, zb - .10), M["interior"], bevel=.06))
    obs.append(box("compteurs", (.36, .16, .09), (.38, -dy + .12, zb + .06), M["interior"], bevel=.03))
    seat = []
    def one(x, y, w=.5, k=1.0):
        up = (.30 if kind != "utilitaire" else .5) - (0 if k == 1 else .05)
        o = [box("assise", (w, .5, .16), (x, -y - .05, fl + up), M["seat"], bevel=.05, rot=(-.12, 0, 0)),
             box("dossier", (w * .96, .15, .62 * k), (x, -y + .24, fl + up + .34 * k), M["seat"], bevel=.05, rot=(-.22, 0, 0))]
        for xx in ([x] if w < .7 else [x - .4, x + .4]):
            o.append(box("tete", (.26, .10, .17 * k), (xx, -y + .30 + .04 * k, fl + up + .76 * k), M["seat"], bevel=.04, rot=(-.15, 0, 0)))
        return o
    y1, y2 = c["seats"]
    obs += one(.38, y1) + one(-.38, y1)
    if y2 is not None: obs += one(0, y2, 1.25, .8)
    # volant
    pts = [(math.cos(a) * .185, math.sin(a) * .185, 0) for a in np.linspace(0, math.tau, 20, endpoint=False)]
    v = tube("volant", pts, .014, M["trim"], seg=6, closed=True)
    hub = box("volant", (.10, .10, .03), (0, 0, 0), M["trim"], bevel=.01); b1 = box("volant", (.34, .035, .015), (0, 0, 0), M["trim"])
    v = join([v, hub, b1], "volant"); v.rotation_euler = (1.15, 0, 0); v.location = (.38, -(dy - .30), zb + .03); apply(v); obs.append(v)
    return obs


def wheel(name, r, M, kind):
    w = .205 if kind != "utilitaire" else .215
    rr = r * .66
    h = w / 2
    # pneu : flanc bombé, épaules, sculptures circonférentielles
    prof = [(rr - .012, -h * .72), (rr + .004, -h * .86), (rr + .03, -h * .97), (r * .86, -h * 1.0), (r * .955, -h * .93), (r * .992, -h * .78),
        (r, -h * .60), (r, -h * .36), (r - .008, -h * .35), (r - .008, -h * .29), (r, -h * .28), (r, -h * .04), (r - .008, -h * .03), (r - .008, h * .03), (r, h * .04),
        (r, h * .28), (r - .008, h * .29), (r - .008, h * .35), (r, h * .36), (r, h * .60), (r * .992, h * .78), (r * .955, h * .93), (r * .86, h), (rr + .03, h * .97), (rr + .004, h * .86), (rr - .012, h * .72)]
    parts = [lathe("pneu", prof, M["tyre"], seg=32, axis="X", angle=50)]
    # jante : voile extérieur côté +X
    rim = [(rr + .006, h * .84), (rr - .006, h * .87), (rr - .016, h * .80), (rr - .022, h * .55), (rr - .03, -h * .7), (rr + .004, -h * .8)]
    parts.append(lathe("jante", rim, M["rim"], seg=32, axis="X", angle=40))
    ns = {"berline": 5, "citadine": 7, "suv": 5, "utilitaire": 0}[kind]
    if ns:
        for k in range(ns):
            a = math.tau * k / ns
            for d in ((-.13, .13) if ns == 5 else (0,)):
                v = [];  t0, t1 = (.030, .020) if ns == 5 else (.045, .026)
                L = rr - .018
                for rad, half, x, th in ((.03, t0, h * .66, .03), (L * .5, (t0 + t1) / 2, h * .74, .028), (L, t1, h * .60, .035)):
                    an = a + d * (rad / L)
                    e = Vector((0, math.cos(an), math.sin(an))); t = Vector((0, -math.sin(an), math.cos(an)))
                    for sx, sy in ((x, -half * .8), (x, half * .8), (x - th, half * 1.25), (x - th, -half * 1.25)):
                        v.append(e * rad + t * sy + Vector((sx, 0, 0)))
                f = [[i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j] for i in range(2) for j in range(4)]
                parts.append(sharp(mesh_object("rayon", v, f, [M["rim"]]), 30))
        parts.append(lathe("moyeu", [(0, h * .80), (.032, h * .79), (.038, h * .72), (.062, h * .69), (.066, h * .35)], M["rim"], seg=16, axis="X"))
    else: # tôle emboutie percée
        parts.append(lathe("tole", [(0, h * .62), (.05, h * .62), (.06, h * .48), (rr * .5, h * .40), (rr * .72, h * .56), (rr - .02, h * .40)], M["rim"], seg=24, axis="X", angle=25))
        for k in range(10):
            a = math.tau * k / 10
            parts.append(lathe("trou", [(0, 0), (.016, 0)], M["trim"], seg=8, axis="X", pos=(h * .535, math.cos(a) * rr * .63, math.sin(a) * rr * .63)))
    for k in range(5):
        a = math.tau * (k + .5) / 5
        parts.append(lathe("ecrou", [(0, .012), (.007, .012), (.009, 0)], M["chrome"], seg=6, axis="X", pos=(h * .69, math.cos(a) * .047, math.sin(a) * .047)))
    parts.append(lathe("disque", [(.05, h * .1), (rr * .82, h * .1), (rr * .82, -h * .02), (.05, -h * .02)], M["disc"], seg=24, axis="X"))
    return join(parts, name)


def uv_body(ob, c):
    """UV du corps : projection par face vers 4 vues (atlas de détails 2×2), pour joints, salissures et déformations."""
    me = ob.data; uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    L, H, W = 5.4, 2.4, 2.1
    for p in me.polygons:
        n = p.normal; a = abs(n.x), abs(n.y), abs(n.z)
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if a[0] >= a[1] * .9 and a[0] >= a[2] * .8: q = (.5 - co.y / L, co.z / H); o = (0, .5)      # flancs
            elif a[2] >= a[1]: q = (.5 - co.y / L, .5 + co.x / W); o = (0, 0) if n.z > 0 else (0, 0)       # dessus
            else: q = (.5 + co.x / W, co.z / H); o = (.5, .5) if n.y < 0 else (.5, 0)                      # avant / arrière
            uv.data[li].uv = (o[0] + q[0] * .5, o[1] + q[1] * .5)


def atlas(kind, c, path):
    """Atlas de détails 2×2 (flancs, dessus, avant, arrière) : R joints de tôle, G salissures, B micro-rayures."""
    from PIL import Image, ImageDraw, ImageFilter
    N = 2048; Q = N // 2; SS = 2
    L, H, W = 5.4, 2.4, 2.1
    st = c["st"]
    seam = Image.new("L", (N * SS, N * SS), 0); d = ImageDraw.Draw(seam)
    def P(view, a, b): # a = y avant (flancs, dessus) ou x ; b = z ou x
        ox, oy, sa, sb = {"S": (0, .5, L, H), "T": (0, 0, L, W), "F": (.5, .5, W, H), "B": (.5, 0, W, H)}[view]
        u = ox + (.5 + a / sa) * .5; v = oy + ((b / sb) if view != "T" else .5 + b / sb) * .5
        return (u * N * SS, (1 - v) * N * SS)
    def line(view, pts, w=.006, val=255):
        pts = [P(view, *p) for p in pts]
        d.line(pts, fill=val, width=max(2, int(w / (L if view in "ST" else W) * Q * SS)), joint="curve")
    zs = st[5][1]; zb = st[5][2]
    top = lambda y: z_at(c, y, 3) - .10
    drs = [x for x in c["doors"] if x is not None]
    lo = zs + .075
    for a, b in zip(drs, drs[1:]):
        zb1, zb2 = z_at(c, a, 2), z_at(c, b, 2)
        rear = b == drs[-1] and kind != "utilitaire"
        ry = c["wheels"][0] + c["wheel_r"] + .11
        if rear and ry > b: # la porte arrière contourne le passage de roue
            line("S", [(a, zb1), (a, lo + .05), (a - .04, lo), (ry + .06, lo), (ry + .015, lo + .10), (ry - .05, lo + .22), (b + .02, lo + .33), (b, lo + .42), (b, zb2)])
        else:
            line("S", [(a, zb1), (a, lo + .05), (a - .04, lo), (b + .04, lo), (b, lo + .05), (b, zb2)])
    if kind == "utilitaire":
        line("S", [(.25, 2.0), (.25, lo), (-1.05, lo), (-1.05, 2.0), (.25, 2.0)]); line("S", [(-1.05, 1.14), (-2.4, 1.14)], .02, 150)
        line("B", [(0, .55), (0, 2.1)]); line("B", [(-.8, .55), (.8, .55)]); line("B", [(-.8, .55), (-.8, 2.05), (.8, 2.05), (.8, .55)])
    # aile avant / capot / pare-chocs
    fw = c["wheels"][1]; r = c["wheel_r"]
    line("S", [(fw + r + .10, zs + .30), (st[-1][0] - .1, zs + .34)]); line("S", [(c["wheels"][0] - r - .10, zs + .34), (st[0][0] + .03, zs + .36)])
    line("F", [(-.9, zs + .34), (.9, zs + .34)]); line("B", [(-.9, zs + .36), (.9, zs + .36)])
    hy = c["hood"]; fy = st[-1][0] - .16
    for s in (1, -1):
        line("T", [(hy + .02, s * (st[5][6] - .10)), (st[-3][0] - .1, s * (st[-4][6] - .10)), (fy, s * (st[-3][6] - .22))])
    line("T", [(fy, -.60), (fy + .05, 0), (fy, .60)])
    if c["trunk"]:
        t = c["trunk"]
        for s in (1, -1): line("T", [(t, s * .66), (st[1][0], s * .66)]); line("B", [(s * .64, zb + .1), (s * .64, z_at(c, st[0][0] + .1) - .30)])
        line("T", [(t, -.66), (t, .66)]); line("B", [(-.64, z_at(c, st[0][0] + .1) - .30), (.64, z_at(c, st[0][0] + .1) - .30)])
    elif kind != "utilitaire":
        zz = z_at(c, st[0][0] + .1)
        line("B", [(-.60, zz + .5), (-.60, zz - .40), (-.52, zz - .45), (.52, zz - .45), (.60, zz - .40), (.60, zz + .5)])
    fl = [(c["wheels"][0] + .06, zb - .10), (c["wheels"][0] - .10, zb - .10), (c["wheels"][0] - .10, zb - .24), (c["wheels"][0] + .06, zb - .24), (c["wheels"][0] + .06, zb - .10)]
    line("S", fl, .004) # trappe à essence
    seam = seam.resize((N, N), Image.LANCZOS)
    rng = np.random.default_rng(7)
    def noise(size, oct=5):
        o = np.zeros((size, size), np.float32); a = 1
        for k in range(oct):
            g = 4 * 2 ** k; im = Image.fromarray((rng.random((g, g)) * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
            o += a * np.asarray(im, np.float32) / 255; a *= .55
        return (o - o.min()) / (o.max() - o.min())
    n1 = noise(N, 7)
    dirt = np.zeros((N, N), np.float32); yy = 1 - (np.arange(N) + .5) / N
    for oy in (0, .5):                                                     # bas de caisse sale, projections derrière les roues
        z = np.where((yy >= oy) & (yy < oy + .5), (yy - oy) * 2 * H, 9)
        dirt = np.maximum(dirt, np.clip(1.15 - (z - zs) / .42, 0, 1)[:, None] ** 1.3)
    dirt[N // 2:, :Q] = 0
    dirt = np.clip(dirt * (.35 + n1 * 1.1), 0, 1); dirt[N // 2:, :Q] = np.clip(n1[N // 2:, :Q] - .62, 0, 1) * .5
    halo = np.asarray(seam.filter(ImageFilter.GaussianBlur(5)), np.float32) / 255
    dirt = np.clip(dirt + halo * .5 * n1, 0, 1)
    scr = noise(N, 8)
    out = np.dstack([np.asarray(seam, np.float32), dirt * 255, scr * 255]).astype(np.uint8)
    Image.fromarray(out).save(path)


def palette():
    return dict(paint=material("paint", (.30, .02, .025), .25, .3), glass=material("glass", (.05, .07, .07), .03, 0, .45), trim=material("trim", (.025, .025, .027), .55),
        chrome=material("chrome", (.8, .8, .8), .12, 1), mirror=material("mirror", (.8, .8, .85), .02, 1), handle=material("handle", (.05, .05, .055), .35),
        headlight=material("headlight", (.85, .87, .9), .08, .4), taillight=material("taillight", (.45, .01, .01), .1), grille=material("grille", (.012, .012, .013), .5),
        plate=material("plate", (.9, .9, .88), .4), interior=material("interior", (.05, .05, .055), .8), seat=material("seat", (.09, .09, .10), .9),
        tyre=material("tyre", (.022, .022, .023), .85), rim=material("rim", (.55, .56, .58), .28, .9), disc=material("disc", (.35, .34, .33), .4, .9))


def build(kind):
    c = CARS[kind]; M = palette()
    body = build_body(c, M)
    cut_arches(body, c, M)
    skin = Skin(body)
    seals(body, M)
    uv_body(body, c)
    parts = furniture(c, skin, M, kind)
    inside = interior(c, M, kind)
    sharp(body, 48)
    for p in parts: 
        if not p.data.uv_layers: p.data.uv_layers.new(name="UVMap")
    det = join(parts, "details")
    inn = join(inside, "habitacle")
    w = wheel("roue", c["wheel_r"], M, kind)
    far = []
    for o in (body, det):
        d = o.copy(); d.data = o.data.copy(); bpy.context.scene.collection.objects.link(d)
        modifier(d, "DECIMATE", ratio=.055 if o is body else .035); far.append(d)
    for y in c["wheels"]:
        for s in (1, -1):
            r = c["wheel_r"]
            far.append(lathe("roue_loin", [(0, .07), (r * .64, .07), (r, .09), (r, -.09)], None, seg=9, axis="X", pos=(0, 0, 0), mats=[M["rim"], M["tyre"]], pm=[0, 1, 1]))
            far[-1].rotation_euler = (0, 0, 0 if s > 0 else math.pi); far[-1].location = (s * c["track"], -y, r); apply(far[-1]); far[-1].data.uv_layers.new(name="UVMap")
    far = join(far, "loin"); far.hide_render = True
    return c, [body, det, inn, w, far]


if __name__ == "__main__":
    only = sys.argv[1].split(",") if len(sys.argv) > 1 else list(CARS)
    shots = sys.argv[2] if len(sys.argv) > 2 else ""
    for kind in only:
        reset(); 
        from common import _COLORS
        c, obs = build(kind)
        if shots:
            os.makedirs(os.path.join(ASSETS, "cars"), exist_ok=True)
            pth = os.path.join(ASSETS, "cars", kind + "_detail.png"); atlas(kind, c, pth)
            nt = bpy.data.materials["paint"].node_tree; ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = bpy.data.images.load(pth); ti.image.colorspace_settings.name = "Non-Color"
            sp = nt.nodes.new("ShaderNodeSeparateColor"); mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; nt.links.new(ti.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[0], mx.inputs[0])
            mx.inputs[6].default_value = (.30, .02, .025, 1); mx.inputs[7].default_value = (0, 0, 0, 1); nt.links.new(mx.outputs[2], nt.nodes["Principled BSDF"].inputs["Base Color"])
            w = obs[3]; copies = []
            for y in c["wheels"]:
                for s in (1, -1):
                    d = w.copy(); d.location = (s * c["track"], -y, c["wheel_r"]); d.rotation_euler = (0, 0, 0 if s > 0 else math.pi); bpy.context.scene.collection.objects.link(d); copies.append(d)
            w.hide_render = True
            for i, (cam, tgt) in enumerate((((3.6, -4.6, 1.5), (0, -.1, .62)), ((-3.6, 4.6, 1.7), (0, .1, .62)), ((6.6, 0, .9), (0, 0, .7)))):
                preview(f"{shots}_{kind}_{i}.png", cam, tgt, size=(800, 450), samples=10, lens=42)
            for d in copies: bpy.data.objects.remove(d)
            w.hide_render = False
        export(os.path.join(ASSETS, "cars", kind + ".glb"), obs)
        atlas(kind, c, os.path.join(ASSETS, "cars", kind + "_detail.png"))
