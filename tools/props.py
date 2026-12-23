"""Mobilier urbain, éléments de façade et arbres : un seul fichier props.glb, un objet par pièce (origine au sol).
Usage : python props.py [aperçu.png]"""
from common import *

M = {}
def mats():
    M.update(fonte=material("fonte", (.035, .045, .042), .45, .6), acier=material("acier", (.42, .43, .44), .35, .8), bois=material("bois", (.23, .13, .07), .7), verre=material("verre", (.55, .62, .62), .05, 0, .25),
        lampe=material("lampe", (1, .85, .6), .3, 0, 1, 2), noir=material("noir", (.02, .02, .021), .55), jaune=material("jaune", (.75, .50, .03), .5), vert=material("vert", (.02, .10, .06), .5), blanc=material("blanc", (.75, .74, .72), .5),
        pierre=material("pierre", (.70, .66, .57), .85), affiche=material("affiche", (.8, .8, .8), .5), terre=material("terre", (.36, .17, .10), .9), zinc=material("zinc", (.42, .44, .47), .45, .5), ecorce=material("ecorce", (.40, .37, .29), .9),
        feuilles=material("feuilles", (.12, .18, .05), .7), osier=material("osier", (.42, .27, .12), .7), vitre=material("vitre", (.03, .04, .045), .08), peinture=material("peinture", (.10, .20, .16), .45), rouge=material("rouge", (.55, .02, .02), .3), orange=material("orange", (.7, .3, .02), .3), feuvert=material("feuvert", (.02, .5, .15), .3))


def extrude(name, prof, x0, x1, mat, axis_swap=False, closed=True):
    """Profil (y, z) extrudé le long de x."""
    n = len(prof); v = [(x, y, z) for x in (x0, x1) for y, z in prof]
    f = [[k, (k + 1) % n, n + (k + 1) % n, n + k] for k in range(n if closed else n - 1)]
    if closed: f += [list(range(n))[::-1], [n + k for k in range(n)]]
    ob = mesh_object(name, v, f, [mat]); bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    return sharp(ob, 35)


def lampadaire():
    p = [lathe("l", [(.20, 0), (.20, .06), (.17, .10), (.17, .22), (.13, .30), (.12, .55), (.145, .60), (.145, .66), (.085, .78), (.072, 1.1), (.082, 1.14), (.066, 1.2), (.05, 4.7), (.07, 4.76), (.07, 4.84), (.045, 4.9), (.04, 5.6), (0, 5.62)], M["fonte"], seg=14)]
    for k in range(8):
        a = math.tau * k / 8; p.append(box("c", (.018, .03, .42), (math.cos(a) * .125, math.sin(a) * .125, .42), M["fonte"], rot=(0, 0, a)))
    pts = [(0, -t * 1.0, 5.45 + .42 * math.sin(t * math.pi * .72)) for t in np.linspace(0, 1, 12)]
    p.append(tube("b", pts, .026, M["fonte"], 8)); y = -1.0; z = pts[-1][2]
    p.append(tube("v", [(0, -.05, 4.95), (0, -.32, 5.22), (0, -.42, 5.55), (0, -.30, 5.72)], .014, M["fonte"], 6))
    p.append(lathe("h", [(0, 0), (.05, -.02), (.06, -.10), (.21, -.20), (.235, -.27), (.20, -.27)], M["fonte"], seg=16, pos=(0, y, z)))
    p.append(lathe("g", [(.195, -.26), (.19, -.33), (.12, -.43), (0, -.46)], M["lampe"], seg=14, pos=(0, y, z)))
    return join(p, "lampadaire")


def feu():
    p = [lathe("m", [(.12, 0), (.12, .10), (.07, .16), (.058, .5), (.055, 3.55), (0, 3.6)], M["fonte"], seg=12), box("c", (.30, .20, .92), (0, -.12, 2.95), M["noir"], .03), box("cp", (.18, .14, .50), (0, -.10, 1.55), M["noir"], .02)]
    for i, m in enumerate(("feuvert", "orange", "rouge")):
        z = 2.95 + (i - 1) * .29; p.append(lathe("v", [(0, 0), (.10, 0), (.105, -.01)], M[m], seg=16, axis="Y", pos=(0, -.226, z)))
        v = []; f = []
        for k in range(11):
            a = math.pi * k / 10 * 1.1 - .05 * math.pi; v += [(math.cos(a) * .115, -.215, z + math.sin(a) * .115), (math.cos(a) * .115, -.40, z + math.sin(a) * .115 - .03)]
        for k in range(10): f.append([2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2])
        o = mesh_object("vis", v, f, [M["noir"]]); modifier(o, "SOLIDIFY", thickness=.006); p.append(o)
    p.append(box("pl", (.02, .30, .22), (.0, .10, 3.3), M["blanc"], .004))
    return p


def banc():
    p = []
    for x in (-.85, .85):
        p += [tube("p", [(x, .30, 0), (x, .22, .22), (x, .16, .42), (x, .26, .62), (x, .33, .86)], .022, M["fonte"], 8), tube("p", [(x, -.26, 0), (x, -.22, .25), (x, -.20, .42), (x, .16, .42)], .022, M["fonte"], 8), tube("a", [(x, .27, .66), (x, .05, .68), (x, -.20, .64), (x, -.24, .55), (x, -.20, .43)], .018, M["fonte"], 8)]
    for i in range(6): p.append(box("l", (2.0, .058, .026), (0, -.20 + i * .072, .452), M["bois"], .008))
    for i in range(5): p.append(box("l", (2.0, .024, .062), (0, .185 + i * .030, .54 + i * .080), M["bois"], .008, rot=(-.32, 0, 0)))
    return join(p, "banc")


def poubelle():
    p = [lathe("m", [(.05, 0), (.05, 1.18), (.075, 1.2), (.075, 1.24), (0, 1.27)], M["fonte"], seg=12), lathe("c", [(.225, .98), (.235, 1.0), (.225, 1.02), (.215, 1.0), (.225, .98)], M["acier"], seg=24, pos=(0, -.28, 0)), lathe("s", [(.205, 1.01), (.20, .60), (.18, .36), (.10, .27), (0, .26)], M["verre_sac"] if "verre_sac" in M else M["vert"], seg=18, pos=(0, -.28, 0))]
    modifier(p[2], "DISPLACE", strength=.02) if False else None
    p.append(box("b", (.05, .10, .04), (0, -.08, 1.0), M["fonte"])); return join(p, "poubelle")


def potelet(): return lathe("potelet", [(.075, 0), (.075, .04), (.045, .07), (.042, .82), (.055, .85), (.055, .88), (.045, .90), (.052, .95), (.035, 1.0), (0, 1.02)], M["fonte"], seg=14)


