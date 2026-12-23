class_name Landmarks
## Monuments procéduraux des villes et de leurs banlieues, posés sur l'esplanade que leur réserve le profil.
## Proportions réelles compressées (la Tour Eiffel fait 300 m, les autres sont à l'échelle du jeu).

const LATTICE := "res://src/world/shaders/lattice.gdshader"


static func build(city: CityGenerator, lm: Dictionary) -> void:
	var p: Vector2 = lm["pos"]
	var at := Vector3(p.x, CityGenerator.SIDEWALK_H, p.y)
	match lm["type"]:
		# Nantes
		"titan_crane": _titan_crane(city, at, float(lm.get("rot", 0.0)), lm.get("color", Color(0.88, 0.64, 0.08)))
		"hangar_bananes": _hangar_bananes(city, at)
		"chateau": _chateau(city, at)
		"cathedrale_nantes": _gothic(city, at, 100.0, 38.0, 37.0, 63.0, 0.0, 0.0, Color(0.88, 0.86, 0.79))
		"tour_bretagne": _tower(city, at, Vector3(30.0, 144.0, 22.0), Color(0.33, 0.34, 0.37))
		# Paris
		"eiffel": _eiffel(city, at)
		"arc": _arc(city, at)
		"sacre_coeur": _sacre_coeur(city, at)
		"louvre": _louvre(city, at)
		"notre_dame": _gothic(city, at, 110.0, 40.0, 33.0, 69.0, 93.0, 0.0, Color(0.8, 0.76, 0.66))
		"montparnasse": _tower(city, at, Vector3(50.0, 200.0, 32.0), Color(0.12, 0.13, 0.15))
		# Bordeaux
		"bourse": _bourse(city, at)
		"girondins": _girondins(city, at)
		"chaban": _chaban(city, at)
		"cathedrale_bordeaux": _cathedrale_bordeaux(city, at)
		"grosse_cloche": _grosse_cloche(city, at)
		# Marseille
		"notre_dame_garde": _notre_dame_garde(city, at)
		"fort_saint_jean": _fort_saint_jean(city, at)
		"mucem": _mucem(city, at)
		"major": _major(city, at)
		"ombriere": _ombriere(city, at)
		"velodrome": _velodrome(city, at)
		"chateau_if": _chateau_if(city, at)
		# Lyon
		"fourviere": _fourviere(city, at)
		"saint_jean": _gothic(city, at, 84.0, 30.0, 32.0, 44.0, 0.0, 0.0, Color(0.84, 0.77, 0.66))
		"bellecour": _bellecour(city, at)
		"opera_lyon": _opera_lyon(city, at)
		"confluences": _confluences(city, at)
		"part_dieu": _part_dieu(city, at)
		"incity": _tower(city, at, Vector3(34.0, 200.0, 26.0), Color(0.55, 0.62, 0.66))
		# Centres-villes, suite
		"elephant": _elephant(city, at)
		"tour_lu": _tour_lu(city, at)
		"garnier": _garnier(city, at)
		"concorde": _concorde(city, at)
		"invalides": _invalides(city, at)
		"pantheon": _pantheon(city, at)
		"pompidou": _pompidou(city, at)
		"moulin": _moulin(city, at)
		"grande_arche": _grande_arche(city, at)
		"tour_defense": _tower(city, at, lm["size"], lm["color"])
		"grand_theatre": _grand_theatre(city, at)
		"porte_cailhau": _porte_cailhau(city, at)
		"cite_du_vin": _cite_du_vin(city, at)
		"bateaux": _bateaux(city, at)
		"cma_cgm": _cma_cgm(city, at)
		"longchamp": _longchamp(city, at)
		"cite_radieuse": _cite_radieuse(city, at)
		"grande_roue": _grande_roue(city, at)
		"theatre_romain": _theatre_romain(city, at)
		# Banlieues
		"stade": _stadium(city, at, lm["size"], lm["color"])
		"stade_de_france": _stade_de_france(city, at)
		"basilique": _gothic(city, at, 68.0, 32.0, 29.0, 56.0, 0.0, 0.0, Color(0.82, 0.78, 0.68))
		_:
			push_warning("Monument inconnu : %s" % lm["type"])


static func lattice(color: Color, cell: float, glow: float = 0.0, bar: float = 0.12) -> ShaderMaterial:
	return ProcMesh.shader_material(LATTICE, {"color": color, "cell": cell, "glow": glow, "bar": bar})


static func slate() -> ShaderMaterial:
	return Assets.surface("ardoise", 2.0, Color(1.2, 1.2, 1.25))


static func bronze() -> StandardMaterial3D:
	return ProcMesh.material(Color(0.3, 0.36, 0.3), 0.4, 0.8)


static func gold() -> StandardMaterial3D:
	return ProcMesh.material(Color(0.95, 0.76, 0.32), 0.25, 1.0, 0.3)


# --- Nantes --------------------------------------------------------------------------------------

static func _titan_crane(city: CityGenerator, at: Vector3, rot: float, color: Color) -> void:
	var steel := lattice(color, 1.6)
	var b := Basis(Vector3.UP, rot)
	city.add_mesh(ProcMesh.frustum(at, Vector2(3.0, 3.0), at + Vector3(0.0, 34.0, 0.0), Vector2(2.2, 2.2)), steel)
	city.add_collider(ProcMesh.box_shape(Vector3(6.0, 34.0, 6.0)), Transform3D(Basis(), at + Vector3(0.0, 17.0, 0.0)))
	city.add_box(Vector3(3.0, 3.0, 62.0), at + b * Vector3(0.0, 36.0, 14.0), steel, false, rot)
	city.add_box(Vector3(5.0, 4.0, 5.0), at + Vector3(0.0, 39.5, 0.0), ProcMesh.material(color, 0.5, 0.3), false)
	city.add_box(Vector3(6.0, 5.0, 8.0), at + b * Vector3(0.0, 36.0, -20.0), ProcMesh.material(Color(0.5, 0.5, 0.48), 0.9), false, rot)
	city.add_box(Vector3(0.15, 20.0, 0.15), at + b * Vector3(0.0, 25.0, 42.0), ProcMesh.material(Color(0.1, 0.1, 0.1), 0.5, 0.8), false)


## Hangar à bananes et anneaux de Buren le long du quai (illuminés la nuit).
static func _hangar_bananes(city: CityGenerator, at: Vector3) -> void:
	var concrete := CityGenerator.facade_material({"floor_h": 4.5, "ground_h": 4.5, "bay": 4.0, "window_w": 0.5, "shopfronts": true, "lit_ratio": 0.8}, "beton", Color(0.76, 0.73, 0.67))
	city.add_box(Vector3(58.0, 9.0, 16.0), at + Vector3(0.0, 4.5, 8.0), concrete)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.8
	ring.outer_radius = 2.1
	var colors: Array[Color] = [Color(1.0, 0.15, 0.1), Color(0.1, 1.0, 0.3), Color(0.2, 0.4, 1.0)]
	for k: int in 18:
		var glow := ProcMesh.shader_material(CityGenerator.LAMP, {"color": colors[k % 3], "energy": 4.0})
		city.add_part(ring, glow, at + Vector3(-25.0 + k * 15.0, 2.3, -17.0)).rotation.x = PI * 0.5


static func _chateau(city: CityGenerator, at: Vector3) -> void:
	var tuffeau := city.stone(Color(0.86, 0.83, 0.74))
	for s: float in [-1.0, 1.0]:
		city.add_box(Vector3(76.0, 12.0, 5.0), at + Vector3(0.0, 6.0, 38.0 * s), tuffeau)
		city.add_box(Vector3(5.0, 12.0, 76.0), at + Vector3(38.0 * s, 6.0, 0.0), tuffeau)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := at + Vector3(40.0 * sx, 0.0, 40.0 * sz)
			city.add_part(ProcMesh.cylinder(8.0, 8.0, 18.0), tuffeau, c + Vector3.UP * 9.0, Vector3(16.0, 18.0, 16.0))
			city.add_part(ProcMesh.cylinder(0.0, 8.6, 8.0), slate(), c + Vector3.UP * 22.0)
	# Grand Logis (palais Renaissance dans la cour)
	city.add_box(Vector3(40.0, 16.0, 12.0), at + Vector3(0.0, 8.0, -18.0), tuffeau)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 16.0, -18.0), Vector2(20.0, 6.0), at + Vector3(0.0, 24.0, -18.0), Vector2(20.0, 0.1)), slate())


## Tour de bureaux en mur-rideau (Tour Bretagne, Tour Montparnasse).
static func _tower(city: CityGenerator, at: Vector3, s: Vector3, color: Color) -> void:
	var curtain := CityGenerator.facade_material({"roof": color, "floor_h": 3.6, "ground_h": 6.0, "bay": 1.8, "window_w": 0.75, "window_h": 0.7, "shopfronts": false, "lit_ratio": 0.45}, "beton", color)
	city.add_box(s, at + Vector3(0.0, s.y * 0.5, 0.0), curtain)


