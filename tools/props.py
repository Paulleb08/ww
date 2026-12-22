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


if __name__ == "__main__":
    shot = sys.argv[1] if len(sys.argv) > 1 else ""
    reset(); mats(); M["toile"] = material("toile", (.32, .05, .05), .9); obs = []
    fe = feu(); lens = [o for o in fe if o.data.materials[0].name in ("feuvert", "orange", "rouge")]; body = join([o for o in fe if o not in lens], "feu")
    for o, n in zip(sorted(lens, key=lambda o: ("feuvert", "orange", "rouge").index(o.data.materials[0].name)), ("feu_0", "feu_1", "feu_2")): o.name = o.data.name = n; obs.append(o)
    obs = [lampadaire(), body] + obs + [banc(), poubelle(), potelet(), boite(), horodateur(), armoire(), abribus(), morris(), terrasse(), scooter(), garde_corps(), corniche(), bandeau(), balcon(), encadrement(), lucarne(), souche(), antenne(), clim(), porte(), store()]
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
