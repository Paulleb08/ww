class_name Assets
## Accès aux modèles et matières générés par `tools/` (Blender + numpy, aucun asset externe).
## Chaque surface de modèle porte un nom de matériau ; MATS le relie au matériau de jeu, partagé.

const TEX := "res://assets/textures/"
const SURFACE := "res://src/world/shaders/surface.gdshader"
const LIGHT := "res://src/vehicles/car_light.gdshader"

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


static func tex(name: String) -> Texture2D:
	return load(TEX + name + ".png") as Texture2D


## Matière projetée en coordonnées monde ; `metres` = côté réel de la tuile.
static func surface(name: String, metres: float, tint: Color = Color.WHITE, params: Dictionary = {}) -> ShaderMaterial:
	var p := {"tex_c": tex(name + "_c"), "tex_n": tex(name + "_n"), "metres": metres, "tint": tint}
	p.merge(params, true)
	return ProcMesh.shader_material(SURFACE, p)


## Maillage `node` du fichier assets/`file`.glb, matériaux de jeu posés.
static func mesh(file: String, node: String) -> Mesh:
	if not _meshes.has(file):
		var root := (load("res://assets/%s.glb" % file) as PackedScene).instantiate()
		var found := {}
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var m := (n as MeshInstance3D).mesh
			for s: int in m.get_surface_count():
				var src := m.surface_get_material(s)
				if src != null and mat(src.resource_name) != null:
					m.surface_set_material(s, mat(src.resource_name))
			found[String(n.name)] = m
		root.free()
		_meshes[file] = found
	return _meshes[file][node]


## Matériau de jeu pour un nom de matériau de modèle ; null = garder celui du fichier.
static func mat(name: String) -> Material:
	if not _mats.has(name):
		_mats[name] = _make(name)
	return _mats[name]


static func _glass(color: Color) -> StandardMaterial3D:
	var m := ProcMesh.material(color, 0.04)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 0.9
	return m


static func _textured(name: String, scale: float, rough: float) -> StandardMaterial3D:
	var m := ProcMesh.material(Color.WHITE, rough)
	m.albedo_texture = tex(name)
	m.uv1_scale = Vector3(scale, scale, 1.0)
	return m


static func _make(name: String) -> Material:
	match name:
		# Véhicules
		"glass": return _glass(Color(0.03, 0.045, 0.045, 0.62))
		"trim": return ProcMesh.material(Color(0.028, 0.028, 0.03), 0.6)
		"chrome": return ProcMesh.material(Color(0.8, 0.8, 0.8), 0.12, 1.0)
		"mirror": return ProcMesh.material(Color(0.8, 0.82, 0.85), 0.03, 1.0)
		"handle": return ProcMesh.material(Color(0.05, 0.05, 0.055), 0.35)
		"grille": return ProcMesh.shader_material("res://src/vehicles/grille.gdshader")
		"headlight": return ProcMesh.shader_material(LIGHT, {"front": true})
		"taillight": return ProcMesh.shader_material(LIGHT, {"front": false})
		"interior": return ProcMesh.material(Color(0.05, 0.05, 0.055), 0.85)
		"seat": return ProcMesh.material(Color(0.085, 0.085, 0.095), 0.95)
		"tyre": return ProcMesh.material(Color(0.026, 0.026, 0.027), 0.9)
		"rim": return ProcMesh.material(Color(0.55, 0.56, 0.58), 0.3, 0.9)
		"disc": return ProcMesh.material(Color(0.35, 0.34, 0.33), 0.4, 0.9)
		# Rue
		"fonte": return ProcMesh.material(Color(0.045, 0.055, 0.052), 0.45, 0.5)
		"acier": return ProcMesh.material(Color(0.42, 0.43, 0.44), 0.4, 0.8)
		"bois": return ProcMesh.material(Color(0.24, 0.14, 0.08), 0.75)
		"verre": return _glass(Color(0.6, 0.68, 0.68, 0.16))
		"lampe": return ProcMesh.shader_material(CityGenerator.LAMP)
		"noir": return ProcMesh.material(Color(0.025, 0.025, 0.026), 0.55)
		"jaune": return ProcMesh.material(Color(0.78, 0.55, 0.05), 0.5)
		"vert": return ProcMesh.material(Color(0.03, 0.12, 0.075), 0.45)
		"blanc": return ProcMesh.material(Color(0.72, 0.71, 0.68), 0.5)
		"pierre": return surface("pierre", 4.0, Color(1.02, 0.97, 0.86), {"local_jitter": 1.0})
		"terre": return surface("brique", 3.0, Color(1.1, 0.95, 0.88))
		"zinc": return surface("zinc", 3.0)
		"ecorce": return _bark()
		"feuilles": return ProcMesh.shader_material(CityGenerator.FOLIAGE, {"tex": tex("feuilles_c")})
		"peinture": return ProcMesh.material(Color(0.045, 0.085, 0.07), 0.4)
		"osier": return ProcMesh.material(Color(0.45, 0.3, 0.15), 0.75)
		"vitre": return ProcMesh.material(Color(0.03, 0.04, 0.045), 0.06)
		"affiche": return ProcMesh.shader_material("res://src/world/shaders/poster.gdshader", {"tex": tex("affiches_c")})
	return null


static func _bark() -> StandardMaterial3D:
	var m := _textured("ecorce_c", 1.0, 0.9)
	m.uv1_triplanar = true # le tronc n'a pas de dépliage
	m.uv1_scale = Vector3.ONE * 0.8
	return m