## Cathédrale gothique orientée est-ouest : nef, bas-côtés, transept, arcs-boutants,
## deux tours de façade à l'ouest (flèches optionnelles), flèche à la croisée.
static func _gothic(city: CityGenerator, at: Vector3, length: float, width: float, nave_h: float, tower_h: float, spire_h: float, tower_spires: float, color: Color) -> void:
	var s := city.stone(color, Vector2(0.8, 0.4))
	city.add_box(Vector3(length, nave_h, width * 0.5), at + Vector3(0.0, nave_h * 0.5, 0.0), s)
	city.add_box(Vector3(width * 0.45, nave_h, width), at + Vector3(length * 0.15, nave_h * 0.5, 0.0), s)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, nave_h, 0.0), Vector2(length * 0.5, width * 0.25), at + Vector3(0.0, nave_h + width * 0.3, 0.0), Vector2(length * 0.5, 0.1)), slate())
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(length * 0.9, nave_h * 0.5, width * 0.25), at + Vector3(0.0, nave_h * 0.25, side * width * 0.375), s)
		for k: int in 6:
			city.add_box(Vector3(1.2, nave_h * 0.7, width * 0.3), at + Vector3(-length * 0.35 + k * length * 0.14, nave_h * 0.35, side * width * 0.55), s, false)
		var tp := at + Vector3(-length * 0.5 + 6.0, 0.0, side * width * 0.3)
		city.add_box(Vector3(12.0, tower_h, 11.0), tp + Vector3(0.0, tower_h * 0.5, 0.0), s)
		if tower_spires > 0.0:
			city.add_mesh(ProcMesh.frustum(tp + Vector3(0.0, tower_h, 0.0), Vector2(5.0, 5.0), tp + Vector3(0.0, tower_h + tower_spires, 0.0), Vector2(0.2, 0.2)), s)
	var rose := ProcMesh.shader_material(CityGenerator.LAMP, {"color": Color(0.55, 0.35, 0.9), "energy": 1.5})
	city.add_part(ProcMesh.cylinder(5.0, 5.0, 0.4), rose, at + Vector3(-length * 0.5 - 0.3, nave_h * 0.62, 0.0)).rotation.z = PI * 0.5
	if spire_h > 0.0:
		var cross := at + Vector3(length * 0.15, 0.0, 0.0)
		city.add_mesh(ProcMesh.frustum(cross + Vector3(0.0, nave_h + width * 0.25, 0.0), Vector2(2.5, 2.5), cross + Vector3(0.0, spire_h, 0.0), Vector2(0.15, 0.15)), slate())


# --- Paris ---------------------------------------------------------------------------------------

static func _eiffel(city: CityGenerator, at: Vector3) -> void:
	var iron := lattice(Color(0.4, 0.3, 0.22), 2.4, 0.9)
	var plinth := city.stone(Color(0.6, 0.56, 0.5))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := at + Vector3(52.0 * sx, 0.0, 52.0 * sz)
			city.add_mesh(ProcMesh.frustum(foot, Vector2(12.0, 12.0), at + Vector3(22.0 * sx, 57.0, 22.0 * sz), Vector2(6.0, 6.0)), iron)
			city.add_box(Vector3(20.0, 3.0, 20.0), foot + Vector3.UP * 1.5, plinth)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 57.0, 0.0), Vector2(36.0, 36.0), at + Vector3(0.0, 64.0, 0.0), Vector2(33.0, 33.0)), iron)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 64.0, 0.0), Vector2(26.0, 26.0), at + Vector3(0.0, 115.0, 0.0), Vector2(11.0, 11.0)), iron)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 115.0, 0.0), Vector2(14.0, 14.0), at + Vector3(0.0, 120.0, 0.0), Vector2(12.0, 12.0)), iron)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 120.0, 0.0), Vector2(9.0, 9.0), at + Vector3(0.0, 272.0, 0.0), Vector2(2.5, 2.5)), iron)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 272.0, 0.0), Vector2(4.0, 4.0), at + Vector3(0.0, 282.0, 0.0), Vector2(3.0, 3.0)), iron)
	city.add_box(Vector3(0.8, 18.0, 0.8), at + Vector3(0.0, 291.0, 0.0), iron, false)


static func _arc(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.84, 0.8, 0.7), Vector2(1.2, 0.6))
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(14.0, 32.0, 22.0), at + Vector3(15.5 * side, 16.0, 0.0), s)
	city.add_box(Vector3(45.0, 18.0, 22.0), at + Vector3(0.0, 41.0, 0.0), s)


static func _sacre_coeur(city: CityGenerator, at: Vector3) -> void:
	var grass := Assets.surface("herbe", 4.0, Color(1.15, 1.0, 0.95))
	var white := city.stone(Color(0.95, 0.94, 0.9), Vector2(0.8, 0.4), 0.5)
	city.add_mesh(ProcMesh.frustum(at, Vector2(76.0, 76.0), at + Vector3(0.0, 28.0, 0.0), Vector2(34.0, 34.0)), grass, true)
	var top := at + Vector3(0.0, 28.0, 0.0)
	city.add_box(Vector3(30.0, 20.0, 46.0), top + Vector3(0.0, 10.0, 4.0), white)
	city.add_part(ProcMesh.cylinder(9.0, 9.0, 12.0), white, top + Vector3(0.0, 26.0, 4.0))
	city.add_part(ProcMesh.sphere(9.0, 1.5), white, top + Vector3(0.0, 33.0, 4.0))
	city.add_part(ProcMesh.cylinder(1.6, 1.6, 7.0), white, top + Vector3(0.0, 48.0, 4.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			city.add_part(ProcMesh.sphere(4.0, 1.4), white, top + Vector3(11.0 * sx, 23.0, 4.0 + 14.0 * sz))
	city.add_box(Vector3(8.0, 44.0, 8.0), top + Vector3(0.0, 22.0, 26.0), white)
	city.add_part(ProcMesh.sphere(4.5, 1.4), white, top + Vector3(0.0, 45.0, 26.0))


static func _louvre(city: CityGenerator, at: Vector3) -> void:
	var palace := CityGenerator.facade_material({"roof": Color(0.3, 0.32, 0.37), "floor_h": 5.0, "ground_h": 6.0, "bay": 3.6, "shopfronts": false, "lit_ratio": 0.2}, "pierre", Color(0.86, 0.81, 0.7))
	city.add_box(Vector3(150.0, 22.0, 18.0), at + Vector3(0.0, 11.0, -26.0), palace)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 22.0, -26.0), Vector2(75.0, 9.0), at + Vector3(0.0, 28.0, -26.0), Vector2(73.0, 6.0)), slate())
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(18.0, 22.0, 44.0), at + Vector3(66.0 * side, 11.0, 5.0), palace)
		city.add_mesh(ProcMesh.frustum(at + Vector3(66.0 * side, 22.0, 5.0), Vector2(9.0, 22.0), at + Vector3(66.0 * side, 28.0, 5.0), Vector2(6.0, 20.0)), slate())
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.65, 0.72, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.6
	glass.roughness = 0.05
	var pyramid := ProcMesh.frustum(at + Vector3(0.0, 0.0, 10.0), Vector2(17.0, 17.0), at + Vector3(0.0, 21.0, 10.0), Vector2(0.3, 0.3))
	city.add_mesh(pyramid, glass, true)
	city.add_mesh(pyramid, lattice(Color(0.2, 0.2, 0.22), 2.6, 0.4, 0.05))


# --- Bordeaux ------------------------------------------------------------------------------------

## Place de la Bourse (bâtiments en U ouverts sur la Garonne, fontaine des Trois-Grâces)
## et miroir d'eau sur le quai.
static func _bourse(city: CityGenerator, at: Vector3) -> void:
	var facade := CityGenerator.facade_material({"roof": Color(0.3, 0.32, 0.36), "floor_h": 4.0, "ground_h": 5.0, "bay": 3.6, "shopfronts": false, "lit_ratio": 0.6}, "pierre", Color(0.91, 0.85, 0.7))
	city.add_box(Vector3(14.0, 18.0, 110.0), at + Vector3(-45.0, 9.0, 0.0), facade)
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(46.0, 18.0, 14.0), at + Vector3(-29.0, 9.0, 48.0 * side), facade)
	var s := city.stone(Color(0.8, 0.76, 0.66))
	city.add_part(ProcMesh.cylinder(6.0, 6.0, 0.8), s, at + Vector3(-20.0, 0.4, 0.0), Vector3(12.0, 0.8, 12.0))
	city.add_part(ProcMesh.cylinder(0.9, 1.2, 9.0), bronze(), at + Vector3(-20.0, 4.5, 0.0))
	var mirror := PlaneMesh.new()
	mirror.size = Vector2(44.0, 112.0)
	city.add_part(mirror, city.water_material(0.04), at + Vector3(33.0, 0.02, 0.0))


