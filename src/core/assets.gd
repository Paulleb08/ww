class_name Assets
## Accès aux modèles et matières générés par `tools/` (Blender + numpy, photos de matière CC0 : tools/photos.py).
## Chaque surface de modèle porte un nom de matériau ; MATS le relie au matériau de jeu, partagé.

const TEX := "res://assets/textures/"
const SURFACE := "res://src/world/shaders/surface.gdshader"
## Gris moyen (sRGB) des matières photo : teinte voulue / MEAN = teinte à passer à surface().
const MEAN := 0.735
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
		var hollows := _shelter("res://assets/%s.ao" % file)
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var m := (n as MeshInstance3D).mesh
			for s: int in m.get_surface_count():
				var src := m.surface_get_material(s)
				if src != null and mat(src.resource_name) != null:
					var own := mat(src.resource_name)
					if not hollows.is_empty() and own is ShaderMaterial and (own as ShaderMaterial).shader.resource_path == SURFACE:
						own = own.duplicate()
						for key: String in hollows:
							(own as ShaderMaterial).set_shader_parameter(key, hollows[key])
					m.surface_set_material(s, own)
			found[String(n.name)] = m
		root.free()
		_meshes[file] = found
	return _meshes[file][node]


## Creux d'un monument (volume écrit par tools/monuments.py), en paramètres de surface.gdshader.
static func _shelter(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var from := Vector3(f.get_float(), f.get_float(), f.get_float())
	var step := f.get_float()
	var n := Vector3i(f.get_32(), f.get_32(), f.get_32())
	var slices: Array[Image] = []
	for z: int in n.z:
		slices.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_R8, f.get_buffer(n.x * n.y)))
	var volume := ImageTexture3D.new()
	volume.create(Image.FORMAT_R8, n.x, n.y, n.z, false, slices)
	return {"shelter": volume, "shelter_from": from, "shelter_size": Vector3(n) * step, "shelter_step": step}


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


static func _stone(name: String, metres: float, color: Color, params: Dictionary = {}) -> ShaderMaterial:
	return surface(name, metres, color / MEAN, params)