def boite():
    p = [box("b", (.46, .32, .85), (0, 0, 1.0), M["jaune"], .05, seg=3), box("p", (.10, .10, .60), (0, 0, .30), M["noir"], .01), box("s", (.40, .30, .04), (0, 0, .02), M["noir"], .01), box("f", (.30, .02, .035), (0, -.165, 1.24), M["noir"], .004), box("e", (.26, .008, .16), (0, -.163, 1.02), M["blanc"], .002)]
    return join(p, "boite_lettres")


def horodateur():
    return join([box("c", (.30, .22, 1.45), (0, 0, .73), M["noir"], .04, seg=3), box("e", (.18, .01, .12), (0, -.112, 1.22), M["vitre"], .004), box("p", (.20, .008, .25), (0, -.112, .85), M["blanc"], .002), box("s", (.34, .20, .02), (0, .0, 1.62), M["vitre"], .005, rot=(.4, 0, 0)), lathe("m", [(.02, 1.4), (.02, 1.62)], M["acier"], seg=8)], "horodateur")


def armoire(): return join([box("c", (1.1, .38, 1.25), (0, 0, .70), M["vert"], .02), box("s", (1.14, .42, .08), (0, 0, .04), M["pierre"], .01), box("t", (1.16, .44, .04), (0, 0, 1.34), M["vert"], .01), box("j", (.008, .39, 1.15), (0, -.002, .70), M["noir"]), box("p", (.03, .03, .16), (.06, -.195, .75), M["acier"], .005)], "armoire")


def abribus():
    p = []
    for x in (-1.9, 1.9):
        for y in (-.1, .62): p.append(box("m", (.07, .07, 2.35), (x, y, 1.18), M["fonte"], .01))
    p += [box("t", (4.2, 1.55, .09), (0, -.05, 2.42), M["fonte"], .03), box("l", (4.0, 1.3, .015), (0, -.05, 2.365), M["blanc"]), box("n", (3.9, .02, .14), (0, -.825, 2.42), M["lampe"], .003)]
    for x in (-1.26, 0, 1.26): p.append(box("v", (1.22, .012, 1.85), (x, .62, 1.22), M["verre"]))
    p += [box("b", (2.4, .34, .05), (.4, .36, .50), M["acier"], .012), box("b1", (.05, .30, .48), (-.5, .36, .24), M["fonte"]), box("b2", (.05, .30, .48), (1.3, .36, .24), M["fonte"]), box("c", (.16, 1.2, 1.95), (-1.98, -.02, 1.15), M["fonte"], .03)]
    a = box("aff", (.012, 1.05, 1.62), (-2.068, -.02, 1.2), M["affiche"]); b = box("aff", (.012, 1.05, 1.62), (-1.892, -.02, 1.2), M["affiche"]); p += [uvbox(a, 1), uvbox(b, 1), lathe("p", [(.05, 0), (.045, 2.9), (0, 2.9)], M["fonte"], seg=10, pos=(2.3, -.6, 0)), box("pl", (.04, .45, .45), (2.3, -.6, 2.7), M["blanc"], .01)]
    return join(p, "abribus")


def uvbox(o, ax):
    """UV 0..1 sur le plan dominant (affiches, enseignes)."""
    co = np.array([v.co for v in o.data.vertices]); lo, hi = co.min(0), co.max(0); u = o.data.uv_layers.new(name="UVMap")
    for f in o.data.polygons:
        flip = f.normal.x < 0 if ax == 1 else f.normal.y > 0 # texte à l'endroit des deux côtés
        for l in f.loop_indices: c = co[o.data.loops[l].vertex_index]; x = (c[ax] - lo[ax]) / (hi[ax] - lo[ax]); u.data[l].uv = (1 - x if flip else x, (c[2] - lo[2]) / (hi[2] - lo[2]))
    return o


def morris():
    p = [lathe("s", [(.78, 0), (.78, .12), (.70, .18), (.70, .42), (.74, .46), (.74, .52), (.64, .56)], M["vert"], seg=28), lathe("t", [(.64, 2.85), (.78, 2.90), (.86, 2.98), (.86, 3.10), (.80, 3.14), (.74, 3.30), (.55, 3.62), (.25, 3.85), (.10, 3.92), (.07, 4.05), (.10, 4.12), (.05, 4.25), (0, 4.32)], M["vert"], seg=28)]
    c = lathe("a", [(.63, .56), (.63, 2.86)], M["affiche"], seg=32); u = c.data.uv_layers.new(name="UVMap")
    for f in c.data.polygons:
        ctr = math.atan2(f.center.y, f.center.x)
        for l in f.loop_indices:
            v = c.data.vertices[c.data.loops[l].vertex_index].co; a = math.atan2(v.y, v.x); a += math.tau if a - ctr < -math.pi else (-math.tau if a - ctr > math.pi else 0); u.data[l].uv = (a / math.tau * 4, (v.z - .56) / 2.3)
    p.append(c)
    for k in range(4): a = math.tau * k / 4; p.append(box("r", (.05, .05, 2.3), (math.cos(a) * .645, math.sin(a) * .645, 1.71), M["vert"], .01, rot=(0, 0, a)))
    return join(p, "morris")


def chaise(at, rot):
    p = [lathe("a", [(0, .455), (.20, .455), (.205, .44), (.195, .43)], M["osier"], seg=16)]
    for sx in (-1, 1): p += [tube("p", [(sx * .16, -.16, 0), (sx * .15, -.14, .44)], .011, M["bois"], 6), tube("p", [(sx * .17, .20, 0), (sx * .155, .16, .44), (sx * .165, .20, .70), (sx * .12, .23, .88), (0, .24, .93)], .011, M["bois"], 6), tube("ac", [(sx * .165, .19, .68), (sx * .21, .02, .67), (sx * .18, -.12, .60), (sx * .15, -.14, .44)], .010, M["bois"], 6)]
    b = box("d", (.29, .010, .30), (0, .205, .74), M["osier"], .003, rot=(-.14, 0, 0)); p.append(b); o = join(p, "ch"); o.location = at; o.rotation_euler = (0, 0, rot); apply(o); return o


def terrasse():
    p = [lathe("t", [(0, .735), (.29, .735), (.30, .725), (.30, .712), (.03, .70), (.025, .10), (.05, .07), (.20, .03), (.21, 0)], M["fonte"], seg=24), lathe("m", [(0, .738), (.275, .738)], M["blanc"], seg=24), chaise((-.62, 0, 0), math.pi / 2), chaise((.62, .06, 0), -math.pi / 2 + .2)]
    p += [lathe("tasse", [(.055, .74), (.06, .746), (.02, .748), (.028, .755), (.036, .80), (.032, .80), (.02, .76), (0, .76)], M["blanc"], seg=12, pos=(.12, -.06, 0)), lathe("carafe", [(.04, .74), (.045, .80), (.02, .90), (.028, .94)], M["verre"], seg=12, pos=(-.10, .08, 0))]
    return join(p, "terrasse")