## Esplanade des Quinconces : colonne des Girondins et bassins.
static func _girondins(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.86, 0.8, 0.66))
	city.add_box(Vector3(10.0, 6.0, 10.0), at + Vector3(0.0, 3.0, 0.0), s)
	city.add_part(ProcMesh.cylinder(1.5, 1.8, 37.0), s, at + Vector3(0.0, 24.5, 0.0), Vector3(3.6, 37.0, 3.6))
	var statue := CapsuleMesh.new()
	statue.radius = 1.0
	statue.height = 5.0
	city.add_part(statue, bronze(), at + Vector3(0.0, 45.5, 0.0))
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(22.0, 0.8, 12.0), at + Vector3(0.0, 0.4, 22.0 * side), s)
		city.add_part(ProcMesh.cylinder(0.0, 3.0, 7.0), bronze(), at + Vector3(0.0, 4.3, 22.0 * side))


## Pont Jacques Chaban-Delmas : quatre pylônes de levage plantés dans la Garonne.
static func _chaban(city: CityGenerator, at: Vector3) -> void:
	var steel := ProcMesh.material(Color(0.82, 0.84, 0.85), 0.35, 0.7)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			city.add_box(Vector3(5.0, 82.0, 5.0), at + Vector3(55.0 * sx, 36.0, 8.0 * sz), steel)
		city.add_box(Vector3(5.0, 3.0, 21.0), at + Vector3(55.0 * sx, 76.0, 0.0), steel, false)
	city.add_box(Vector3(105.0, 3.0, 12.0), at + Vector3(0.0, 70.0, 0.0), lattice(Color(0.8, 0.82, 0.84), 1.8), false)


static func _cathedrale_bordeaux(city: CityGenerator, at: Vector3) -> void:
	_gothic(city, at + Vector3(-12.0, 0.0, 0.0), 88.0, 30.0, 29.0, 50.0, 0.0, 31.0, Color(0.86, 0.8, 0.66))
	var s := city.stone(Color(0.84, 0.78, 0.64))
	var pey := at + Vector3(48.0, 0.0, 0.0) # tour Pey-Berland, isolée du chevet
	city.add_box(Vector3(10.0, 50.0, 10.0), pey + Vector3(0.0, 25.0, 0.0), s)
	city.add_mesh(ProcMesh.frustum(pey + Vector3(0.0, 50.0, 0.0), Vector2(4.0, 4.0), pey + Vector3(0.0, 64.0, 0.0), Vector2(0.2, 0.2)), s)
	city.add_part(ProcMesh.sphere(1.0), gold(), pey + Vector3(0.0, 65.5, 0.0))


static func _grosse_cloche(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.82, 0.76, 0.62))
	for side: float in [-1.0, 1.0]:
		var c := at + Vector3(7.0 * side, 0.0, 0.0)
		city.add_part(ProcMesh.cylinder(4.5, 4.5, 26.0), s, c + Vector3.UP * 13.0, Vector3(9.0, 26.0, 9.0))
		city.add_part(ProcMesh.cylinder(0.0, 5.0, 9.0), slate(), c + Vector3.UP * 30.5)
	city.add_box(Vector3(6.0, 12.0, 9.0), at + Vector3(0.0, 16.0, 0.0), s) # porte sous la cloche
	city.add_part(ProcMesh.sphere(2.2, 1.2), gold(), at + Vector3(0.0, 24.0, 0.0))


# --- Marseille -----------------------------------------------------------------------------------

static func _notre_dame_garde(city: CityGenerator, at: Vector3) -> void:
	var rock := Assets.surface("beton", 16.0, Color(1.0, 1.02, 0.85)) # calcaire et garrigue
	city.add_mesh(ProcMesh.frustum(at, Vector2(48.0, 48.0), at + Vector3(0.0, 50.0, 0.0), Vector2(18.0, 14.0)), rock, true)
	var top := at + Vector3(0.0, 50.0, 0.0)
	var striped := city.stone(Color(0.85, 0.8, 0.7), Vector2(1.0, 0.5))
	city.add_box(Vector3(12.0, 12.0, 26.0), top + Vector3(0.0, 6.0, -2.0), striped)
	city.add_part(ProcMesh.sphere(4.0, 1.3), striped, top + Vector3(0.0, 13.0, -6.0))
	city.add_box(Vector3(8.0, 30.0, 8.0), top + Vector3(0.0, 15.0, 10.0), striped)
	var statue := CapsuleMesh.new() # la « Bonne Mère »
	statue.radius = 1.2
	statue.height = 8.0
	city.add_part(statue, gold(), top + Vector3(0.0, 34.0, 10.0))


static func _fort_saint_jean(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.82, 0.74, 0.6), Vector2(1.0, 0.5))
	city.add_box(Vector3(40.0, 12.0, 40.0), at + Vector3(0.0, 6.0, 0.0), s)
	city.add_part(ProcMesh.cylinder(7.0, 7.5, 26.0), s, at + Vector3(12.0, 13.0, 12.0), Vector3(14.0, 26.0, 14.0)) # tour du Roi René
	city.add_box(Vector3(6.0, 30.0, 6.0), at + Vector3(-14.0, 15.0, -14.0), s) # tour du Fanal


static func _mucem(city: CityGenerator, at: Vector3) -> void:
	city.add_box(Vector3(38.0, 16.0, 38.0), at + Vector3(0.0, 8.0, 0.0), ProcMesh.material(Color(0.1, 0.12, 0.14), 0.1, 0.6))
	city.add_box(Vector3(41.0, 17.0, 41.0), at + Vector3(0.0, 8.5, 0.0), lattice(Color(0.24, 0.23, 0.21), 1.3, 0.0, 0.22), false) # résille
	city.add_box(Vector3(2.0, 0.6, 22.0), at + Vector3(0.0, 14.0, 30.0), ProcMesh.material(Color(0.25, 0.25, 0.25), 0.5, 0.6), false) # passerelle vers le fort


static func _major(city: CityGenerator, at: Vector3) -> void:
	var striped := city.stone(Color(0.82, 0.75, 0.6), Vector2(1.4, 0.7))
	var dome := city.stone(Color(0.5, 0.58, 0.5), Vector2(2.0, 0.9))
	city.add_box(Vector3(70.0, 22.0, 24.0), at + Vector3(0.0, 11.0, 0.0), striped)
	city.add_part(ProcMesh.cylinder(10.0, 10.0, 10.0), striped, at + Vector3(14.0, 27.0, 0.0))
	city.add_part(ProcMesh.sphere(10.0, 1.3), dome, at + Vector3(14.0, 33.0, 0.0))
	for k: int in 4:
		city.add_part(ProcMesh.sphere(4.0, 1.3), dome, at + Vector3(-22.0 + k * 14.0, 23.0, 0.0))
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(7.0, 36.0, 7.0), at + Vector3(-33.0, 18.0, 8.0 * side), striped)
		city.add_part(ProcMesh.sphere(3.5, 1.3), dome, at + Vector3(-33.0, 37.0, 8.0 * side))


## Ombrière du Vieux-Port : auvent miroir sur pilotis.
static func _ombriere(city: CityGenerator, at: Vector3) -> void:
	var steel := ProcMesh.material(Color(0.7, 0.7, 0.72), 0.3, 0.8)
	for sx: float in [-1.0, 1.0]:
		for k: int in 4:
			city.add_part(ProcMesh.cylinder(0.25, 0.25, 6.0), steel, at + Vector3(8.0 * sx, 3.0, -30.0 + k * 20.0), Vector3(0.5, 6.0, 0.5))
	city.add_box(Vector3(22.0, 0.3, 80.0), at + Vector3(0.0, 6.15, 0.0), ProcMesh.material(Color(0.85, 0.85, 0.88), 0.02, 1.0), false)


static func _velodrome(city: CityGenerator, at: Vector3) -> void:
	var concrete := city.stone(Color(0.72, 0.7, 0.66), Vector2(3.0, 1.5), 0.4)
	var roof := ProcMesh.material(Color(0.95, 0.95, 0.95), 0.3, 0.2)
	for k: int in 32:
		var a := k * TAU / 32.0
		var radial := Vector3(cos(a), 0.0, sin(a))
		var rot := atan2(radial.x, radial.z)
		city.add_box(Vector3(9.5, 18.0, 6.0), at + Vector3(radial.x * 44.0, 9.0, radial.z * 36.0), concrete, true, rot)
		city.add_box(Vector3(10.5, 0.6, 16.0), at + Vector3(radial.x * 40.0, 22.0, radial.z * 32.0), roof, false, rot)
	var pitch_mat := Assets.surface("herbe", 4.0, Color(1.1, 1.15, 0.95))
	city.add_box(Vector3(60.0, 0.05, 40.0), at + Vector3(0.0, 0.03, 0.0), pitch_mat, false)


