class_name Suburbs
## Îlots de banlieue : cités (barres, tours, parkings, aire de jeux, city-stade), pavillons (jardin,
## haie, garage, allée) et zones commerciales. Construit avec les lots MultiMesh de CityGenerator.

const FLOOR: float = 2.8
const GROUND: float = 3.2 # rez-de-chaussée sans balcon
const TOP: float = CityGenerator.SIDEWALK_H
const ACCENTS: Array[Color] = [Color(0.62, 0.3, 0.16), Color(0.16, 0.34, 0.46), Color(0.72, 0.55, 0.2), Color(0.3, 0.42, 0.28), Color(0.55, 0.52, 0.48), Color(0.45, 0.14, 0.13)]
const SHOPS: Array[Array] = [["HYPER LOIRE", Color(0.7, 0.05, 0.05)], ["BRICO FACILE", Color(0.75, 0.32, 0.02)], ["MEUBLES DU SUD", Color(0.05, 0.16, 0.4)],
	["SPORT & CIE", Color(0.04, 0.3, 0.42)], ["JARDIN VERT", Color(0.08, 0.35, 0.1)], ["LE FRAIS MARCHÉ", Color(0.5, 0.08, 0.2)]]

static var _accents: Array[Material] = []
static var _hip_mesh: ArrayMesh


static func build(city: CityGenerator, r: Rect2, kind: String, block: Vector2i) -> void:
	if _accents.is_empty():
		for c: Color in ACCENTS:
			_accents.append(ProcMesh.material(c, 0.8))
	var inner := r.grow(-CityGenerator.SIDEWALK_W)
	match kind:
		"cite": _cite(city, inner, block)
		"pavillons": _pavillons(city, inner)
		"commerce": _commerce(city, inner, block)
	for b: Array in city.profile.get("boards", []):
		if Vector2i(b[0]) == block:
			_board(city, Vector3(r.position.x + 9.0, TOP, r.end.y - 1.6), b[1])


# --- Cité ----------------------------------------------------------------------------------------

static func _cite(city: CityGenerator, r: Rect2, block: Vector2i) -> void:
	var rng := city._rng
	_lawn(city, r)
	var c := r.get_center()
	var low := GROUND + FLOOR * rng.randi_range(4, 6)
	var high := GROUND + FLOOR * rng.randi_range(8, 11)
	match (block.x + block.y * 2) % 4:
		0: # deux barres face à face, parking au milieu
			_barre(city, Vector2(c.x, r.position.y + 7.0), Vector3(r.size.x - 4.0, high, 12.0), true, 1)
			_barre(city, Vector2(c.x, r.end.y - 7.0), Vector3(r.size.x - 4.0, low, 12.0), true, -1)
			_parking(city, Rect2(r.position.x + 4.0, c.y - 8.0, r.size.x - 30.0, 16.0))
			_play(city, Vector3(r.end.x - 13.0, TOP, c.y), "jeu")
		1: # tours et city-stade
			_tower(city, Vector2(r.position.x + 13.0, r.position.y + 13.0))
			_tower(city, Vector2(r.end.x - 13.0, r.end.y - 13.0))
			_city_stade(city, Vector2(c.x + 13.0, r.position.y + 15.0))
			_parking(city, Rect2(r.position.x + 3.0, r.end.y - 20.0, 38.0, 16.0))
			_play(city, Vector3(r.position.x + 12.0, TOP, c.y + 3.0), "jeu")
		2: # barre en équerre
			_barre(city, Vector2(c.x, r.position.y + 7.0), Vector3(r.size.x - 2.0, low, 12.0), true, 1)
			_barre(city, Vector2(r.position.x + 7.0, c.y + 8.0), Vector3(12.0, high, r.size.y - 20.0), false, 1)
			_parking(city, Rect2(c.x - 14.0, r.end.y - 19.0, 46.0, 16.0))
			_city_stade(city, Vector2(c.x + 10.0, c.y - 4.0))
		3: # tour, barre basse et grande pelouse
			_tower(city, Vector2(c.x + 18.0, r.position.y + 14.0))
			_barre(city, Vector2(c.x, r.end.y - 7.0), Vector3(r.size.x - 6.0, low, 12.0), true, -1)
			_parking(city, Rect2(r.position.x + 3.0, r.position.y + 3.0, 36.0, 16.0))
			_play(city, Vector3(c.x - 14.0, TOP, c.y + 3.0), "jeu")
			for k: int in 3:
				_play(city, Vector3(c.x + 6.0 + k * 8.0, TOP, c.y + 6.0), "banc")
	for k: int in 5: # arbres de la cour, hors des bâtiments et des parkings
		var p := Vector2(rng.randf_range(r.position.x + 3.0, r.end.x - 3.0), c.y + rng.randf_range(-20.0, 20.0))
		if city._free_spot(p, 3.0):
			city._tree(Vector3(p.x, TOP, p.y))