def scooter():
    P = M["peinture"]; p = []
    for y in (-.62, .60): p += [lathe("r", [(.12, -.05), (.20, -.055), (.225, -.03), (.23, 0), (.225, .03), (.20, .055), (.12, .05)], M["noir"], seg=20, axis="X", pos=(0, y, .23)), lathe("j", [(0, .03), (.12, .045), (.13, .05), (.13, -.05), (.12, -.045), (0, -.03)], M["acier"], seg=16, axis="X", pos=(0, y, .23))]
    p += [box("pl", (.30, .50, .06), (0, -.08, .30), P, .02), box("av", (.36, .10, .62), (0, -.43, .62), P, .045, rot=(.28, 0, 0), seg=3), box("ga", (.17, .36, .06), (0, -.62, .49), P, .028), box("co", (.32, .72, .34), (0, .42, .56), P, .09, seg=3), box("se", (.27, .68, .11), (0, .40, .78), M["noir"], .045, seg=3), box("ph", (.18, .10, .13), (0, -.56, .92), P, .04), lathe("op", [(0, 0), (.06, 0)], M["blanc"], seg=12, axis="Y", pos=(0, -.615, .92)), tube("gui", [(-.34, -.36, 1.02), (-.12, -.46, 1.0), (.12, -.46, 1.0), (.34, -.36, 1.02)], .015, M["noir"], 8), tube("fo", [(0, -.62, .24), (0, -.48, .85)], .024, M["acier"], 8), box("fe", (.20, .03, .07), (0, .79, .64), M["rouge"], .01), box("im", (.17, .01, .12), (0, .80, .48), M["blanc"], .002), tube("ec", [(.17, .25, .24), (.18, .72, .28)], .045, M["acier"], 10), tube("be", [(-.10, .05, .26), (-.20, .10, .01)], .012, M["acier"], 6)]
    for s in (-1, 1): p += [tube("tr", [(s * .22, -.40, 1.02), (s * .28, -.42, 1.16)], .007, M["noir"], 5), lathe("mi", [(0, .012), (.05, .010), (.055, 0), (0, -.01)], M["noir"], seg=12, axis="Y", pos=(s * .29, -.42, 1.20))]
    o = join(p, "scooter"); o.rotation_euler = (0, .10, 0); apply(o); return o


# --- Éléments de façade : modules de 1 m de large (x), saillie vers -y -------------------------------------------
def garde_corps():
    """Fonte ouvragée, module de 1 m × 0,95 m ; répété des milliers de fois : barreaux et anneaux à 4 pans."""
    p = [box("h", (1.0, .05, .035), (0, 0, .95), M["fonte"]), box("b", (1.0, .025, .025), (0, 0, .09), M["fonte"]), box("m", (1.0, .02, .02), (0, 0, .80), M["fonte"])]
    for i in range(8): p.append(box("v", (.014, .014, .86), (-.4375 + i * .125, 0, .51), M["fonte"]))
    for i in range(4):
        x = -.375 + i * .25
        for r1, r2 in ((.055, .15), ): 
            n = 8; v = []; f = []
            for k in range(n):
                a = math.tau * k / n
                for q in (1, .72): v += [(x + r1 * q * math.cos(a), -.004, .44 + r2 * q * math.sin(a)), (x + r1 * q * math.cos(a), .004, .44 + r2 * q * math.sin(a))]
            for k in range(n): a, b = k * 4, (k + 1) % n * 4; f += [[a, b, b + 2, a + 2], [a + 1, a + 3, b + 3, b + 1]]
            p.append(mesh_object("o", v, f, [M["fonte"]], smooth=False))
    return join(p, "garde_corps")


CORNICHE = [(0, 0), (-.06, 0), (-.06, .05), (-.10, .07), (-.10, .12), (-.17, .20), (-.20, .22), (-.36, .24), (-.36, .34), (-.40, .36), (-.46, .44), (-.48, .46), (-.48, .52), (0, .56)]
def corniche():
    p = [extrude("c", CORNICHE, -.5, .5, M["pierre"])]
    for i in range(3): p.append(box("mod", (.13, .17, .11), (-.333 + i * .333, -.26, .17), M["pierre"]))
    return join(p, "corniche")
def bandeau(): return extrude("bandeau", [(0, 0), (-.04, .01), (-.05, .05), (-.10, .08), (-.12, .10), (-.12, .15), (-.10, .17), (0, .19)], -.5, .5, M["pierre"])
def balcon():
    p = [extrude("d", [(0, 0), (-.60, 0), (-.62, .03), (-.66, .05), (-.66, .11), (-.64, .14), (0, .16)], -.5, .5, M["pierre"])]
    p.append(extrude("k", [(0, -.42), (-.08, -.40), (-.13, -.28), (-.20, -.22), (-.42, -.14), (-.50, -.06), (-.50, 0), (0, 0)], -.09, .09, M["pierre"])); return join(p, "balcon")


def encadrement():
    """Chambranle mouluré autour d'une baie unitaire : x -0,5..0,5 ; z 0..1 ; étiré par instance, donc sections fines."""
    w = .085; p = []
    for s in (-1, 1): p += [box("m", (w, .07, 1.0), (s * (.5 + w / 2), -.035, .5), M["pierre"]), box("m2", (w * .4, .10, 1.0), (s * (.5 + w * .85), -.05, .5), M["pierre"])]
    p += [extrude("l", [(0, 1.0), (-.08, 1.0), (-.08, 1.05), (-.13, 1.075), (-.17, 1.085), (-.17, 1.105), (0, 1.115)], -.62, .62, M["pierre"]), extrude("a", [(0, -.045), (-.12, -.04), (-.14, -.03), (-.14, -.008), (-.11, 0), (0, 0)], -.60, .60, M["pierre"])]
    return join(p, "encadrement")


def lucarne():
    p = []
    for s in (-1, 1): p.append(box("j", (.17, 1.3, 1.55), (s * .52, .62, .775), M["pierre"]))
    p += [extrude("f", [(.02, 1.55), (-.10, 1.55), (-.14, 1.60), (-.14, 1.68), (1.35, 1.68), (1.35, 1.55)], -.70, .70, M["pierre"]), box("v", (.88, .04, 1.42), (0, .14, .80), M["vitre"]), box("ap", (1.25, .22, .09), (0, -.03, .045), M["pierre"])]
    for a in ((.045, .06, 1.42, 0, .80), (.88, .06, .045, 0, 1.18)): p.append(box("ch", a[:3], (a[3], .115, a[4]), M["blanc"]))
    for s in (-1, 1): p.append(box("ch", (.055, .06, 1.42), (s * .41, .115, .80), M["blanc"]))
    n = 13; pts = [(.74 * math.cos(math.pi * i / (n - 1)), 1.68 + .36 * math.sin(math.pi * i / (n - 1))) for i in range(n)]
    v = [(x, y, z) for y in (-.16, 1.7) for x, z in pts]; f = [[i, i + 1, n + i + 1, n + i] for i in range(n - 1)] + [list(range(n)), [n + i for i in range(n)][::-1]]
    o = mesh_object("t", v, f, [M["zinc"]]); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); p.append(sharp(o, 40)); return join(p, "lucarne")