static func _chateau_if(city: CityGenerator, at: Vector3) -> void:
	var base := Vector3(at.x, CityGenerator.RIVER_BED, at.z)
	var rock := Assets.surface("beton", 18.0, Color(1.5, 1.46, 1.35))
	city.add_mesh(ProcMesh.frustum(base, Vector2(45.0, 30.0), base + Vector3(0.0, 15.0, 0.0), Vector2(30.0, 18.0)), rock, true)
	var s := city.stone(Color(0.84, 0.76, 0.6))
	var top := base + Vector3(0.0, 15.0, 0.0)
	city.add_box(Vector3(24.0, 12.0, 24.0), top + Vector3(0.0, 6.0, 0.0), s)
	for k: int in 3:
		var a := k * TAU / 3.0
		city.add_part(ProcMesh.cylinder(4.0, 4.0, 16.0), s, top + Vector3(cos(a) * 12.0, 8.0, sin(a) * 12.0), Vector3(8.0, 16.0, 8.0))


# --- Lyon ----------------------------------------------------------------------------------------

## Colline de Fourvière : basilique aux quatre tours octogonales et tour métallique.
static func _fourviere(city: CityGenerator, at: Vector3) -> void:
	var hill := Assets.surface("herbe", 4.0, Color(0.95, 0.95, 0.85))
	city.add_mesh(ProcMesh.frustum(at, Vector2(62.0, 62.0), at + Vector3(0.0, 42.0, 0.0), Vector2(30.0, 34.0)), hill, true)
	var top := at + Vector3(0.0, 42.0, 0.0)
	var s := city.stone(Color(0.9, 0.87, 0.8))
	city.add_box(Vector3(18.0, 24.0, 42.0), top + Vector3(-8.0, 12.0, 0.0), s)
	city.add_mesh(ProcMesh.frustum(top + Vector3(-8.0, 24.0, 0.0), Vector2(9.0, 21.0), top + Vector3(-8.0, 30.0, 0.0), Vector2(0.4, 20.0)), slate())
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := top + Vector3(-8.0 + 11.0 * sx, 0.0, 21.0 * sz)
			city.add_part(ProcMesh.cylinder(3.4, 4.0, 36.0, 8), s, c + Vector3.UP * 18.0, Vector3(7.0, 36.0, 7.0))
			city.add_part(ProcMesh.cylinder(4.2, 3.6, 2.0, 8), s, c + Vector3.UP * 37.0)
	var statue := CapsuleMesh.new() # la Vierge dorée de la chapelle
	statue.radius = 0.9
	statue.height = 5.6
	city.add_part(statue, gold(), top + Vector3(9.0, 30.0, 16.0))
	city.add_box(Vector3(6.0, 27.0, 6.0), top + Vector3(9.0, 13.5, 16.0), s)
	city.add_mesh(ProcMesh.frustum(top + Vector3(18.0, 0.0, -18.0), Vector2(7.0, 7.0), top + Vector3(18.0, 28.0, -18.0), Vector2(2.6, 2.6)), lattice(Color(0.4, 0.3, 0.24), 2.4))
	city.add_mesh(ProcMesh.frustum(top + Vector3(18.0, 28.0, -18.0), Vector2(2.6, 2.6), top + Vector3(18.0, 80.0, -18.0), Vector2(0.5, 0.5)), lattice(Color(0.4, 0.3, 0.24), 1.6))


## Place Bellecour : sol de gravier rouge, statue équestre de Louis XIV.
static func _bellecour(city: CityGenerator, at: Vector3) -> void:
	city.add_box(Vector3(118.0, 0.04, 118.0), at + Vector3(0.0, 0.02, 0.0), Assets.surface("bitume", 6.0, Color(4.2, 2.2, 1.55)), false)
	var s := city.stone(Color(0.86, 0.82, 0.74))
	city.add_box(Vector3(9.0, 0.6, 7.0), at + Vector3(0.0, 0.3, 0.0), s)
	city.add_box(Vector3(5.0, 4.6, 2.6), at + Vector3(0.0, 2.9, 0.0), s)
	var body := CapsuleMesh.new()
	body.radius = 0.75
	body.height = 3.4
	city.add_part(body, bronze(), at + Vector3(0.0, 7.4, 0.0), Vector3.ZERO, Basis(Vector3.BACK, PI * 0.5))
	var rider := CapsuleMesh.new()
	rider.radius = 0.4
	rider.height = 2.2
	city.add_part(rider, bronze(), at + Vector3(-0.1, 8.9, 0.0))
	city.add_part(ProcMesh.cylinder(0.3, 0.55, 2.0), bronze(), at + Vector3(1.7, 8.5, 0.0), Vector3.ZERO, Basis(Vector3.BACK, -0.6))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			city.add_part(ProcMesh.cylinder(0.16, 0.13, 2.0), bronze(), at + Vector3(1.15 * sx, 6.1, 0.4 * sz))


## Opéra Nouvel : façade néoclassique coiffée d'un demi-cylindre de verre, rouge la nuit.
static func _opera_lyon(city: CityGenerator, at: Vector3) -> void:
	var facade := CityGenerator.facade_material({"roof": Color(0.2, 0.2, 0.22), "floor_h": 6.0, "ground_h": 8.0, "bay": 5.0, "shopfronts": false, "lit_ratio": 0.7}, "pierre", Color(0.85, 0.79, 0.68))
	city.add_box(Vector3(30.0, 20.0, 50.0), at + Vector3(0.0, 10.0, 0.0), facade)
	city.add_part(ProcMesh.cylinder(14.0, 14.0, 50.0), lattice(Color(0.12, 0.12, 0.14), 1.6, 0.35, 0.3), at + Vector3(0.0, 20.0, 0.0), Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5))


## Musée des Confluences : nuage d'acier sur pilotis et cristal de verre.
static func _confluences(city: CityGenerator, at: Vector3) -> void:
	var steel := ProcMesh.material(Color(0.62, 0.64, 0.67), 0.22, 0.85)
	var glass := ProcMesh.material(Color(0.16, 0.22, 0.26), 0.05, 0.6)
	for k: int in 6:
		city.add_part(ProcMesh.cylinder(1.4, 1.8, 9.0), city.stone(Color(0.7, 0.7, 0.7), Vector2.ONE, 0.0), at + Vector3(-40.0 + 15.0 * k, 4.5, 8.0 if k % 2 == 0 else -8.0), Vector3(3.2, 9.0, 3.2))
	city.add_mesh(ProcMesh.frustum(at + Vector3(-12.0, 9.0, 0.0), Vector2(34.0, 15.0), at + Vector3(-8.0, 20.0, 1.0), Vector2(43.0, 23.0)), steel, true)
	city.add_mesh(ProcMesh.frustum(at + Vector3(-8.0, 20.0, 1.0), Vector2(43.0, 23.0), at + Vector3(-14.0, 31.0, -3.0), Vector2(26.0, 10.0)), steel, true)
	city.add_mesh(ProcMesh.frustum(at + Vector3(47.0, 0.0, 0.0), Vector2(11.0, 16.0), at + Vector3(42.0, 27.0, 3.0), Vector2(4.0, 6.0)), glass, true)


## Tour Part-Dieu, dite « le Crayon ».
static func _part_dieu(city: CityGenerator, at: Vector3) -> void:
	var ochre := city.stone(Color(0.72, 0.5, 0.36), Vector2.ONE, 0.0)
	var glass := ProcMesh.material(Color(0.1, 0.11, 0.13), 0.08, 0.5)
	city.add_part(ProcMesh.cylinder(19.0, 19.0, 142.0, 48), glass, at + Vector3(0.0, 71.0, 0.0), Vector3(34.0, 142.0, 34.0))
	for k: int in 42:
		var a := k * TAU / 42.0
		city.add_box(Vector3(1.3, 142.0, 0.9), at + Vector3(sin(a) * 19.2, 71.0, cos(a) * 19.2), ochre, false, a)
	for k: int in 9:
		city.add_part(ProcMesh.cylinder(19.5, 19.5, 1.2, 48), ochre, at + Vector3(0.0, 6.0 + k * 17.0, 0.0))
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 142.0, 0.0), Vector2(13.4, 13.4), at + Vector3(0.0, 165.0, 0.0), Vector2(0.3, 0.3)), glass)


# --- Éléments classiques -------------------------------------------------------------------------

## Rangée de colonnes de `a` à `b` (pieds), avec bases et chapiteaux.
static func _columns(city: CityGenerator, a: Vector3, b: Vector3, count: int, h: float, r: float, mat: Material) -> void:
	for k: int in count:
		var p := a.lerp(b, float(k) / maxi(count - 1, 1))
		city.add_part(ProcMesh.cylinder(r * 0.86, r, h, 16), mat, p + Vector3.UP * h * 0.5, Vector3(r * 1.6, h, r * 1.6))
		for y: float in [r * 0.3, h - r * 0.3]:
			city.add_box(Vector3(r * 2.7, r * 0.6, r * 2.7), p + Vector3.UP * y, mat, false)


## Fronton triangulaire d'axe z, posé en `at`.
static func _pediment(city: CityGenerator, at: Vector3, width: float, height: float, depth: float, mat: Material) -> void:
	city.add_mesh(ProcMesh.frustum(at, Vector2(width * 0.5, depth * 0.5), at + Vector3.UP * height, Vector2(0.05, depth * 0.5)), mat)