## Barre R+n : volume, balcons filants en colonnes, halls côté cour (`yard` = -1/+1), pignons peints.
static func _barre(city: CityGenerator, c: Vector2, s: Vector3, along_x: bool, yard: int) -> void:
	var st: Dictionary = CityGenerator.STYLES["cite"]
	city._building(s, c, along_x, "cite", st)
	city._occupied.append(Rect2(c.x - s.x * 0.5, c.y - s.z * 0.5, s.x, s.z))
	var accent := _accents[city._rng.randi() % _accents.size()]
	var length := s.x if along_x else s.z
	var depth := s.z if along_x else s.x
	for side: int in [-1, 1]:
		var n := Vector3(0.0, 0.0, side) if along_x else Vector3(side, 0.0, 0.0)
		var face := Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), Vector3(c.x, TOP, c.y) + n * depth * 0.5)
		_loggias(city, face, length, s.y, accent)
		if side == yard:
			var halls := int(length / 18.0)
			for k: int in halls:
				_hall(city, face * Transform3D(Basis(), Vector3((k + 0.5) / halls * length - length * 0.5, 0.0, 0.0)))
	for side: float in [-1.0, 1.0]: # pignons
		var n := Vector3(side, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, side)
		var at := Vector3(c.x, TOP + s.y * 0.5, c.y) + n * (length * 0.5 + 0.03)
		city._batch_box("pignon%d" % accent.get_instance_id(), Vector3(0.06, s.y - 0.4, depth * 0.38) if along_x else Vector3(depth * 0.38, s.y - 0.4, 0.06), at, accent, false)


static func _tower(city: CityGenerator, c: Vector2) -> void:
	var h := GROUND + FLOOR * city._rng.randi_range(13, 18)
	city._building(Vector3(19.0, h, 19.0), c, true, "cite", CityGenerator.STYLES["cite"])
	city._occupied.append(Rect2(c - Vector2.ONE * 9.5, Vector2.ONE * 19.0))
	var accent := _accents[city._rng.randi() % _accents.size()]
	for k: int in 4:
		var f := Basis(Vector3.UP, k * PI * 0.5)
		var face := Transform3D(f, Vector3(c.x, TOP, c.y) + f.z * 9.5)
		_loggias(city, face, 19.0, h, accent)
		if k == 0:
			_hall(city, face)


## Colonnes de balcons calées sur les travées du shader de façade ; paraboles et linge au hasard.
static func _loggias(city: CityGenerator, face: Transform3D, length: float, h: float, accent: Material) -> void:
	var rng := city._rng
	var bays := maxi(int(length / 3.0), 1)
	var bw := length / bays
	for b: int in bays:
		if b % 3 == 1:
			continue
		for fi: int in int((h - GROUND) / FLOOR):
			var xf := face * Transform3D(Basis(), Vector3((b + 0.5) * bw - length * 0.5, GROUND + fi * FLOOR - 0.1, 0.0))
			var wide := xf * Transform3D(Basis.from_scale(Vector3(bw / 3.0, 1.0, 1.0)), Vector3.ZERO)
			city._prop("loggia_dalle", wide, 330.0, city._cornice_mat)
			city._prop("loggia_garde", wide, 330.0, accent)
			var roll := rng.randf()
			if roll < 0.13:
				city._prop("parabole", xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(0.8, 0.95, 1.25)), CityGenerator.MID)
			elif roll < 0.22:
				city._prop("linge", xf * Transform3D(Basis(), Vector3(0.0, 0.35, 1.36)), CityGenerator.MID)