## `nom` ou `nom#couleur`.
static func _make(full: String) -> Material:
	var name := full.get_slice("#", 0)
	var own := Color(full.get_slice("#", 1)) if "#" in full else Color.WHITE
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
		"acier": return ProcMesh.material(Color(0.42, 0.43, 0.44) if own == Color.WHITE else own, 0.4, 0.8)
		"bois": return ProcMesh.material(Color(0.24, 0.14, 0.08), 0.75)
		"verre": return _glass(Color(0.6, 0.68, 0.68, 0.16))
		"lampe": return ProcMesh.shader_material(CityGenerator.LAMP)
		"noir": return ProcMesh.material(Color(0.025, 0.025, 0.026), 0.55)
		"jaune": return ProcMesh.material(Color(0.78, 0.55, 0.05), 0.5)
		"vert": return ProcMesh.material(Color(0.03, 0.12, 0.075), 0.45)
		"blanc": return ProcMesh.material(Color(0.72, 0.71, 0.68), 0.5)
		"pierre": return _stone("pierre", 4.0, own if "#" in full else Color(0.75, 0.71, 0.63), {"local_jitter": 1.0} if own == Color.WHITE else {"flood": 1.0, "block": Vector2(1.3, 0.55)})
		"sculpture": return _stone("pierre", 4.0, own if "#" in full else Color(0.75, 0.71, 0.63), {"flood": 1.0})
		"croisee": return ProcMesh.material(Color(0.50, 0.47, 0.42), 0.5)
		"terre": return _stone("brique", 3.0, Color(0.6, 0.42, 0.34))
		"zinc": return surface("zinc", 3.0)
		"ecorce": return _bark()
		"feuilles": return ProcMesh.shader_material(CityGenerator.FOLIAGE, {"tex": tex("feuilles_c")})
		"peinture": return ProcMesh.material(Color(0.045, 0.085, 0.07), 0.4)
		"osier": return ProcMesh.material(Color(0.45, 0.3, 0.15), 0.75)
		"vitre": return ProcMesh.material(Color(0.03, 0.04, 0.045), 0.06)
		"affiche": return ProcMesh.shader_material("res://src/world/shaders/poster.gdshader", {"tex": tex("affiches_c")})
		# Monuments
		"ardoise": return _stone("ardoise", 3.0, Color(0.36, 0.38, 0.42))
		"tuile": return _stone("tuile", 3.0, Color(0.6, 0.39, 0.29))
		"herbe": return _stone("herbe", 4.0, Color(0.33, 0.36, 0.22), {"gloss": 0.1})
		"dalles", "beton": return _stone("beton", 5.0, Color(0.66, 0.64, 0.6) if own == Color.WHITE else own)
		"gravier": return _stone("gravier", 3.0, Color(0.6, 0.59, 0.56), {"gloss": 0.2})
		"gore": return _stone("gravier", 3.0, Color(0.62, 0.52, 0.43), {"gloss": 0.2})
		"roche": return _stone("roche", 22.0, Color(0.66, 0.63, 0.56), {"gloss": 0.15})
		"marbre": return _stone("beton", 6.0, Color(0.82, 0.8, 0.77), {"flood": 1.0})
		"granit": return _stone("beton", 3.0, own, {"flood": 1.0})
		"plomb": return surface("zinc", 4.0, Color(0.78, 0.8, 0.8) if own == Color.WHITE else own * 1.6, {"flood": 0.6})
		"cuivre": return surface("zinc", 4.0, Color(0.62, 0.92, 0.8), {"flood": 0.6})
		"bronze": return ProcMesh.material(Color(0.24, 0.3, 0.25), 0.55, 0.45)
		"or": return ProcMesh.material(Color(0.95, 0.72, 0.3), 0.28, 0.9, 0.12)
		"fer": return ProcMesh.material(Color(0.16, 0.13, 0.11) if own == Color.WHITE else own, 0.6, 0.4)
		"inox": return ProcMesh.material(Color(0.6, 0.62, 0.64) if own == Color.WHITE else own, 0.32, 0.85)
		"verriere": return ProcMesh.material(Color(0.12, 0.16, 0.18), 0.06, 0.5)
		"vitrail": return ProcMesh.shader_material("res://src/world/shaders/vitrail.gdshader")
		"eau": return ProcMesh.shader_material(CityGenerator.WATER, {"wave": 0.4})
		"ecume": return ProcMesh.material(Color(0.8, 0.86, 0.88), 0.25)
		"granit_mur": return _stone("pierre", 3.4, own, {"flood": 1.0, "block": Vector2(1.3, 0.55)})
		"enduit": return _stone("enduit", 5.0, own)
		"bardage": return ProcMesh.material(own, 0.55, 0.2)
		"crepi": return _stone("crepi", 2.5, own, {"flood": 0.7})
		"rideau": return ProcMesh.shader_material("res://src/world/shaders/mur_rideau.gdshader", {"tint": own})
		"vitrine": return ProcMesh.shader_material("res://src/world/shaders/mur_rideau.gdshader", {"tint": Color(0.12, 0.13, 0.14), "lit": 0.92, "cell": Vector2(2.4, 5.0)})
		"neon": return ProcMesh.shader_material(CityGenerator.LAMP, {"color": own, "energy": 3.2, "day": 0.75})
		"fer_eiffel": return ProcMesh.shader_material("res://src/world/shaders/eiffel.gdshader")
		"peinture_grue": return ProcMesh.material(Color(0.82, 0.56, 0.07), 0.5, 0.1)
		"vert_tuyau": return ProcMesh.material(Color(0.05, 0.34, 0.16), 0.38)
		"rouge_sombre": return ProcMesh.material(Color(0.24, 0.03, 0.03), 0.6)
		"siege": return ProcMesh.material(own, 0.6)
		"gazon": return _stone("herbe", 4.0, Color(0.28, 0.42, 0.17), {"gloss": 0.1})
		"gazon_clair": return _stone("herbe", 4.0, Color(0.35, 0.5, 0.21), {"gloss": 0.1})
		"filet": return Landmarks.lattice(Color(0.85, 0.85, 0.85), 0.16, 0.0, 0.08)
		"membrane": return _membrane()
		"coque": return ProcMesh.material(Color(0.72, 0.74, 0.76) if own == Color.WHITE else own, 0.35, 0.35)
		"coque_dessous": return ProcMesh.material(Color(0.5, 0.52, 0.54), 0.6, 0.1)
		"alu_dore": return ProcMesh.material(Color(0.74, 0.66, 0.46) if own == Color.WHITE else own, 0.24, 0.8)
		"miroir": return ProcMesh.material(Color(0.88, 0.9, 0.92), 0.03, 1.0)
		"bois_elephant": return ProcMesh.shader_material("res://src/world/shaders/planches.gdshader")
		"toile": return ProcMesh.material(Color(0.52, 0.2, 0.12), 0.9)
		"bleu": return ProcMesh.material(Color(0.07, 0.17, 0.42), 0.4)
		"rouge": return ProcMesh.material(Color(0.5, 0.07, 0.06), 0.45)
	return null


## Toile tendue des stades : blanche, traversée par la lumière.
static func _membrane() -> StandardMaterial3D:
	var m := ProcMesh.material(Color(0.86, 0.88, 0.89), 0.55, 0.0, 0.06)
	m.backlight_enabled = true
	m.backlight = Color(0.35, 0.36, 0.37)
	return m


static func _bark() -> StandardMaterial3D:
	var m := _textured("ecorce_c", 1.0, 0.9)
	m.uv1_triplanar = true # le tronc n'a pas de dépliage
	m.uv1_scale = Vector3.ONE * 0.8
	return m