## Dôme sur tambour à colonnes, lanternon.
static func _dome(city: CityGenerator, at: Vector3, r: float, drum: float, rise: float, wall: Material, skin: Material) -> void:
	city.add_part(ProcMesh.cylinder(r * 0.95, r * 0.95, drum, 32), wall, at + Vector3.UP * drum * 0.5)
	for k: int in 16:
		var a := k * TAU / 16.0
		city.add_part(ProcMesh.cylinder(r * 0.06, r * 0.07, drum * 0.86, 8), wall, at + Vector3(cos(a) * r * 1.05, drum * 0.45, sin(a) * r * 1.05))
		city.add_box(Vector3(r * 0.14, drum * 0.5, 0.1), at + Vector3(cos(a + 0.196) * r * 0.95, drum * 0.45, sin(a + 0.196) * r * 0.95), Assets.mat("vitre"), false, PI * 0.5 - a - 0.196)
	city.add_part(ProcMesh.cylinder(r * 1.14, r * 1.14, drum * 0.1, 32), wall, at + Vector3.UP * drum * 0.93)
	city.add_part(ProcMesh.sphere(r * 0.94, rise), skin, at + Vector3.UP * drum)
	var top := at + Vector3.UP * (drum + r * 0.94 * rise)
	city.add_part(ProcMesh.cylinder(r * 0.16, r * 0.2, r * 0.4, 12), wall, top + Vector3.UP * r * 0.12)
	city.add_part(ProcMesh.cylinder(0.02, r * 0.17, r * 0.6, 12), skin, top + Vector3.UP * r * 0.6)


# --- Nantes, suite -------------------------------------------------------------------------------

static func _elephant(city: CityGenerator, at: Vector3) -> void:
	city.add_part(Assets.mesh("props/props", "elephant"), null, at + Vector3(0.0, 0.0, 6.0), Vector3(5.0, 16.0, 10.0))
	var steel := lattice(Color(0.5, 0.52, 0.54), 3.2, 0.0, 0.07) # nef des Machines
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(1.0, 12.0, 40.0), at + Vector3(24.0 * side, 6.0, -5.0), steel)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 12.0, -20.0), Vector2(25.0, 7.0), at + Vector3(0.0, 17.0, -20.0), Vector2(25.0, 0.2)), steel)


## Tour LU : fût blanc, bandes bleues et rouges, dôme ajouré et ange doré.
static func _tour_lu(city: CityGenerator, at: Vector3) -> void:
	var white := city.stone(Color(0.92, 0.9, 0.85), Vector2(0.6, 0.3), 0.6)
	var blue := ProcMesh.material(Color(0.06, 0.16, 0.42), 0.4)
	var red := ProcMesh.material(Color(0.55, 0.06, 0.05), 0.4)
	city.add_box(Vector3(52.0, 11.0, 26.0), at + Vector3(0.0, 5.5, -12.0), CityGenerator.facade_material({"floor_h": 4.6, "ground_h": 5.0, "bay": 3.4, "shopfronts": false, "lit_ratio": 0.6}, "brique", Color.WHITE))
	city.add_box(Vector3(13.0, 15.0, 13.0), at + Vector3(0.0, 7.5, 8.0), white)
	var t := at + Vector3(0.0, 15.0, 8.0)
	city.add_part(ProcMesh.cylinder(4.8, 5.4, 12.0, 32), white, t + Vector3.UP * 6.0)
	city.add_part(ProcMesh.cylinder(5.6, 5.6, 1.4, 32), blue, t + Vector3.UP * 12.0)
	for k: int in 8:
		var a := k * TAU / 8.0
		city.add_part(ProcMesh.cylinder(0.35, 0.4, 5.0, 10), white, t + Vector3(cos(a) * 4.4, 15.0, sin(a) * 4.4))
		city.add_part(ProcMesh.sphere(0.8), gold(), t + Vector3(cos(a) * 5.6, 13.0, sin(a) * 5.6))
	city.add_part(ProcMesh.cylinder(5.4, 5.4, 0.9, 32), red, t + Vector3.UP * 17.6)
	city.add_part(ProcMesh.sphere(4.9, 1.25), blue, t + Vector3.UP * 18.0)
	for k: int in 12:
		var a := k * TAU / 12.0
		city.add_box(Vector3(0.35, 0.35, 3.6), t + Vector3(sin(a) * 4.0, 21.4, cos(a) * 4.0), gold(), false, a)
	city.add_part(ProcMesh.cylinder(0.3, 1.0, 3.4, 12), gold(), t + Vector3.UP * 25.6)


# --- Paris, suite --------------------------------------------------------------------------------

## Opéra Garnier : loggia à colonnes, coupole de cuivre verdi, groupes dorés, cage de scène à pignon.
static func _garnier(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.86, 0.8, 0.68))
	var copper := ProcMesh.material(Color(0.24, 0.42, 0.35), 0.55, 0.3)
	var facade := CityGenerator.facade_material({"floor_h": 7.0, "ground_h": 8.0, "bay": 4.4, "shopfronts": false, "lit_ratio": 0.8}, "pierre", Color(0.86, 0.8, 0.68))
	city.add_box(Vector3(52.0, 24.0, 50.0), at + Vector3(0.0, 12.0, -6.0), facade)
	city.add_box(Vector3(56.0, 1.6, 8.0), at + Vector3(0.0, 0.8, 23.5), s)
	city.add_box(Vector3(52.0, 8.0, 4.0), at + Vector3(0.0, 4.0, 21.0), s)
	for k: int in 8:
		_columns(city, at + Vector3(-22.0 + k * 6.3, 8.0, 21.5), at + Vector3(-21.0 + k * 6.3, 8.0, 21.5), 2, 10.0, 0.42, s)
	city.add_box(Vector3(54.0, 5.0, 5.0), at + Vector3(0.0, 20.5, 21.0), s)
	for side: float in [-1.0, 1.0]:
		city.add_part(ProcMesh.cylinder(0.5, 1.9, 6.0, 10), gold(), at + Vector3(23.0 * side, 26.0, 20.0))
		city.add_part(ProcMesh.sphere(1.0), gold(), at + Vector3(23.0 * side, 29.6, 20.0))
		city.add_part(ProcMesh.sphere(6.0, 1.2), copper, at + Vector3(26.0 * side, 22.0, -8.0))
	city.add_part(ProcMesh.cylinder(13.0, 13.5, 6.0, 40), s, at + Vector3(0.0, 27.0, 2.0))
	city.add_part(ProcMesh.sphere(13.0, 1.1), copper, at + Vector3(0.0, 30.0, 2.0))
	city.add_part(ProcMesh.cylinder(1.6, 2.6, 3.4, 12), gold(), at + Vector3(0.0, 38.6, 2.0))
	city.add_box(Vector3(30.0, 20.0, 18.0), at + Vector3(0.0, 34.0, -20.0), s)
	_pediment(city, at + Vector3(0.0, 44.0, -20.0), 32.0, 8.0, 19.0, copper)


static func _concorde(city: CityGenerator, at: Vector3) -> void:
	var granite := city.stone(Color(0.7, 0.5, 0.4), Vector2(6.0, 6.0), 0.0)
	var s := city.stone(Color(0.8, 0.77, 0.7))
	city.add_box(Vector3(5.0, 5.0, 5.0), at + Vector3(0.0, 2.5, 0.0), s)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 5.0, 0.0), Vector2(1.25, 1.25), at + Vector3(0.0, 27.0, 0.0), Vector2(0.8, 0.8)), granite)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 27.0, 0.0), Vector2(0.8, 0.8), at + Vector3(0.0, 29.4, 0.0), Vector2(0.02, 0.02)), gold())
	for side: float in [-1.0, 1.0]: # fontaines des Mers et des Fleuves
		var f := at + Vector3(0.0, 0.0, 23.0 * side)
		city.add_part(ProcMesh.cylinder(8.0, 8.0, 0.9, 40), s, f + Vector3.UP * 0.45, Vector3(13.0, 0.9, 13.0))
		city.add_part(ProcMesh.cylinder(7.5, 7.5, 0.05, 40), city.water_material(0.2), f + Vector3.UP * 0.92)
		for lvl: Vector3 in [Vector3(3.6, 3.2, 0.5), Vector3(2.0, 5.4, 0.4)]:
			city.add_part(ProcMesh.cylinder(lvl.x, lvl.x * 0.35, lvl.z, 32), bronze(), f + Vector3.UP * lvl.y)
		city.add_part(ProcMesh.cylinder(0.35, 0.9, 6.0, 12), bronze(), f + Vector3.UP * 3.0)


