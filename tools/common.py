"""Outils communs aux générateurs Blender (module Python `bpy`). Mobilier et voitures sont entièrement calculés ici.
Repère : Blender Z en haut, avant = -Y ; l'export glTF donne Godot Y en haut, avant = +Z, gauche = +X."""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_COLORS = {}
def material(name, color=(0.5, 0.5, 0.5), rough=0.5, metal=0.0, alpha=1.0, emit=0.0):
    """Le nom fait le lien avec le matériau Godot ; la couleur sert aux aperçus et de valeur par défaut."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m


def mesh_object(name, verts, faces, mats=("defaut",), face_mats=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    for m in mats:
        me.materials.append(m if not isinstance(m, str) else material(m))
    if face_mats is not None:
        me.polygons.foreach_set("material_index", face_mats)
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def bm_object(name, bm, mats, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def active(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def modifier(ob, kind, **kw):
    active(ob)
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name)
    return ob


def join(obs, name):
    obs = [o for o in obs if o is not None]
    active(obs[0])
    for o in obs:
        o.select_set(True)
    bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def box(name, size, pos, mat, bevel=0.0, rot=(0, 0, 0), seg=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.45), segments=seg, profile=0.5, affect="EDGES")
    ob = bm_object(name, bm, [mat], smooth=False)
    ob.location = pos
    ob.rotation_euler = rot
    apply(ob)
    if bevel:
        sharp(ob, 40)
    return ob


def apply(ob):
    active(ob)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def sharp(ob, angle=35):
    active(ob)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    return ob


def lathe(name, profile, mat, seg=24, axis="Z", pos=(0, 0, 0), angle=35, mats=None, pm=None):
    """Révolution d'un profil [(rayon, hauteur)] ; pm = indice de matériau par segment du profil."""
    v, f, fm = [], [], []
    n = len(profile)
    for i in range(seg):
        a = math.tau * i / seg
        for r, h in profile:
            v.append((r * math.cos(a), r * math.sin(a), h))
    for i in range(seg):
        j = (i + 1) % seg
        for k in range(n - 1):
            q = [i * n + k, j * n + k, j * n + k + 1, i * n + k + 1]
            f.append(q)
            fm.append(pm[k] if pm else 0)
    ob = mesh_object(name, v, f, mats or [mat], fm)
    modifier(ob, "WELD", merge_threshold=1e-5)
    if axis == "X":
        ob.rotation_euler = (0, math.pi / 2, 0)
    elif axis == "Y":
        ob.rotation_euler = (math.pi / 2, 0, 0)
    ob.location = pos
    apply(ob)
    return sharp(ob, angle)


def tube(name, pts, radius, mat, seg=8, closed=False, smooth_pts=0):
    """Tube le long d'une polyligne (rayon constant ou par point)."""
    pts = [Vector(p) for p in pts]
    rad = radius if hasattr(radius, "__len__") else [radius] * len(pts)
    v, f = [], []
    up = Vector((0, 0, 1))
    prev = None
    for i, p in enumerate(pts):
        a = pts[i - 1] if i or closed else p
        b = pts[(i + 1) % len(pts)] if i < len(pts) - 1 or closed else p
        t = (b - a).normalized()
        n = prev - t * prev.dot(t) if prev is not None else (up.cross(t) if abs(t.z) < 0.95 else Vector((1, 0, 0)).cross(t))
        n.normalize()
        prev = n
        bn = t.cross(n)
        for k in range(seg):
            an = math.tau * k / seg
            v.append(p + (n * math.cos(an) + bn * math.sin(an)) * rad[i])
    m = len(pts)
    for i in range(m if closed else m - 1):
        for k in range(seg):
            f.append([i * seg + k, i * seg + (k + 1) % seg, ((i + 1) % m) * seg + (k + 1) % seg, ((i + 1) % m) * seg + k])
    if not closed:
        f.append(list(range(seg))[::-1])
        f.append([(m - 1) * seg + k for k in range(seg)])
    return sharp(mesh_object(name, v, f, [mat]), 50)


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
        export_materials="EXPORT", export_image_format="NONE", export_tangents=False, export_animations=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_skins=True)
    print("export", os.path.basename(path), [(o.name, tris(o)) for o in objects if o.type == "MESH"], os.path.getsize(path) // 1024, "Ko")


def preview(path, cam, target, size=(960, 540), samples=24, lens=50, sun=(0.6, -0.5, 0.75), ground=True, energy=3.0):
    sc = bpy.context.scene
    if "ap_cam" not in bpy.data.objects:
        c = bpy.data.objects.new("ap_cam", bpy.data.cameras.new("ap_cam"))
        l = bpy.data.objects.new("ap_sun", bpy.data.lights.new("ap_sun", "SUN"))
        sc.collection.objects.link(c)
        sc.collection.objects.link(l)
        l.data.energy = energy
        l.data.angle = 0.05
        l.rotation_euler = Vector(sun).to_track_quat("Z", "Y").to_euler()
        w = bpy.data.worlds.new("ap")
        w.use_nodes = True
        nt = w.node_tree
        g = nt.nodes.new("ShaderNodeTexGradient"); tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
        cr = nt.nodes.new("ShaderNodeValToRGB")
        mp.inputs["Rotation"].default_value = (0, math.pi / 2, 0)
        nt.links.new(tc.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], g.inputs[0]); nt.links.new(g.outputs[0], cr.inputs[0])
        cr.color_ramp.elements[0].color = (0.75, 0.8, 0.85, 1); cr.color_ramp.elements[1].color = (0.25, 0.4, 0.7, 1)
        nt.links.new(cr.outputs[0], nt.nodes["Background"].inputs[0])
        sc.world = w
        sc.camera = c
        if ground:
            bpy.ops.mesh.primitive_plane_add(size=60)
            bpy.context.object.name = "ap_sol"
            bpy.context.object.data.materials.append(material("ap_sol", (0.16, 0.16, 0.16), 0.9))
        sc.render.engine = "CYCLES"
        sc.cycles.use_denoising = True
        sc.view_settings.view_transform = "AgX"
    c = bpy.data.objects["ap_cam"]
    c.data.lens = lens
    c.location = cam
    c.rotation_euler = (Vector(target) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    sc.cycles.samples = samples
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