def souche():
    p = [box("c", (.62, 1.5, 2.6), (0, 0, 1.3), M["terre"]), box("k", (.76, 1.64, .12), (0, 0, 2.55), M["pierre"]), box("k2", (.70, 1.58, .06), (0, 0, 2.42), M["pierre"])]
    for i in range(5): p.append(lathe("mi", [(.10, 0), (.078, .42), (.097, .45), (.097, .50), (.06, .48)], M["terre"], seg=6, pos=(0, -.58 + i * .29, 2.61)))
    return join(p, "souche")


def antenne():
    p = [tube("m", [(0, 0, 0), (0, 0, 2.6)], .018, M["acier"], 6), tube("b", [(-.55, 0, 2.35), (.55, 0, 2.35)], .012, M["acier"], 5)]
    for i in range(8): x = -.5 + i * .14; p.append(tube("e", [(x, -.28 + i * .02, 2.35), (x, .28 - i * .02, 2.35)], .006, M["acier"], 4))
    p.append(lathe("pa", [(0, .06), (.18, .03), (.32, -.04), (.33, -.04), (.18, .02), (0, .05)], M["blanc"], seg=18, axis="Y", pos=(.06, -.10, 1.5))); return join(p, "antenne")


def clim(): return join([box("c", (1.3, .7, 1.05), (0, 0, .58), M["blanc"], .03), box("p", (1.1, .5, .08), (0, 0, .04), M["noir"]), lathe("g", [(.36, .01), (.40, .02), (.40, -.03)], M["noir"], seg=20, pos=(0, 0, 1.105)), lathe("f", [(0, .004), (.36, .004)], M["noir"], seg=20, pos=(0, 0, 1.105))] + [box("l", (1.18, .012, .02), (0, -.352, .28 + i * .075), M["noir"]) for i in range(9)], "clim")


def porte():
    """Porte cochère à deux vantaux, imposte vitrée ; 1,9 m × 3,2 m."""
    p = [box("f", (1.9, .08, 2.45), (0, .10, 1.225), M["peinture"]), box("i", (1.9, .04, .72), (0, .12, 2.84), M["vitre"]), box("t", (1.9, .14, .10), (0, .06, 2.48), M["peinture"]), box("n", (.05, .12, 2.45), (0, .05, 1.225), M["peinture"])]
    for s in (-1, 1):
        for z, h in ((.45, .62), (1.15, .55), (1.93, .82)): p += [box("p", (.66, .05, h), (s * .48, .055, z), M["peinture"]), box("p2", (.50, .05, h - .16), (s * .48, .035, z), M["peinture"])]
        p.append(lathe("b", [(0, .05), (.035, .045), (.04, .02), (.018, 0)], M["jaune"], seg=10, axis="Y", pos=(s * .12, .03, 1.15))); p.append(box("mo", (.16, .16, 3.3), (s * 1.03, .0, 1.65), M["pierre"]))
    for i in range(5): p.append(tube("fe", [(-.7 + i * .35, .09, 2.55), (-.7 + i * .35, .09, 3.18)], .012, M["fonte"], 5))
    p.append(extrude("li", [(.08, 3.22), (-.08, 3.22), (-.16, 3.32), (-.16, 3.40), (.08, 3.44)], -1.2, 1.2, M["pierre"])); return join(p, "porte")


def store():
    """Store banne avec lambrequin, module de 1 m, projection 1,3 m."""
    n = 8; pts = [(-1.3 * t, -.55 * t - .04 * math.sin(t * math.pi)) for t in np.linspace(0, 1, n)] + [(-1.31, -.80)]; o = extrude("store", pts, -.5, .5, M["toile"], closed=False); u = o.data.uv_layers.new(name="UVMap")
    for l in o.data.loops: c = o.data.vertices[l.vertex_index].co; u.data[l.index].uv = (c.x + .5, -c.y / 1.3)
    return modifier(o, "SOLIDIFY", thickness=.008)


# --- Platane : charpente ramifiée récursive, rameaux en cartes de feuilles ------------------------------------------
def arbre(name, seed, leaves, seg):
    r = np.random.default_rng(seed); parts = []; tips = []
    def branch(p, d, L, R, lvl):
        pts = [p]; n = 5 if lvl == 0 else 4; q = Vector(p); dd = Vector(d).normalized(); rad = [R * (1.25 if lvl == 0 else 1)]
        for i in range(n):
            dd = (dd + Vector(r.normal(0, .10 if lvl else .035, 3)) + Vector((0, 0, .06 * lvl))).normalized(); q = q + dd * L / n; pts.append(tuple(q)); rad.append(R * (1 - (i + 1) / n * (.30 if lvl == 0 else .55)))
        parts.append(tube("b", pts, rad, M["ecorce"], max(4, seg - lvl * 2)))
        if lvl >= 2: tips.extend((Vector(x), dd) for x in pts[1:]); 
        if lvl < 3:
            k = (5, 4, 3)[lvl]
            for i in range(k):
                a = math.tau * (i + r.random() * .6) / k; o = dd.orthogonal().normalized(); o = Matrix.Rotation(a, 3, dd) @ o; t = (dd * (.75 if lvl == 0 else .8) + o * r.uniform(.65, .95)).normalized()
                j = len(pts) - 1 if lvl == 0 else int(r.integers(2, len(pts))); branch(pts[j], t, L * ((.62, .66, .60)[lvl]) * r.uniform(.85, 1.12), rad[j] * (.62 if lvl == 0 else .70), lvl + 1)
    branch((0, 0, -.1), (0, 0, 1), 3.9, .17, 0)
    c = sum((t for t, _ in tips), Vector()) / len(tips); v, f, uv, nn = [], [], [], []
    for i in range(leaves):
        t, d = tips[int(r.integers(len(tips)))]; t = t + Vector(r.normal(0, .22, 3)); out = (t - c); out = (out.normalized() + Vector(r.normal(0, .45, 3)) + Vector((0, 0, .1))).normalized(); s = r.uniform(.50, .85) * (1 if leaves > 300 else 1.75)
        side = out.cross(Vector(r.normal(0, 1, 3))).normalized(); nrm = out.cross(side).normalized(); b = len(v); q = int(r.integers(4)); ox, oy = q % 2 * .5, q // 2 * .5
        for k, (x, y) in enumerate(((-.5, 0), (.5, 0), (.5, .55), (-.5, .55), (.5, 1.05), (-.5, 1.05))):
            v.append(t + side * x * s * 1.5 + out * (y - .25) * s * 1.6 - nrm * (.18 * s * y * y)); uv.append((ox + (x + .5) * .5, oy + min(y / 1.05, 1) * .5)); nn.append(((v[-1] - c).normalized() * .8 + Vector((0, 0, .35))).normalized())
        f += [[b, b + 1, b + 2, b + 3], [b + 3, b + 2, b + 4, b + 5]]
    lo = mesh_object("f", v, f, [M["feuilles"]]); u = lo.data.uv_layers.new(name="UVMap")
    for l in lo.data.loops: u.data[l.index].uv = uv[l.vertex_index]
    lo.data.normals_split_custom_set_from_vertices([tuple(x) for x in nn]); lo.data.update()
    tr = join(parts, name + "_bois"); u = tr.data.uv_layers.new(name="UVMap")
    lo.name = lo.data.name = name + "_feuilles"; return [tr, lo]