static func _invalides(city: CityGenerator, at: Vector3) -> void:
	var facade := CityGenerator.facade_material({"roof": Color(0.26, 0.28, 0.32), "floor_h": 4.6, "ground_h": 5.0, "bay": 3.6, "shopfronts": false, "lit_ratio": 0.4}, "pierre", Color(0.84, 0.79, 0.68))
	var s := city.stone(Color(0.86, 0.81, 0.7))
	city.add_box(Vector3(66.0, 16.0, 11.0), at + Vector3(0.0, 8.0, -28.0), facade)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 16.0, -28.0), Vector2(33.0, 5.6), at + Vector3(0.0, 21.0, -28.0), Vector2(31.0, 0.3)), slate())
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(11.0, 16.0, 44.0), at + Vector3(27.5 * side, 8.0, 0.0), facade)
		city.add_mesh(ProcMesh.frustum(at + Vector3(27.5 * side, 16.0, 0.0), Vector2(5.6, 22.0), at + Vector3(27.5 * side, 21.0, 0.0), Vector2(0.3, 20.0)), slate())
	city.add_box(Vector3(28.0, 26.0, 28.0), at + Vector3(0.0, 13.0, 10.0), s)
	_columns(city, at + Vector3(-8.0, 0.0, 26.0), at + Vector3(8.0, 0.0, 26.0), 6, 20.0, 0.9, s)
	_pediment(city, at + Vector3(0.0, 20.0, 25.0), 21.0, 5.0, 4.0, s)
	_dome(city, at + Vector3(0.0, 26.0, 10.0), 11.0, 16.0, 1.45, s, gold())


static func _pantheon(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.84, 0.8, 0.71), Vector2(1.1, 0.55))
	city.add_box(Vector3(24.0, 22.0, 54.0), at + Vector3(0.0, 11.0, -6.0), s)
	city.add_box(Vector3(56.0, 22.0, 20.0), at + Vector3(0.0, 11.0, -8.0), s)
	city.add_box(Vector3(32.0, 1.4, 14.0), at + Vector3(0.0, 0.7, 26.0), s)
	for row: float in [24.0, 29.0]:
		_columns(city, at + Vector3(-12.5, 1.4, row), at + Vector3(12.5, 1.4, row), 6, 18.0, 1.0, s)
	city.add_box(Vector3(29.0, 2.6, 12.0), at + Vector3(0.0, 20.7, 26.0), s)
	_pediment(city, at + Vector3(0.0, 22.0, 26.0), 30.0, 6.0, 12.0, s)
	city.sign_text("AUX GRANDS HOMMES LA PATRIE RECONNAISSANTE", at + Vector3(0.0, 20.7, 32.05), 0.0, 0.7, Color(0.18, 0.16, 0.12))
	_dome(city, at + Vector3(0.0, 22.0, -8.0), 13.0, 20.0, 1.35, s, ProcMesh.material(Color(0.5, 0.52, 0.52), 0.5, 0.4))


## Centre Pompidou : structure blanche à l'extérieur, tuyaux de couleur, escalator rouge en façade.
static func _pompidou(city: CityGenerator, at: Vector3) -> void:
	var s := Vector3(62.0, 36.0, 32.0)
	var c := at + Vector3(0.0, 0.0, -14.0)
	city.add_box(s, c + Vector3.UP * 18.0, CityGenerator.facade_material({"floor_h": 6.0, "ground_h": 6.0, "bay": 3.0, "window_w": 0.86, "window_h": 0.8, "shopfronts": false, "lit_ratio": 0.7}, "beton", Color(0.5, 0.55, 0.58)))
	var white := ProcMesh.material(Color(0.82, 0.83, 0.82), 0.4, 0.3)
	for k: int in 12:
		city.add_part(ProcMesh.cylinder(0.45, 0.45, 38.0, 10), white, c + Vector3(-31.0 + k * 5.636, 19.0, 18.5))
	for k: int in 7:
		city.add_box(Vector3(63.0, 0.5, 0.5), c + Vector3(0.0, 1.5 + k * 6.0, 18.5), white, false)
	for k: int in 11:
		for lvl: int in 6: # croix de contreventement
			for side: float in [-1.0, 1.0]:
				var tie := ProcMesh.box(Vector3(0.14, 8.2, 0.14))
				city.add_part(tie, white, c + Vector3(-28.2 + k * 5.636, 4.5 + lvl * 6.0, 18.5), Vector3.ZERO, Basis(Vector3.BACK, side * 0.75))
	var tube := ProcMesh.material(Color(0.6, 0.04, 0.03), 0.2, 0.2)
	for k: int in 5: # chenille en escalier
		var a := c + Vector3(-28.0 + k * 11.5, 4.0 + k * 6.6, 21.5)
		city.add_part(ProcMesh.cylinder(1.5, 1.5, 10.0, 16), tube, a + Vector3(4.0, 3.0, 0.0), Vector3.ZERO, Basis(Vector3.BACK, -0.93))
		city.add_part(ProcMesh.cylinder(1.5, 1.5, 4.4, 16), tube, a + Vector3(10.0, 6.4, 0.0), Vector3.ZERO, Basis(Vector3.BACK, PI * 0.5))
	var colors: Array[Color] = [Color(0.03, 0.17, 0.45), Color(0.04, 0.33, 0.14), Color(0.7, 0.5, 0.04), Color(0.55, 0.05, 0.05)]
	for k: int in 16:
		city.add_part(ProcMesh.cylinder(1.1 if k % 3 else 1.7, 1.1 if k % 3 else 1.7, 40.0, 14), ProcMesh.material(colors[k % 4], 0.35), c + Vector3(-29.0 + k * 3.9, 20.0, -17.5))
	for k: int in 4: # prises d'air de la piazza
		var p := at + Vector3(-24.0 + k * 5.0, 0.0, 26.0)
		city.add_part(ProcMesh.cylinder(0.9, 0.9, 5.0, 16), white, p + Vector3.UP * 2.5, Vector3(1.6, 5.0, 1.6))
		city.add_part(ProcMesh.cylinder(1.5, 0.9, 1.8, 16), white, p + Vector3(0.0, 5.4, 0.6), Vector3.ZERO, Basis(Vector3.RIGHT, 0.8))


## Cabaret au moulin rouge, au pied de la butte.
static func _moulin(city: CityGenerator, at: Vector3) -> void:
	var red := ProcMesh.material(Color(0.5, 0.03, 0.03), 0.5)
	city.add_box(Vector3(46.0, 11.0, 30.0), at + Vector3(0.0, 5.5, -8.0), CityGenerator.facade_material({"floor_h": 3.4, "ground_h": 4.4, "bay": 3.0, "shopfronts": true, "lit_ratio": 0.8}, "enduit", Color(0.6, 0.2, 0.16)))
	var m := at + Vector3(0.0, 11.0, -2.0)
	city.add_part(ProcMesh.cylinder(3.4, 5.2, 11.0, 12), red, m + Vector3.UP * 5.5)
	city.add_part(ProcMesh.cylinder(0.2, 4.0, 3.6, 12), red, m + Vector3.UP * 12.6)
	for k: int in 3:
		city.add_box(Vector3(1.2, 1.6, 0.2), m + Vector3(0.0, 3.0 + k * 2.6, 4.9 - k * 0.42), ProcMesh.material(Color(1.0, 0.7, 0.3), 0.4, 0.0, 1.5), false)
	var bulbs := ProcMesh.material(Color(1.0, 0.32, 0.2), 0.4, 0.0, 2.2)
	for k: int in 4: # ailes
		var turn := Basis(Vector3.BACK, k * PI * 0.5 + 0.5)
		city.add_part(ProcMesh.box(Vector3(0.3, 11.0, 0.2)), red, m + Vector3(0.0, 11.0, 5.0) + turn.y * 5.5, Vector3.ZERO, turn)
		for i: int in 7:
			city.add_part(ProcMesh.box(Vector3(2.2, 0.14, 0.12)), bulbs, m + Vector3(0.0, 11.0, 5.05) + turn.y * (3.4 + i * 1.15) + turn.x * 1.1, Vector3.ZERO, turn)
	city.sign_text("CABARET", at + Vector3(0.0, 9.4, 7.12), 0.0, 1.7, Color(1.0, 0.35, 0.25), true)


## Grande Arche : cube évidé dans l'axe de l'arc de Triomphe.
static func _grande_arche(city: CityGenerator, at: Vector3) -> void:
	var skin := CityGenerator.facade_material({"floor_h": 3.4, "ground_h": 4.0, "bay": 3.4, "window_w": 0.74, "window_h": 0.7, "shopfronts": false, "lit_ratio": 0.5}, "beton", Color(0.86, 0.87, 0.87))
	var white := city.stone(Color(0.9, 0.9, 0.88), Vector2(2.0, 2.0), 0.0)
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(64.0, 68.0, 12.0), at + Vector3(0.0, 37.0, 26.0 * side), skin)
	city.add_box(Vector3(64.0, 10.0, 64.0), at + Vector3(0.0, 71.0, 0.0), white)
	for k: int in 6: # parvis en gradins
		city.add_box(Vector3(64.0 - k * 3.0, 0.5, 40.0), at + Vector3(0.0, 0.25 + k * 0.5, 0.0), white)
	city.add_mesh(ProcMesh.frustum(at + Vector3(4.0, 16.0, 0.0), Vector2(13.0, 13.0), at + Vector3(4.0, 19.0, 0.0), Vector2(11.0, 12.0)), ProcMesh.material(Color(0.88, 0.88, 0.86), 0.7)) # nuage de toile


