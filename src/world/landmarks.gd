class_name Landmarks
## Monuments procéduraux des cinq villes, posés sur l'esplanade que leur réserve le profil.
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