static func _hall(city: CityGenerator, xf: Transform3D) -> void:
	city._prop("hall", xf, 260.0)
	city.add_collider(ProcMesh.box_shape(Vector3(4.2, 0.1, 2.1)), xf * Transform3D(Basis(), Vector3(0.0, 0.05, 1.05)))
	city.hangouts.append(city.global_transform * xf * Transform3D(Basis(), Vector3(0.0, 0.0, 3.4)))


static func _parking(city: CityGenerator, r: Rect2) -> void:
	var c := r.get_center()
	city._occupied.append(r)
	city._batch_box("parking", Vector3(r.size.x, 0.09, r.size.y), Vector3(c.x, TOP + 0.045, c.y), _tarmac(city), false)
	var slots := int(r.size.x / 2.6)
	for k: int in slots + 1:
		for side: float in [-1.0, 1.0]:
			var z := c.y + side * (r.size.y * 0.5 - 2.5)
			city._batch_box("parking_lignes", Vector3(0.1, 0.012, 4.8), Vector3(r.position.x + k * 2.6 + 0.2, TOP + 0.095, z), _white(city), false)
			if k < slots and city._rng.randf() < 0.5:
				city.parked_car(Transform3D(Basis(Vector3.UP, 0.0 if city._rng.randf() < 0.5 else PI), Vector3(r.position.x + (k + 0.5) * 2.6 + 0.2, TOP + 0.09, z)))
	for k: int in 2:
		city._prop("conteneur", Transform3D(Basis(), Vector3(r.end.x + 1.0, TOP + 0.05, c.y - 3.0 + k * 1.6)), CityGenerator.MID)


static func _play(city: CityGenerator, p: Vector3, id: String) -> void:
	city._occupied.append(Rect2(p.x - 4.5, p.z - 3.0, 9.0, 6.0))
	city._prop(id, Transform3D(Basis(), p + Vector3.UP * 0.06), 260.0)
	if id == "jeu":
		city.add_collider(ProcMesh.box_shape(Vector3(1.6, 2.6, 1.6)), Transform3D(Basis(), p + Vector3(-1.9, 1.3, 0.0)))
		city._prop("banc", Transform3D(Basis(), p + Vector3(0.0, 0.05, -4.2)), CityGenerator.MID)


## Terrain multisports clôturé, 26 × 14 m, ouvert aux quatre angles.
static func _city_stade(city: CityGenerator, c: Vector2) -> void:
	city._occupied.append(Rect2(c.x - 13.5, c.y - 7.5, 27.0, 15.0))
	if not city._mats.has("stade"):
		city._mats["stade"] = Assets.surface("bitume", 6.0, Color(1.2, 2.6, 1.9))
	city._batch_box("stade", Vector3(26.0, 0.08, 14.0), Vector3(c.x, TOP + 0.04, c.y), city._mats["stade"], false)
	for x: float in [-12.0, 0.0, 12.0]:
		city._batch_box("parking_lignes", Vector3(0.08, 0.012, 12.6), Vector3(c.x + x, TOP + 0.086, c.y), _white(city), false)
	for z: float in [-6.3, 6.3]:
		city._batch_box("parking_lignes", Vector3(24.0, 0.012, 0.08), Vector3(c.x, TOP + 0.086, c.y + z), _white(city), false)
	for side: float in [-1.0, 1.0]:
		city._prop("but", Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(c.x + side * 12.3, TOP, c.y)), 260.0)
		for k: int in 11:
			city._prop("grille", Transform3D(Basis(), Vector3(c.x - 10.0 + k * 2.0, TOP, c.y + side * 7.0)), 150.0)
		city.add_collider(ProcMesh.box_shape(Vector3(22.0, 3.0, 0.1)), Transform3D(Basis(), Vector3(c.x, TOP + 1.5, c.y + side * 7.0)))


# --- Pavillons -----------------------------------------------------------------------------------