# --- Bordeaux, suite -----------------------------------------------------------------------------

static func _grand_theatre(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.9, 0.84, 0.68))
	var facade := CityGenerator.facade_material({"roof": Color(0.3, 0.32, 0.36), "floor_h": 5.0, "ground_h": 6.0, "bay": 3.8, "shopfronts": false, "lit_ratio": 0.6}, "pierre", Color(0.9, 0.84, 0.68))
	city.add_box(Vector3(44.0, 18.0, 38.0), at + Vector3(0.0, 9.0, -6.0), facade)
	city.add_box(Vector3(46.0, 1.0, 10.0), at + Vector3(0.0, 0.5, 17.0), s)
	_columns(city, at + Vector3(-20.0, 1.0, 19.5), at + Vector3(20.0, 1.0, 19.5), 12, 12.5, 0.78, s)
	city.add_box(Vector3(45.0, 2.6, 9.0), at + Vector3(0.0, 14.8, 17.0), s)
	city.add_box(Vector3(45.0, 1.3, 1.0), at + Vector3(0.0, 16.8, 20.6), s, false)
	for k: int in 12: # les muses
		var p := at + Vector3(-20.0 + k * 3.636, 17.4, 20.6)
		city.add_part(ProcMesh.cylinder(0.24, 0.46, 1.9, 10), s, p + Vector3.UP * 0.95)
		city.add_part(ProcMesh.sphere(0.24), s, p + Vector3.UP * 2.1)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 18.0, -8.0), Vector2(20.0, 15.0), at + Vector3(0.0, 25.0, -8.0), Vector2(15.0, 5.0)), slate())


static func _porte_cailhau(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.86, 0.8, 0.66))
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(4.6, 22.0, 8.0), at + Vector3(5.0 * side, 11.0, 0.0), s)
		city.add_part(ProcMesh.cylinder(2.8, 2.8, 25.0, 20), s, at + Vector3(7.4 * side, 12.5, 3.2), Vector3(4.6, 25.0, 4.6))
		city.add_part(ProcMesh.cylinder(0.05, 3.3, 9.0, 20), slate(), at + Vector3(7.4 * side, 29.5, 3.2))
	city.add_box(Vector3(6.0, 15.0, 8.0), at + Vector3(0.0, 14.5, 0.0), s) # au-dessus du passage
	for k: int in 9:
		city.add_box(Vector3(1.0, 1.4, 0.6), at + Vector3(-7.0 + k * 1.75, 22.6, 4.0), s, false)
	city.add_mesh(ProcMesh.frustum(at + Vector3(0.0, 22.0, 0.0), Vector2(7.6, 4.2), at + Vector3(0.0, 33.0, 0.0), Vector2(3.0, 0.3)), slate())
	for k: int in 3:
		city.add_box(Vector3(1.5, 2.6, 0.2), at + Vector3(-3.4 + k * 3.4, 17.0, 4.05), ProcMesh.material(Color(0.03, 0.035, 0.04), 0.2), false)


## Cité du Vin : volute de verre et d'aluminium doré autour d'une tour.
static func _cite_du_vin(city: CityGenerator, at: Vector3) -> void:
	var skin := ProcMesh.material(Color(0.68, 0.6, 0.42), 0.22, 0.85)
	var glass := ProcMesh.material(Color(0.2, 0.27, 0.27), 0.06, 0.6)
	for k: int in 20:
		var t := k / 19.0
		var r := lerpf(23.0, 9.0, sin(t * PI * 0.5)) + sin(t * PI) * 3.0
		var o := Vector3(cos(t * 3.4), 0.0, sin(t * 3.4)) * lerpf(2.0, 7.0, t)
		var ring := city.add_part(ProcMesh.cylinder(r * 0.98, r, 2.75, 40), skin if k % 3 else glass, at + o + Vector3.UP * (1.3 + k * 2.6))
		ring.scale = Vector3(1.0, 1.0, 0.72)
		ring.rotation.y = t * 1.6
	city.add_collider(ProcMesh.box_shape(Vector3(38.0, 40.0, 28.0)), Transform3D(Basis(), at + Vector3.UP * 20.0))
	city.add_part(ProcMesh.cylinder(5.0, 8.5, 6.0, 32), glass, at + Vector3(-6.5, 55.0, -1.8))


# --- Marseille, suite ----------------------------------------------------------------------------

## Forêt de mâts du Vieux-Port : voiliers et pointus de part et d'autre des pontons.
static func _bateaux(city: CityGenerator, at: Vector3) -> void:
	var wood := Assets.mat("bois")
	var rng := city._rng
	for row: int in 4:
		var z := at.z - 36.0 + row * 24.0
		city._batch_box("ponton", Vector3(170.0, 0.25, 2.0), Vector3(at.x, -0.45, z), wood, true)
		for k: int in 34:
			for side: float in [-1.0, 1.0]:
				if rng.randf() < 0.12:
					continue
				var small := rng.randf() < 0.45
				var xf := Transform3D(Basis(Vector3.UP, 0.0 if side < 0.0 else PI).scaled(Vector3.ONE * rng.randf_range(0.85, 1.1)),
					Vector3(at.x - 82.0 + k * 4.9, CityGenerator.WATER_LEVEL - 0.05, z + side * (4.2 if small else 6.0)))
				city._prop("pointu" if small else "voilier", xf, 600.0)


## Tour CMA CGM : deux voiles de verre bleu qui se pincent puis s'évasent.
static func _cma_cgm(city: CityGenerator, at: Vector3) -> void:
	var glass := ProcMesh.material(Color(0.08, 0.17, 0.27), 0.1, 0.6)
	var slab := ProcMesh.material(Color(0.55, 0.62, 0.68), 0.35, 0.4)
	for wing: Array in [[Vector3(-5.0, 0.0, -4.0), 147.0, 13.0, 1.5], [Vector3(9.0, 0.0, 6.0), 116.0, 8.0, -3.5]]:
		var h: float = wing[1]
		var half := func(t: float) -> Vector2: return Vector2(1.0, 0.62) * float(wing[2]) * (1.0 - sin(t * PI) * 0.21)
		var off := func(t: float) -> Vector3: return at + (wing[0] as Vector3) + Vector3(sin(t * PI * 0.5) * float(wing[3]), t * h, 0.0)
		for k: int in 12:
			city.add_mesh(ProcMesh.frustum(off.call(k / 12.0), half.call(k / 12.0), off.call((k + 1) / 12.0), half.call((k + 1) / 12.0)), glass, k == 0)
		for k: int in int(h / 3.8):
			var t := (k + 1) * 3.8 / h
			var w: Vector2 = half.call(t)
			city._batch_box("cma_dalle", Vector3(w.x * 2.0 + 0.3, 0.5, w.y * 2.0 + 0.3), off.call(t), slab, false)


## Palais Longchamp : château d'eau central, colonnades en ailes, cascade.
static func _longchamp(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.88, 0.82, 0.68))
	var c := at + Vector3(0.0, 0.0, -12.0)
	city.add_box(Vector3(18.0, 24.0, 12.0), c + Vector3(0.0, 12.0, 0.0), s)
	_columns(city, c + Vector3(-7.5, 6.0, 7.0), c + Vector3(7.5, 6.0, 7.0), 4, 13.0, 0.8, s)
	city.add_part(ProcMesh.sphere(6.0, 0.9), s, c + Vector3(0.0, 24.0, 0.0))
	for side: float in [-1.0, 1.0]:
		city.add_box(Vector3(18.0, 17.0, 15.0), c + Vector3(40.0 * side, 8.5, -1.0), s)
		city.add_mesh(ProcMesh.frustum(c + Vector3(40.0 * side, 17.0, -1.0), Vector2(9.6, 8.0), c + Vector3(40.0 * side, 21.0, -1.0), Vector2(6.0, 0.4)), Assets.surface("tuile", 2.0))
		_columns(city, c + Vector3(10.5 * side, 2.0, 2.0), c + Vector3(30.0 * side, 2.0, 2.0), 7, 9.0, 0.5, s)
		city.add_box(Vector3(22.0, 1.6, 6.0), c + Vector3(20.5 * side, 11.8, 0.0), s, false)
	for k: int in 4: # cascade en gradins
		city.add_box(Vector3(16.0 + k * 3.0, 4.6 - k * 1.3, 4.0), c + Vector3(0.0, (4.6 - k * 1.3) * 0.5, 9.0 + k * 4.0), s)
		city.add_part(ProcMesh.box(Vector3(12.0 + k * 3.0, 0.06, 3.4)), city.water_material(0.3), c + Vector3(0.0, 4.65 - k * 1.3, 9.0 + k * 4.0))