# --- Cités, pavillons et signes distinctifs des villes ------------------------------------------------
def loggia_dalle():
    """Balcon filant de barre : dalle, joue et retour ; module 3 m × 2,8 m."""
    return join([box("d", (3.0, 1.30, .17), (0, -.65, .085), M["blanc"]), box("j", (.12, 1.30, 2.63), (-1.44, -.65, 1.485), M["blanc"])], "loggia_dalle")


def loggia_garde():
    p = [box("g", (2.86, .05, .74), (.05, -1.27, .60), M["blanc"]), box("m", (2.88, .07, .05), (.05, -1.27, 1.06), M["blanc"])]
    for x in (-1.3, 1.4): p.append(box("p", (.04, .04, 1.0), (x, -1.24, .60), M["blanc"]))
    return join(p, "loggia_garde")


def parabole():
    d = lathe("d", [(0, .10), (.16, .085), (.30, .03), (.36, 0), (.365, -.01), (.30, .01), (0, .08)], M["blanc"], seg=18, axis="Y", pos=(0, -.42, .35))
    return join([d, tube("b", [(0, 0, 0), (0, -.25, .02), (0, -.33, .33)], .02, M["acier"], 6), tube("l", [(0, -.35, .05), (0, -.80, .28)], .012, M["acier"], 5), box("t", (.07, .10, .07), (0, -.82, .30), M["noir"], .01)], "parabole")


def linge():
    r = np.random.default_rng(4); p = [tube("f", [(-1.3, 0, 1.0), (0, 0, .97), (1.3, 0, 1.0)], .006, M["acier"], 4)]; x = -1.15
    for m in ("blanc", "drap_bleu", "drap_rouge", "blanc", "drap_ocre"):
        w = r.uniform(.28, .55); h = r.uniform(.45, .85); n = 6; v = []; f = []
        for j in range(3):
            for i in range(n + 1): v.append((x + w * i / n, .035 * math.sin(i * 2.1 + j) * j, .985 - h * j / 2))
        for j in range(2):
            for i in range(n): a = j * (n + 1) + i; f.append([a, a + 1, a + n + 2, a + n + 1])
        o = mesh_object("d", v, f, [material("linge_blanc" if m == "blanc" else m, {"blanc": (.75, .75, .73), "drap_bleu": (.10, .17, .36), "drap_rouge": (.42, .06, .06), "drap_ocre": (.55, .38, .16)}[m], .9)]); modifier(o, "SOLIDIFY", thickness=.004); p.append(o); x += w + .05
    return join(p, "linge")


def hall():
    """Entrée d'immeuble : auvent béton, porte vitrée, interphone, boîtes aux lettres devinées derrière la vitre."""
    p = [box("a", (4.2, 2.1, .22), (0, -1.05, 2.75), M["blanc"], .02), box("f", (3.6, .06, 2.64), (0, -.02, 1.32), M["vitre"]), box("s", (4.2, 2.1, .10), (0, -1.05, .05), M["blanc"], .01)]
    for x in (-1.8, -.6, .6, 1.8): p.append(box("m", (.07, .10, 2.64), (x, -.05, 1.32), M["acier"], .006))
    for z in (.10, 2.10, 2.60): p.append(box("t", (3.6, .10, .07), (0, -.05, z), M["acier"], .006))
    for x in (-1.95, 1.95): p.append(box("po", (.20, .20, 2.64), (x, -1.9, 1.32), M["blanc"], .02))
    p += [box("i", (.22, .05, .42), (-1.2, -.10, 1.35), M["acier"], .01), tube("b", [(.35, -.10, .85), (.35, -.14, .85), (.35, -.14, 1.45), (.35, -.10, 1.45)], .016, M["acier"], 6), box("l", (.5, .18, .06), (0, -.9, 2.62), M["lampe"], .01)]
    return join(p, "hall")


def jeu():
    """Aire de jeux : tour, toboggan, filet, balançoire, sur sol souple."""
    rg = material("jeu_rouge", (.50, .05, .04), .45); bl = material("jeu_bleu", (.03, .16, .42), .45); sol = material("sol_souple", (.28, .11, .07), .95)
    p = [box("s", (9.0, 6.0, .04), (0, 0, .02), sol)]
    for x in (-2.6, -1.2):
        for y in (-.7, .7): p.append(box("m", (.10, .10, 2.6), (x, y, 1.3), M["bois"], .01))
    p += [box("pl", (1.5, 1.5, .08), (-1.9, 0, 1.3), M["bois"], .01), extrude("t", [(-1.0, 2.55), (0, 3.2), (1.0, 2.55), (0, 3.12)], -2.8, -1.0, rg), box("g", (1.4, .05, .7), (-1.9, .72, 1.75), bl, .01), box("g", (1.4, .05, .7), (-1.9, -.72, 1.75), M["jaune"], .01)]
    p.append(extrude("to", [(-.32, .0), (.32, .0), (.32, .22), (.28, .22), (.28, .04), (-.28, .04), (-.28, .22), (-.32, .22)], 0, 2.7, rg)); o = p[-1]; o.rotation_euler = (0, .50, 0); o.location = (-1.15, 0, 1.32); apply(o)
    for k in range(5): p.append(tube("e", [(-2.75, -.5, .25 + k * .24), (-2.75, .5, .25 + k * .24)], .02, M["acier"], 5))
    for x in (2.0, 4.2):
        for s in (-1, 1): p.append(tube("b", [(x, s * .9, 0), (x, 0, 2.3)], .045, bl, 8))
    p.append(tube("h", [(1.9, 0, 2.3), (4.3, 0, 2.3)], .045, bl, 8))
    for x in (2.65, 3.55):
        for s in (-1, 1): p.append(tube("c", [(x + s * .2, 0, 2.28), (x + s * .2, 0, .52)], .008, M["acier"], 4))
        p.append(box("as", (.46, .20, .04), (x, 0, .50), M["noir"], .01))
    return join(p, "jeu")