static func _pavillons(city: CityGenerator, r: Rect2) -> void:
	_lawn(city, r)
	var lots := 4
	var w := r.size.x / lots
	for front: float in [-1.0, 1.0]:
		var line := r.position.y if front < 0.0 else r.end.y
		for k: int in lots:
			_pavillon(city, r.position.x + k * w, w, line, front, r.size.y * 0.5)
	_hedge(city, Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y))


## Un lot : maison en retrait, garage accolé, allée, clôture sur rue, jardin derrière.
static func _pavillon(city: CityGenerator, x0: float, lot: float, line: float, front: float, depth: float) -> void:
	var rng := city._rng
	var floors := 2 if rng.randf() < 0.45 else 1
	var s := Vector3(rng.randf_range(9.0, 10.4), 0.6 + 2.7 * floors, rng.randf_range(7.6, 8.8))
	var f := Basis(Vector3.UP, 0.0 if front > 0.0 else PI)
	var setback := rng.randf_range(6.5, 8.5)
	var left := x0 + 1.6
	var garage_left := rng.randf() < 0.5
	var hx := left + s.x * 0.5 + (3.4 if garage_left else 0.0)
	var gx := left + 1.7 if garage_left else left + s.x + 1.7
	var c := Vector3(hx, TOP, line - front * (setback + s.z * 0.5))
	var tint := 1.0 + rng.randf_range(-0.09, 0.06)
	var warm := rng.randf_range(-0.05, 0.05)
	var wall := city._facade_material("pavillons", "crepi")
	city._batch_box("pavillon", s, c + Vector3.UP * s.y * 0.5, wall, true, Color(tint + warm, tint, tint - warm, rng.randf_range(0.01, 1.0)))
	var roof := city._roof_material()
	var hip := _hip()
	var rh := s.z * rng.randf_range(0.27, 0.36)
	city._batch("toit_pavillon", hip, roof, Transform3D(Basis.from_scale(Vector3(s.x + 1.0, rh, s.z + 1.0)), c + Vector3.UP * (s.y + rh * 0.5 - 0.05)))
	city._prop("souche", Transform3D(Basis().scaled(Vector3(0.8, (rh + 0.5) / 3.1, 0.5)), c + Vector3(s.x * 0.22, s.y, 0.0)), 400.0)
	if rng.randf() < 0.6:
		city._prop("parabole" if rng.randf() < 0.4 else "antenne", Transform3D(f, c + Vector3(-s.x * 0.3, s.y + rh * 0.6, 0.0)), CityGenerator.MID)
	# Baies : mêmes calculs que le shader de façade.
	var bays := maxi(int(s.x / 2.9), 1)
	var bw := s.x / bays
	var win := Vector2(bw * 0.42, 2.7 * 0.45)
	var shutter: Material = city._shutters[rng.randi() % city._shutters.size()] if not city._shutters.is_empty() else null
	for back: float in [1.0, -1.0]:
		var face := Transform3D(f * Basis(Vector3.UP, 0.0 if back > 0.0 else PI), c + Vector3(0.0, 0.0, front * back * s.z * 0.5))
		for b: int in bays:
			var x := (b + 0.5) * bw - s.x * 0.5
			if b == 1 and back > 0.0:
				city._prop("porte_pav", face * Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 1.0)), Vector3(x, 0.05, 0.0)), 160.0)
			for fi: int in floors:
				if shutter != null and not (b == 1 and back > 0.0 and fi == 0):
					city._prop("volet", face * Transform3D(Basis.from_scale(Vector3(win.x, win.y, 1.0)), Vector3(x, 0.25 + (fi + 0.45) * 2.7 - win.y * 0.5, 0.0)), 160.0, shutter)
	# Garage et allée
	var gs := Vector3(3.4, 2.75, 6.0)
	var gz := line - front * (setback + 0.6 + gs.z * 0.5)
	if not city._mats.has("crepi"):
		city._mats["crepi"] = Assets.surface("crepi", 2.5, (city.profile["stone"] as Color) / 0.75)
	city._batch_box("garage_mur", gs, Vector3(gx, TOP + gs.y * 0.5, gz), city._mats["crepi"], true)
	city._batch("toit_pavillon", hip, roof, Transform3D(Basis.from_scale(Vector3(gs.x + 0.5, 0.9, gs.z + 0.6)), Vector3(gx, TOP + gs.y + 0.42, gz)))
	city._prop("garage", Transform3D(f, Vector3(gx, TOP + 0.05, line - front * (setback + 0.6))), 160.0)
	city._batch_box("parking", Vector3(3.2, 0.08, setback + 0.6), Vector3(gx, TOP + 0.04, line - front * (setback + 0.6) * 0.5), _tarmac(city), false)
	city._batch_box("allee", Vector3(1.3, 0.08, setback), Vector3(c.x - front * s.x * 0.5 + front * 1.5 * bw, TOP + 0.04, line - front * setback * 0.5), _slab(city), false)
	if rng.randf() < 0.5:
		city.parked_car(Transform3D(f, Vector3(gx, TOP + 0.08, line - front * 3.4)))
	# Clôture sur rue, interrompue par l'allée du garage
	var fence := rng.randi() % 3
	for seg: Vector2 in [Vector2(x0, gx - 1.9), Vector2(gx + 1.9, x0 + lot)]:
		var length := seg.y - seg.x
		if length < 0.5:
			continue
		if fence != 1:
			city._batch_box("muret", Vector3(length, 0.75, 0.22), Vector3((seg.x + seg.y) * 0.5, TOP + 0.375, line - front * 0.2), city._mats["crepi"], true)
		if fence != 0:
			_hedge(city, Vector2(seg.x, line - front * 0.75), Vector2(seg.y, line - front * 0.75))
	city._prop("boite_pav", Transform3D(f, Vector3(gx + 1.7, TOP, line - front * 0.1)), CityGenerator.NEAR)
	_hedge(city, Vector2(x0, line - front * (setback + 2.0)), Vector2(x0, line - front * depth))
	# Jardin
	var garden := line - front * (setback + s.z + 7.0)
	if city.profile.get("pools", false) and rng.randf() < 0.35:
		city._batch_box("margelle", Vector3(8.4, 0.12, 4.6), Vector3(hx, TOP + 0.06, garden), _slab(city), false)
		if not city._mats.has("piscine"):
			city._mats["piscine"] = ProcMesh.shader_material(CityGenerator.WATER, {"wave": 0.12, "deep": Color(0.05, 0.38, 0.5)})
		city._batch("piscine", city._unit_plane, city._mats["piscine"], Transform3D(Basis.from_scale(Vector3(7.4, 1.0, 3.6)), Vector3(hx, TOP + 0.13, garden)))
	else:
		city._tree(Vector3(hx + rng.randf_range(-4.0, 4.0), TOP, garden + rng.randf_range(-2.0, 2.0)))