## Cité radieuse : paquebot de béton sur pilotis, loggias polychromes, toit-terrasse.
static func _cite_radieuse(city: CityGenerator, at: Vector3) -> void:
	var concrete := city.stone(Color(0.7, 0.66, 0.6), Vector2.ONE, 0.0)
	var s := Vector3(92.0, 42.0, 20.0)
	var c := at + Vector3(0.0, 7.0, 0.0)
	city.add_box(s, c + Vector3.UP * 21.0, CityGenerator.facade_material({"floor_h": 2.6, "ground_h": 1.0, "bay": 3.6, "window_w": 0.8, "window_h": 0.72, "recess": 1.2, "shopfronts": false, "lit_ratio": 0.45}, "beton", Color(0.7, 0.66, 0.6)))
	for k: int in 12:
		for side: float in [-1.0, 1.0]:
			city.add_mesh(ProcMesh.frustum(at + Vector3(-42.0 + k * 7.6, 0.0, 4.5 * side), Vector2(0.8, 0.7), at + Vector3(-42.0 + k * 7.6, 7.0, 6.5 * side), Vector2(1.8, 1.2)), concrete, true)
	var colors: Array[Color] = [Color(0.55, 0.05, 0.04), Color(0.05, 0.14, 0.42), Color(0.7, 0.5, 0.05), Color(0.06, 0.28, 0.12), Color(0.75, 0.73, 0.68)]
	var mats: Array[Material] = []
	for col: Color in colors:
		mats.append(ProcMesh.material(col, 0.7))
	for fi: int in 15:
		for b: int in 25:
			var m := (fi * 7 + b * 3 + (fi * b) % 5) % 5
			for side: float in [-1.0, 1.0]:
				city._batch_box("radieuse%d" % m, Vector3(0.16, 2.0, 0.9), c + Vector3(-46.0 + b * 3.68 + 0.08, 2.2 + fi * 2.6, side * 10.4), mats[m], false)
				city._batch_box("radieuse_dalle", Vector3(3.6, 0.7, 0.14), c + Vector3(-44.2 + b * 3.68, 1.5 + fi * 2.6, side * 10.8), concrete, false)
	for k: int in 3:
		city.add_mesh(ProcMesh.frustum(c + Vector3(-28.0 + k * 26.0, 42.0, 0.0), Vector2(2.0, 2.0), c + Vector3(-28.0 + k * 26.0, 49.0, 0.0), Vector2(3.2, 2.8)), concrete)
	city.add_box(Vector3(18.0, 5.0, 9.0), c + Vector3(10.0, 44.5, 0.0), concrete, false)


# --- Lyon, suite ---------------------------------------------------------------------------------

## Grande roue de la place Bellecour.
static func _grande_roue(city: CityGenerator, at: Vector3) -> void:
	var white := ProcMesh.material(Color(0.85, 0.85, 0.85), 0.35, 0.4)
	var neon := ProcMesh.shader_material(CityGenerator.LAMP, {"color": Color(0.75, 0.85, 1.0), "energy": 1.6})
	var hub := at + Vector3.UP * 28.0
	var rim := TorusMesh.new()
	rim.inner_radius = 23.6
	rim.outer_radius = 24.2
	rim.rings = 48
	rim.ring_segments = 8
	for side: float in [-1.6, 1.6]:
		city.add_part(rim, neon, hub + Vector3(side, 0.0, 0.0), Vector3.ZERO, Basis(Vector3.BACK, PI * 0.5))
		for k: int in 12:
			city.add_part(ProcMesh.box(Vector3(0.14, 47.4, 0.14)), white, hub + Vector3(side, 0.0, 0.0), Vector3.ZERO, Basis(Vector3.RIGHT, k * PI / 12.0))
		for leg: float in [-1.0, 1.0]:
			city.add_part(ProcMesh.box(Vector3(0.7, 30.0, 0.7)), white, at + Vector3(side * 2.6, 14.2, 5.5 * leg), Vector3.ZERO, Basis(Vector3.RIGHT, -leg * 0.38))
	city.add_part(ProcMesh.cylinder(1.4, 1.4, 6.0, 20), white, hub, Vector3.ZERO, Basis(Vector3.BACK, PI * 0.5))
	for k: int in 24:
		var a := k * TAU / 24.0
		var p := hub + Vector3(0.0, cos(a), sin(a)) * 24.0
		city.add_box(Vector3(1.9, 1.7, 1.7), p + Vector3.DOWN * 1.5, white, false)
		city.add_box(Vector3(1.94, 0.8, 1.5), p + Vector3.DOWN * 1.2, Assets.mat("vitre"), false)
	city.add_box(Vector3(12.0, 1.0, 16.0), at + Vector3.UP * 0.5, white)


## Théâtres romains de Fourvière : gradins en demi-cercle et orchestre.
static func _theatre_romain(city: CityGenerator, at: Vector3) -> void:
	var s := city.stone(Color(0.72, 0.68, 0.6), Vector2(1.2, 0.5))
	for ring: int in 14:
		var r := 9.0 + ring * 1.35
		var n := 10 + ring
		for k: int in n:
			var a := PI + (k + 0.5) / n * PI
			var size := Vector3(PI * r / n * 1.03, 0.6 + ring * 0.62, 1.36)
			city.add_box(size, at + Vector3(cos(a) * r, size.y * 0.5, sin(a) * r + 6.0), s, ring % 2 == 0, PI * 0.5 - a)
	city.add_part(ProcMesh.cylinder(8.4, 8.4, 0.12, 40), city.stone(Color(0.8, 0.72, 0.62), Vector2(0.6, 0.6), 0.5), at + Vector3(0.0, 0.06, 6.0))
	city.add_box(Vector3(44.0, 1.4, 5.0), at + Vector3(0.0, 0.7, 13.0), s)
	_columns(city, at + Vector3(-12.0, 1.4, 15.0), at + Vector3(12.0, 1.4, 15.0), 5, 5.0, 0.42, s)


# --- Stades --------------------------------------------------------------------------------------

## Anneau de tribunes elliptique (demi-axes x et z, hauteur y) sous une couverture annulaire.
static func _stadium(city: CityGenerator, at: Vector3, s: Vector3, color: Color) -> void:
	var concrete := city.stone(Color(0.72, 0.71, 0.68), Vector2(3.0, 1.5), 0.4)
	var skin := ProcMesh.material(color, 0.35, 0.2)
	var seats := ProcMesh.material(color.lerp(Color(0.25, 0.27, 0.3), 0.5), 0.8)
	var n := 48
	for k: int in n:
		var a := k * TAU / n
		var radial := Vector3(cos(a) * s.x, 0.0, sin(a) * s.z)
		var tangent := Vector3(-sin(a) * s.x, 0.0, cos(a) * s.z)
		var rot := atan2(-tangent.z, tangent.x)
		var width := tangent.length() * TAU / n * 1.06
		if k % 12 != 0: # quatre entrées
			city.add_box(Vector3(width, s.y * 0.62, 3.0), at + radial * 0.97 + Vector3.UP * s.y * 0.31, concrete, true, rot)
		city.add_box(Vector3(width, s.y * 0.36, 0.6), at + radial + Vector3.UP * s.y * 0.8, skin, false, rot)
		for tier: int in 4:
			var q := 0.9 - tier * 0.09
			city.add_box(Vector3(width * q, s.y * (0.62 - tier * 0.15), s.x * 0.085), at + radial * q + Vector3.UP * s.y * (0.31 - tier * 0.075), seats, tier == 3, rot)
	var roof := TorusMesh.new()
	roof.inner_radius = 0.66
	roof.outer_radius = 1.03
	roof.rings = 64
	var mi := city.add_part(roof, ProcMesh.material(Color(0.8, 0.81, 0.82), 0.3, 0.3), at + Vector3.UP * s.y)
	mi.scale = Vector3(s.x, s.y * 0.35, s.z)
	city.add_box(Vector3(105.0, 0.05, 68.0) * minf(s.x * 1.02 / 105.0, 1.0), at + Vector3.UP * 0.05, Assets.surface("herbe", 4.0, Color(1.0, 1.2, 0.9)), false)


## Stade de France : disque plat suspendu à dix-huit aiguilles d'acier.
static func _stade_de_france(city: CityGenerator, at: Vector3) -> void:
	var s := Vector3(112.0, 30.0, 104.0)
	_stadium(city, at, s, Color(0.62, 0.66, 0.68))
	var steel := ProcMesh.material(Color(0.75, 0.76, 0.77), 0.3, 0.6)
	for k: int in 18:
		var a := (k + 0.5) * TAU / 18.0
		var p := at + Vector3(cos(a) * s.x * 0.99, 0.0, sin(a) * s.z * 0.99)
		city.add_part(ProcMesh.cylinder(0.15, 0.8, 58.0, 12), steel, p + Vector3.UP * 29.0)
	city.sign_text("STADE DE FRANCE", at + Vector3(0.0, 21.0, s.z + 0.9), 0.0, 3.2, Color(0.95, 0.95, 0.95), true)