def but():
    """City-stade : but de hand surmonté d'un panier de basket."""
    p = [box("t", (3.2, .10, .10), (0, 0, 2.05), M["blanc"]), box("p", (1.3, .05, .9), (0, -.10, 3.2), M["blanc"], .01), box("c", (.60, .055, .04), (0, -.105, 2.98), M["jaune"]), box("c", (.60, .055, .04), (0, -.105, 3.40), M["jaune"])]
    for s in (-1, 1): p += [box("m", (.10, .10, 2.05), (s * 1.55, 0, 1.03), M["blanc"]), box("mm", (.09, .09, 3.3), (s * .5, .12, 1.65), M["acier"])]
    ring = [(.23 * math.cos(a), -.42 + .23 * math.sin(a), 2.95) for a in np.linspace(0, math.tau, 13)[:-1]]
    p.append(tube("a", ring, .012, material("cercle", (.65, .16, .02), .4), 5, closed=True))
    for i in range(9): p.append(box("f", (.02, .02, 2.0), (-1.4 + i * .35, .55, 1.0), M["acier"]))
    for i in range(5): p.append(box("f", (3.1, .02, .02), (0, .55, .2 + i * .42), M["acier"]))
    return join(p, "but")


def grille():
    """Clôture de city-stade, module de 2 m × 3 m."""
    p = [box("p", (.08, .08, 3.0), (-1, 0, 1.5), M["vert"])] + [box("h", (2.0, .04, .05), (0, 0, z), M["vert"]) for z in (.12, 1.1, 2.0, 2.95)]
    for i in range(12): p.append(box("v", (.018, .018, 2.9), (-.92 + i * .165, 0, 1.5), M["vert"]))
    return join(p, "grille")


def conteneur():
    p = [box("c", (1.30, .95, .95), (0, 0, .68), M["vert"], .05), box("l", (1.36, 1.02, .16), (0, .01, 1.22), M["jaune"], .06), tube("b", [(-.55, -.56, 1.1), (.55, -.56, 1.1)], .02, M["noir"], 6)]
    for x in (-.5, .5):
        for y in (-.35, .35): p.append(lathe("r", [(0, -.03), (.10, -.03), (.10, .03), (0, .03)], M["noir"], seg=12, axis="X", pos=(x, y, .10)))
    return join(p, "conteneur")