static func _hedge(city: CityGenerator, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var n := maxi(roundi(length / 1.6), 1)
	var dir := (b - a).normalized()
	var turn := Basis(Vector3.UP, atan2(-dir.y, dir.x))
	for k: int in n:
		var p := a.lerp(b, (k + 0.5) / n)
		city._prop("haie", Transform3D(turn * Basis.from_scale(Vector3(length / n * 1.04, 1.0, 1.0)), Vector3(p.x, TOP, p.y)), 130.0)
	var m := (a + b) * 0.5
	if not city._mats.has("haie_loin"):
		city._mats["haie_loin"] = ProcMesh.material(Color(0.07, 0.1, 0.035), 0.95)
	city._batch("haie_loin", city._unit_box, city._mats["haie_loin"], Transform3D(turn * Basis.from_scale(Vector3(length, 1.35, 0.7)), Vector3(m.x, TOP + 0.67, m.y)), Color.WHITE, 130.0, 900.0)
	city.add_collider(ProcMesh.box_shape(Vector3(length, 1.3, 0.5)), Transform3D(turn, Vector3(m.x, TOP + 0.65, m.y)))


## Toit à quatre pans, unité 1 × 1 × 1 centrée.
static func _hip() -> ArrayMesh:
	if _hip_mesh == null:
		_hip_mesh = ProcMesh.frustum(Vector3(0.0, -0.5, 0.0), Vector2(0.5, 0.5), Vector3(0.0, 0.5, 0.0), Vector2(0.2, 0.004))
	return _hip_mesh

# --- Zone commerciale ----------------------------------------------------------------------------

static func _commerce(city: CityGenerator, r: Rect2, block: Vector2i) -> void:
	var c := r.get_center()
	city._batch_box("parking", Vector3(r.size.x, 0.09, r.size.y), Vector3(c.x, TOP + 0.045, c.y), _tarmac(city), false)
	var s := Vector3(r.size.x - 8.0, city._rng.randf_range(8.0, 10.0), 28.0)
	var hall := Vector2(c.x, r.position.y + 16.0)
	city._building(s, hall, true, "commerce", CityGenerator.STYLES["commerce"])
	var shop: Array = SHOPS[(block.x * 3 + block.y) % SHOPS.size()]
	var color: Color = shop[1]
	var key := "enseigne%d" % SHOPS.find(shop)
	if not city._mats.has(key):
		city._mats[key] = ProcMesh.material(color, 0.4)
	var front := hall.y + s.z * 0.5
	city._batch_box(key, Vector3(s.x + 0.4, 2.2, 0.5), Vector3(c.x, TOP + s.y - 0.9, front + 0.2), city._mats[key], false)
	city._batch_box(key, Vector3(13.0, 5.2, 3.0), Vector3(c.x, TOP + 2.6, front + 1.5), city._mats[key], true)
	city._prop("hall", Transform3D(Basis(), Vector3(c.x, TOP, front + 3.0)), 300.0)
	city.sign_text(shop[0], Vector3(c.x, TOP + s.y - 0.9, front + 0.47), 0.0, 1.35, Color(0.92, 0.92, 0.9), true)
	_parking(city, Rect2(r.position.x + 5.0, r.end.y - 33.0, r.size.x - 12.0, 15.0))
	_parking(city, Rect2(r.position.x + 5.0, r.end.y - 16.0, r.size.x - 12.0, 15.0))
	city.hangouts.append(city.global_transform * Transform3D(Basis(), Vector3(c.x, TOP, front + 7.0)))


# --- Commun --------------------------------------------------------------------------------------

static func _lawn(city: CityGenerator, r: Rect2) -> void:
	if not city._mats.has("pelouse"):
		city._mats["pelouse"] = Assets.surface("herbe", 4.0, Color(1.15, 1.0, 0.95))
	var c := r.get_center()
	city._batch_box("lawn", Vector3(r.size.x, 0.06, r.size.y), Vector3(c.x, TOP + 0.03, c.y), city._mats["pelouse"], false)


static func _tarmac(city: CityGenerator) -> Material:
	if not city._mats.has("goudron"):
		city._mats["goudron"] = Assets.surface("bitume", 6.0, Color(1.75, 1.72, 1.68))
	return city._mats["goudron"]


static func _slab(city: CityGenerator) -> Material:
	if not city._mats.has("allee"):
		city._mats["allee"] = Assets.surface("dalles", 3.0, Color(1.2, 1.12, 1.0))
	return city._mats["allee"]


static func _white(city: CityGenerator) -> Material:
	if not city._mats.has("ligne"):
		city._mats["ligne"] = ProcMesh.material(Color(0.62, 0.62, 0.6), 0.75)
	return city._mats["ligne"]


## Panneau de quartier au coin de l'îlot (« Cité des Tilleuls », « Lotissement des Ajoncs »).
static func _board(city: CityGenerator, p: Vector3, text: String) -> void:
	city.add_box(Vector3(5.2, 1.5, 0.12), p + Vector3.UP * 1.75, ProcMesh.material(Color(0.05, 0.16, 0.3), 0.5))
	for side: float in [-2.2, 2.2]:
		city.add_box(Vector3(0.12, 1.1, 0.1), p + Vector3(side, 0.55, 0.0), city._dark, false)
	for side: float in [0.0, PI]:
		city.sign_text(text, p + Vector3(0.0, 1.75, 0.075 * cos(side)), side, 0.3, Color(0.9, 0.9, 0.88))