def haie():
    """Haie taillée de 1 m : cœur sombre et feuillage en cartes."""
    r = np.random.default_rng(11); core = box("c", (1.0, .55, 1.30), (0, 0, .65), M["feuilles_coeur"]); v, f, uv, nn = [], [], [], []
    for i in range(110):
        s = int(r.integers(5)); x = r.uniform(-.5, .5); y = r.uniform(-.28, .28); z = r.uniform(.08, 1.32)
        n = Vector(((0, -1, 0), (0, 1, 0), (0, 0, 1), (0, -1, 0), (0, 1, 0))[s]); c = Vector((x, -.28, z)) if s in (0, 3) else (Vector((x, .28, z)) if s in (1, 4) else Vector((x, y, 1.32)))
        n = (n + Vector(r.normal(0, .35, 3))).normalized(); t = n.cross(Vector(r.normal(0, 1, 3))).normalized(); b = n.cross(t); w = r.uniform(.15, .24); k = len(v); q = int(r.integers(4))
        for a, d in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v.append(c + t * a * w + b * d * w + n * r.uniform(.0, .05)); uv.append(((q % 2 + (a + 1) / 2) * .5, (q // 2 + (d + 1) / 2) * .5)); nn.append((n * .7 + Vector((0, 0, .5))).normalized())
        f.append([k, k + 1, k + 2, k + 3])
    lo = mesh_object("f", v, f, [M["feuilles"]]); u = lo.data.uv_layers.new(name="UVMap")
    for l in lo.data.loops: u.data[l.index].uv = uv[l.vertex_index]
    lo.data.normals_split_custom_set_from_vertices([tuple(x) for x in nn]); core.data.uv_layers.new(name="UVMap"); return join([lo, core], "haie")


def boite_pav(): return join([box("p", (.07, .07, 1.05), (0, 0, .52), M["bois"]), box("b", (.34, .26, .30), (0, 0, 1.18), M["vert"], .02), box("f", (.24, .01, .035), (0, -.132, 1.25), M["noir"])], "boite_pav")


def garage():
    p = [box("f", (2.5, .06, 2.15), (0, 0, 1.075), M["blanc"])] + [box("l", (2.4, .03, .46), (0, -.04, .28 + i * .52), M["blanc"], .012) for i in range(4)]
    for s in (-1, 1): p.append(box("m", (.10, .12, 2.25), (s * 1.28, -.02, 1.12), M["blanc"], .01))
    return join(p + [box("t", (2.66, .12, .10), (0, -.02, 2.22), M["blanc"], .01), box("p", (.18, .04, .04), (0, -.07, .95), M["noir"], .01)], "garage")


def porte_pav():
    p = [box("d", (.96, .06, 2.12), (0, -.02, 1.21), M["peinture"], .01), box("v", (.22, .07, 1.1), (.18, -.025, 1.55), M["vitre"]), box("m", (1.5, 1.1, .15), (0, -.55, .075), M["pierre"], .01), box("m2", (1.8, 1.45, .07), (0, -.7, .035), M["pierre"], .01), extrude("a", [(0, 2.62), (-1.15, 2.42), (-1.15, 2.48), (0, 2.70)], -.95, .95, M["zinc"]), lathe("l", [(0, 0), (.06, .02), (.06, .16), (0, .18)], M["lampe"], seg=10, pos=(.75, -.10, 1.9)), box("po", (.03, .06, .14), (-.36, -.07, 1.15), M["acier"], .006)]
    for s in (-1, 1): p.append(box("c", (.09, .09, 2.22), (s * .53, -.02, 1.26), M["blanc"], .01))
    p.append(box("c", (1.15, .09, .09), (0, -.02, 2.33), M["blanc"], .01)); return join(p, "porte_pav")


def volet():
    """Paire de volets ouverts pour une baie de 1 × 1 (mise à l'échelle par le jeu)."""
    p = []
    for s in (-1, 1):
        x = s * .77; p += [box("c", (.50, .035, 1.0), (x, -.02, .5), M["peinture"])] + [box("t", (.50, .025, .07), (x, -.045, z), M["peinture"]) for z in (.04, .50, .96)] + [box("m", (.05, .025, 1.0), (x + k * .225, -.045, .5), M["peinture"]) for k in (-1, 1)]
        p += [box("l", (.40, .02, .05), (x, -.043, .13 + i * .105), M["peinture"], rot=(.5, 0, 0)) for i in range(8)]
    return join(p, "volet")


def texte(txt, size, mat, pos, depth=.012, rot=(math.pi / 2, 0, 0)):
    c = bpy.data.curves.new("txt", "FONT"); c.body = txt; c.size = size; c.extrude = depth; c.align_x = "CENTER"; c.align_y = "CENTER"; c.resolution_u = 2
    o = bpy.data.objects.new("txt", c); bpy.context.scene.collection.objects.link(o); active(o); bpy.ops.object.convert(target="MESH"); o = bpy.context.object
    o.data.materials.clear(); o.data.materials.append(mat); o.location = pos; o.rotation_euler = rot; apply(o); return o


def metro():
    """Bouche de métro parisienne : trémie, garde-corps ajouré, deux mâts à lampe ambrée et plaque."""
    p = [box("t", (2.7, 5.0, .012), (0, 0, .012), M["noir"])]
    for i in range(9): p.append(box("m", (2.5, .30, .012), (0, 2.1 - i * .46, .022 - i * .0003), material("marche%d" % i, tuple([.30 * (1 - i / 9.5)] * 3), .9)))
    for x in (-1.42, 1.42): p += [box("s", (.22, 5.2, .22), (x, 0, .11), M["pierre"], .02), box("h", (.07, 5.1, .06), (x, 0, 1.12), M["peinture"], .015)] + [tube("b", [(x, -2.4 + i * .40, .2), (x + .05, -2.4 + i * .40 + .1, .65), (x, -2.4 + i * .40, 1.1)], .018, M["peinture"], 5) for i in range(13)]
    p += [box("s", (3.06, .22, .22), (0, -2.6, .11), M["pierre"], .02), box("h", (2.9, .07, .06), (0, -2.6, 1.12), M["peinture"], .015)] + [tube("b", [(-1.3 + i * .325, -2.6, .2), (-1.3 + i * .325 + .06, -2.6, .65), (-1.3 + i * .325, -2.6, 1.1)], .018, M["peinture"], 5) for i in range(9)]
    for s in (-1, 1):
        a = [(s * 1.42, 2.5, 0), (s * 1.45, 2.5, 1.4), (s * 1.42, 2.5, 2.6), (s * 1.30, 2.5, 3.4), (s * 1.05, 2.45, 3.85), (s * .85, 2.35, 3.78)]
        p += [tube("m", a, [.10, .06, .05, .045, .04, .03], M["peinture"], 8), lathe("l", [(0, -.20), (.09, -.16), (.13, -.02), (.09, .10), (0, .14)], M["lampe"], seg=12, pos=(s * .85, 2.35, 3.66))]
    p += [box("pl", (2.5, .07, .50), (0, 2.5, 3.02), M["peinture"], .02), box("pl2", (2.36, .09, .38), (0, 2.5, 3.02), material("fond_metro", (.55, .47, .28), .6), .01)]
    for r in (0, 1): p.append(texte("METROPOLITAIN", .27, M["peinture"], (0, 2.5 + (.055 if r else -.055), 3.02), .004, (math.pi / 2, 0, math.pi * r)))
    return join(p, "metro")


def kiosque():
    p = [lathe("b", [(1.35, 0), (1.35, .12), (1.25, .16), (1.25, 2.5), (1.55, 2.6), (1.58, 2.75), (1.25, 2.85), (1.15, 3.05), (.80, 3.45), (.25, 3.65), (.12, 3.8), (.10, 4.1), (0, 4.25)], M["peinture"], seg=8, angle=20), box("c", (1.6, .5, 1.25), (0, -1.05, 1.62), M["noir"], .01), box("t", (1.8, .75, .06), (0, -1.45, 1.0), M["peinture"], .01), extrude("a", [(-1.2, 2.5), (-2.1, 2.22), (-2.1, 2.27), (-1.2, 2.57)], -1.1, 1.1, M["peinture"])]
    r = np.random.default_rng(2)
    for i in range(14): p.append(box("j", (.20, .03, .27), (-.72 + (i % 7) * .24, -1.32 - .22 * (i // 7), 1.18), material("presse%d" % (i % 4), ((.6, .58, .52), (.45, .06, .06), (.08, .18, .38), (.62, .48, .10))[i % 4], .7), rot=(-.5, 0, 0)))
    for s in (-1, 1): p.append(uvbox(box("aff", (.02, 1.0, 1.5), (s * 1.17, 0, 1.45), M["affiche"]), 1))
    return join(p, "kiosque")


def coque(L, W, H, mat, n=14, bow=.55):
    """Coque lofée ; proue en -Y."""
    v, f = [], []; m = 9
    for i in range(n + 1):
        t = i / n; y = -L / 2 + L * t; w = W / 2 * min(1, (math.sin(min(t / bow, 1) * math.pi / 2)) ** .7) * (1 - .22 * max(0, (t - .6) / .4)); sheer = H * (1 + .28 * (1 - t) ** 2)
        for k in range(m): a = math.pi * k / (m - 1); v.append((math.copysign(abs(math.cos(a)) ** .75, math.cos(a)) * w, y, sheer - (sheer + .30 * min(t * 5, 1)) * math.sin(a) ** .8))
    for i in range(n):
        for k in range(m - 1): a = i * m + k; f.append([a, a + 1, a + m + 1, a + m])
    f.append([n * m + k for k in range(m)]); deck = []
    for i in range(n): a = i * m; f.append([a, a + m, a + 2 * m - 1, a + m - 1])
    ob = mesh_object("coque", v, f, [mat]); bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free(); return sharp(ob, 45)


def pointu():
    """Barque de pêche marseillaise."""
    b = material("barque_bleu", (.04, .20, .42), .45)
    return join([coque(5.6, 2.0, .75, M["blanc"]), box("l", (2.04, 4.4, .10), (0, .5, .74), b, .03), box("c", (.9, 1.1, .95), (0, .7, 1.15), M["blanc"], .05), box("v", (.92, .8, .32), (0, .7, 1.35), M["vitre"]), box("t", (1.05, 1.3, .05), (0, .7, 1.65), b, .02), tube("m", [(0, -1.2, .7), (0, -1.2, 3.0)], .04, M["bois"], 8), box("ba", (1.5, .25, .06), (0, -.9, .82), M["bois"], .01), box("fi", (.8, .8, .25), (0, 2.0, .85), material("filet", (.45, .22, .06), .95), .08)], "pointu")


def voilier():
    return join([coque(9.5, 3.0, 1.05, M["blanc"]), box("r", (1.7, 3.6, .42), (0, .4, 1.25), M["blanc"], .15), box("v", (1.74, 2.2, .14), (0, .3, 1.28), M["vitre"], .02), tube("m", [(0, -.6, 1.0), (0, -.6, 12.5)], .06, M["acier"], 8), tube("bo", [(0, -.6, 2.1), (0, 3.2, 2.1)], .05, M["acier"], 8), tube("vl", [(0, -.5, 2.22), (0, 1.3, 2.28), (0, 3.1, 2.22)], [.10, .16, .08], material("voile", (.10, .14, .28), .9), 8), box("ba", (1.4, .04, .04), (0, -.6, 7.5), M["acier"])] + [tube("h", [(0, y, 1.1), (0, -.6, 12.4)], .008, M["acier"], 4) for y in (-4.5, 4.4)], "voilier")


def elephant():
    """Grand éléphant mécanique nantais : 12 m, bois et acier, pavillon sur le dos. Champ de distance puis maillage."""
    from people import Part, mc, ell, cap, smin
    B = lambda P: P * 1.0
    def body(P):
        x = np.abs(P[..., 0]); Q = np.stack([x, P[..., 1], P[..., 2]], -1)
        d = ell(P, (0, .6, 5.6), (2.25, 3.6, 2.35)); d = smin(d, ell(P, (0, -3.3, 7.0), (1.5, 1.7, 1.75)), .8)
        d = smin(d, ell(Q, (.62, -3.7, 7.9), (.9, 1.1, .85)), .4)
        pts = [(0, -4.6, 6.4), (0, -5.5, 5.2), (0, -5.75, 3.6), (0, -5.5, 2.1), (0, -6.1, 1.3)]
        for i in range(4): d = smin(d, cap(P, pts[i], pts[i + 1], .78 - i * .14, .64 - i * .13), .18)
        d = d + .035 * np.sin(P[..., 2] * 9.0) * (P[..., 1] < -4.7)                               # anneaux de la trompe
        for y, z in ((-1.6, 5.0), (3.0, 5.0)):
            k = (1.35, y - .25, 2.7); d = smin(d, cap(Q, (1.25, y, z), k, 1.05, .78), .45); d = smin(d, cap(Q, k, (1.35, y, .5), .74, .72), .2); d = smin(d, cap(Q, (1.35, y, .45), (1.35, y, .1), .85, .92), .1)
        lat = np.abs(np.mod(P[..., 1] * 2.2 + .3 * np.sin(P[..., 2]), 1.0) - .5)                   # lattes de bois
        return np.maximum(d + .045 * np.clip(.12 - lat, 0, 1) / .12, .02 - P[..., 2])
    o, _ = mc("corps", body, (-2.6, -6.9, -.1), (2.6, 4.6, 9.2), .11, M["bois"], 9000, None, bone="x", sm=1)
    p = [o]; steel = M["acier"]
    for s in (-1, 1):
        n = 14; v = [(s * 1.35, -3.5, 7.2)]
        for i in range(n): a = math.tau * i / n; v.append((s * (2.3 + .9 * math.cos(a) * .9 + .55 * abs(math.sin(a))), -2.9 + 1.5 * math.cos(a) * .4 + .9 * math.cos(a), 6.9 + 1.9 * math.sin(a) - .3))
        e = mesh_object("oreille", v, [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)], [M["cuir_brun"]]); modifier(e, "SOLIDIFY", thickness=.09); p.append(sharp(e, 60))
        p.append(tube("d", [(s * .85, -4.5, 6.0), (s * 1.0, -5.5, 5.2), (s * .95, -6.4, 5.2), (s * .85, -7.0, 5.7)], [.20, .17, .12, .03], material("ivoire", (.70, .64, .50), .4), 10))
        p.append(lathe("o", [(0, .10), (.14, .06), (.18, 0)], M["noir"], seg=12, axis="X", pos=(s * 1.38, -4.2, 7.35)))
        for y, z in ((-1.6, 5.0), (3.0, 5.0), (-1.85, 2.7), (2.75, 2.7)): p.append(lathe("ro", [(0, -.12), (.55, -.12), (.62, 0), (.55, .12), (0, .12)], steel, seg=16, axis="X", pos=(s * (2.25 if z > 4 else 2.1), y, z)))
        p.append(tube("ba", [(s * 1.9, -2.2, 8.35), (s * 1.9, 3.2, 8.35)], .05, steel, 6))
        for i in range(5): p.append(box("po", (.12, .12, 2.3), (s * 1.55, -1.6 + i * 1.1, 9.0), M["bois"], .02))
    p += [box("pl", (3.9, 5.6, .16), (0, .6, 7.85), M["bois"], .03), extrude("to", [(-2.6, 10.1), (-2.6, 10.25), (.6, 11.5), (3.8, 10.25), (3.8, 10.1)], -2.0, 2.0, M["toile"]), box("fa", (.10, 5.0, .10), (0, .6, 11.5), M["jaune"], .02), box("ch", (5.0, 6.5, .5), (0, .8, 1.25), steel, .06)]
    for x in (-1.9, 1.9):
        for y in (-1.6, 3.2): p.append(lathe("r", [(0, -.25), (.62, -.25), (.66, -.2), (.66, .2), (.62, .25), (0, .25)], M["noir"], seg=18, axis="X", pos=(x * .35, y, .66)))
    return join(p, "elephant")


if __name__ == "__main__":
    shot = sys.argv[1] if len(sys.argv) > 1 else ""
    reset(); mats(); M["toile"] = material("toile", (.32, .05, .05), .9); M["feuilles_coeur"] = material("feuilles_coeur", (.03, .05, .015), .95); M["cuir_brun"] = material("cuir_brun", (.16, .08, .04), .7); obs = []
    fe = feu(); lens = [o for o in fe if o.data.materials[0].name in ("feuvert", "orange", "rouge")]; body = join([o for o in fe if o not in lens], "feu")
    for o, n in zip(sorted(lens, key=lambda o: ("feuvert", "orange", "rouge").index(o.data.materials[0].name)), ("feu_0", "feu_1", "feu_2")): o.name = o.data.name = n; obs.append(o)
    obs = [lampadaire(), body] + obs + [banc(), poubelle(), potelet(), boite(), horodateur(), armoire(), abribus(), morris(), terrasse(), scooter(), garde_corps(), corniche(), bandeau(), balcon(), encadrement(), lucarne(), souche(), antenne(), clim(), porte(), store(), loggia_dalle(), loggia_garde(), parabole(), linge(), hall(), jeu(), but(), grille(), conteneur(), haie(), boite_pav(), garage(), porte_pav(), volet(), metro(), kiosque(), pointu(), voilier(), elephant()]
    for n, s in (("arbre_a", 3), ("arbre_b", 8)): 
        obs += arbre(n, s, 1500, 10); far = arbre(n + "_loin", s, 170, 4); modifier(far[0], "DECIMATE", ratio=.30); obs += far
    for o in obs:
        if not o.data.uv_layers: o.data.uv_layers.new(name="UVMap")
    export(os.path.join(ASSETS, "props", "props.glb"), obs)
    if shot:
        img = bpy.data.images.load(os.path.abspath(os.path.join(ASSETS, "textures", "feuilles_c.png"))); nt = M["feuilles"].node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; b = nt.nodes["Principled BSDF"]; nt.links.new(t.outputs[0], b.inputs["Base Color"]); nt.links.new(t.outputs[1], b.inputs["Alpha"])
        small = [o for o in obs if not o.name.startswith("arbre") and not o.name.startswith("feu_")]; x = 0; row = 0
        for i, o in enumerate(small):
            w = o.dimensions.x * .5 + .35; x += w; o.location.x = x - 11; o.location.y = row; x += w
            if o.name == "feu":
                for q in obs:
                    if q.name.startswith("feu_"): q.location = o.location
            if o.name in ("bandeau", "corniche", "balcon", "store"): o.location.z = 1.2
            if x > 22: x = 0; row += 5.5
        for o in obs:
            if o.name.startswith("arbre_a"): o.location = (-3, 26, 0)
            if o.name.startswith("arbre_b"): o.location = (6, 26, 0)
        preview(shot, (0, -17, 5.2), (0, 6, 2.2), size=(1500, 760), samples=10, lens=36)
