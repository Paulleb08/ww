class_name CityGenerator
extends Node3D
## Génère une ville à partir d'un profil CityData : sol et quais, eau, ponts, îlots bâtis selon le
## style du quartier (toits à deux pans ou mansardes), parcs, mobilier urbain, feux tricolores,
## éclairage public et monuments. Coordonnées locales (origine = coin nord-ouest de la tuile).
## Le décor répétitif passe par des MultiMesh (un draw call par type d'élément et par ville).

const SIDEWALK_H: float = 0.15
const SIDEWALK_W: float = 3.5
const GROUND_DEPTH: float = 6.0
const WATER_LEVEL: float = -1.2
const RIVER_BED: float = -5.0
const VIEW_RANGE: float = 1800.0
const ASPHALT := "res://src/world/shaders/asphalt.gdshader"
const STONE := "res://src/world/shaders/stone.gdshader"
const FACADE := "res://src/world/shaders/facade.gdshader"
const WATER := "res://src/world/shaders/water.gdshader"
const LAMP := "res://src/world/shaders/lamp.gdshader"
const FOLIAGE := "res://src/world/shaders/foliage.gdshader"
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## kind : perimeter (immeubles en bordure d'îlot, cour au centre), hall (halles), slab (barres).
const STYLES: Dictionary = {
	"haussmann": {"kind": "perimeter", "h": Vector2(18.0, 21.0), "depth": 15.0, "lot": Vector2(14.0, 22.0), "roof_h": 3.6,
		"facade": {"floor_h": 3.1, "ground_h": 4.4, "bay": 2.7, "balconies": true, "shopfronts": true, "lit_ratio": 0.4}},
	"faubourg": {"kind": "perimeter", "h": Vector2(12.0, 18.0), "depth": 12.0, "lot": Vector2(8.0, 16.0), "roof_h": 2.5, "darken": 0.82,
		"facade": {"floor_h": 2.9, "ground_h": 3.8, "bay": 2.4, "shopfronts": true, "lit_ratio": 0.5}},
	"old_town": {"kind": "perimeter", "h": Vector2(9.0, 16.0), "depth": 12.0, "lot": Vector2(7.0, 15.0), "roof_h": 3.0,
		"facade": {"floor_h": 3.0, "ground_h": 3.8, "bay": 2.3, "shopfronts": true, "lit_ratio": 0.35}},
	"industrial": {"kind": "hall", "h": Vector2(8.0, 13.0), "color": Color(0.42, 0.45, 0.48), "roof_h": 0.0,
		"facade": {"floor_h": 5.0, "ground_h": 5.5, "bay": 7.0, "window_w": 0.7, "window_h": 0.25, "shopfronts": false, "lit_ratio": 0.15}},
	"warehouse": {"kind": "hall", "h": Vector2(9.0, 12.0), "color": Color(0.74, 0.68, 0.56), "roof_h": 3.0,
		"facade": {"floor_h": 4.5, "ground_h": 5.0, "bay": 5.0, "window_w": 0.4, "window_h": 0.5, "shopfronts": false, "lit_ratio": 0.1}},
	"grands_ensembles": {"kind": "slab", "h": Vector2(27.0, 45.0), "color": Color(0.66, 0.64, 0.6), "roof_h": 0.0,
		"facade": {"floor_h": 2.8, "ground_h": 2.8, "bay": 3.2, "window_w": 0.55, "shopfronts": false, "lit_ratio": 0.55}},
}

var profile: Dictionary
var signal_materials: Array[Material] = []
var building_count: int = 0
var size: float = 0.0
var pitch: float = 0.0
var street: float = 0.0
var ring: float = 0.0
var blocks: int = 0

var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _batches: Dictionary = {}
var _mats: Dictionary = {}
var _water: Array[Rect2] = []
var _clear: Array[Rect2] = []
var _bridges: Array[Rect2] = []
var _bridge_along_z: Array[bool] = []
var _edge_cache: Dictionary = {}
var _route_target := Vector2i(-1, -1)
var _route := PackedInt32Array()
var _unit_box: BoxMesh = ProcMesh.box(Vector3.ONE)
var _cornice_mat: Material
var _metal_mat := ProcMesh.material(Color(0.55, 0.56, 0.55), 0.45, 0.6)
var _chimney_mat := ProcMesh.material(Color(0.45, 0.3, 0.24), 0.9)
var _rail_mat := ProcMesh.shader_material("res://src/world/shaders/lattice.gdshader", {"color": Color(0.05, 0.05, 0.06), "cell": 0.22, "bar": 0.1})
var _awning_mats: Array[Material] = [ProcMesh.material(Color(0.38, 0.06, 0.06), 0.9), ProcMesh.material(Color(0.07, 0.2, 0.12), 0.9), ProcMesh.material(Color(0.06, 0.09, 0.22), 0.9)]
var _unit_plane: PlaneMesh = PlaneMesh.new()
var _mansard: ArrayMesh = ProcMesh.frustum(Vector3(0.0, -0.5, 0.0), Vector2(0.5, 0.5), Vector3(0.0, 0.5, 0.0), Vector2(0.36, 0.36))
var _gable: ArrayMesh = ProcMesh.frustum(Vector3(0.0, -0.5, 0.0), Vector2(0.5, 0.5), Vector3(0.0, 0.5, 0.0), Vector2(0.5, 0.01))
# Ressources partagées du mobilier (une seule instance par ville).
var _dark := ProcMesh.material(Color(0.06, 0.06, 0.06), 0.5, 0.5)
# Lampadaire parisien : socle mouluré, fût effilé, crosse, lanterne pyramidale et chapeau.
var _lamp_base_mesh := _lowpoly(ProcMesh.cylinder(0.11, 0.17, 1.0), 10)
var _lamp_pole_mesh := _lowpoly(ProcMesh.cylinder(0.05, 0.075, 5.0), 8)
var _lamp_arm_mesh := ProcMesh.box(Vector3(0.05, 0.05, 1.0))
var _lamp_head_mesh := ProcMesh.frustum(Vector3(0.0, -0.22, 0.0), Vector2(0.09, 0.09), Vector3(0.0, 0.14, 0.0), Vector2(0.19, 0.19))
var _lamp_cap_mesh := ProcMesh.frustum(Vector3.ZERO, Vector2(0.24, 0.24), Vector3(0.0, 0.2, 0.0), Vector2(0.02, 0.02))
var _lamp_pole_mat := ProcMesh.material(Color(0.08, 0.1, 0.09), 0.5, 0.6)
var _lamp_head_mat := ProcMesh.shader_material(LAMP)
# Platane : tronc clair tacheté, trois charpentières, masses de feuillage ajourées.
var _trunk_mesh := _lowpoly(ProcMesh.cylinder(0.15, 0.24, 4.4), 10)
var _branch_mesh := _lowpoly(ProcMesh.cylinder(0.045, 0.11, 2.8), 6)
var _trunk_mat := ProcMesh.material(Color(0.52, 0.49, 0.4), 0.85)
var _crown_mesh := _lowpoly(ProcMesh.sphere(1.0, 0.8), 10) # des milliers d'instances : le shader ajoure la silhouette
var _crown_mat := ProcMesh.shader_material(FOLIAGE)
var _parked_body := _car_mesh()
var _parked_tyre := _lowpoly(ProcMesh.cylinder(Vehicle.WHEEL_RADIUS, Vehicle.WHEEL_RADIUS, 0.24), 12)
var _parked_rim := _lowpoly(ProcMesh.cylinder(0.21, 0.21, 0.25), 10)
var _parked_mats: Array[Material] = _paints()
var _parked_head_mat := ProcMesh.material(Color(0.85, 0.85, 0.8), 0.1, 0.3)
var _parked_tail_mat := ProcMesh.material(Color(0.4, 0.03, 0.03), 0.2)
var _parked_plate_mat := ProcMesh.material(Color(0.92, 0.92, 0.9), 0.4)
var _morris_mesh := ProcMesh.cylinder(0.6, 0.6, 3.2)
var _morris_cap := ProcMesh.sphere(0.7, 0.6)
var _morris_mat := ProcMesh.material(Color(0.13, 0.28, 0.2), 0.5, 0.2)
var _sig_pole := ProcMesh.cylinder(0.07, 0.07, 3.6)
var _sig_head := ProcMesh.box(Vector3(0.32, 0.95, 0.32))
var _sig_lamp := ProcMesh.sphere(0.1)


func _ready() -> void:
	name = String(profile["name"])
	var origin: Vector2 = profile["origin"]
	position = Vector3(origin.x, 0.0, origin.y)
	size = profile["size"]
	pitch = profile["pitch"]
	street = profile["street"]
	ring = profile["ring"]
	blocks = int((size - 2.0 * ring - street) / pitch)
	_rng.seed = hash(profile["name"])
	_unit_plane.size = Vector2.ONE
	for r: Rect2 in profile["water"]:
		_water.append(r)
	for lm: Dictionary in profile["landmarks"]:
		if lm.has("clear"):
			_clear.append(lm["clear"])
	_body = StaticBody3D.new()
	add_child(_body)
	_plan_bridges()
	_build_ground()
	_build_water()
	_build_bridges()
	_build_quays()
	_build_blocks()
	_build_intersections()
	for lm: Dictionary in profile["landmarks"]:
		Landmarks.build(self, lm)
	_flush()


# --- API publique --------------------------------------------------------------------------------

func bounds() -> Rect2:
	return Rect2(Vector2(position.x, position.z), Vector2(size, size))


func street_x(k: int) -> float:
	return ring + k * pitch


func block_rect(i: int, j: int) -> Rect2:
	return Rect2(street_x(i) + street, street_x(j) + street, pitch - street, pitch - street)


func water_rects() -> Array[Rect2]:
	return _water


func is_water(p: Vector2) -> bool:
	for r: Rect2 in _water:
		if r.has_point(p):
			return true
	return false


func is_clear(p: Vector2) -> bool:
	for r: Rect2 in _clear:
		if r.has_point(p):
			return true
	return false


# --- Navigation (grille des rues) : nœud (k, l) = carrefour de la rue nord-sud k et est-ouest l ---

func node_point(n: Vector2i) -> Vector2:
	return Vector2(street_x(n.x) + street * 0.5, street_x(n.y) + street * 0.5)


func nearest_node(local: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi((local.x - ring - street * 0.5) / pitch), 0, blocks), clampi(roundi((local.y - ring - street * 0.5) / pitch), 0, blocks))


func in_grid(n: Vector2i) -> bool:
	return n.x >= 0 and n.y >= 0 and n.x <= blocks and n.y <= blocks


func has_traffic_light(n: Vector2i) -> bool:
	return (n.x + n.y) % 2 == 0 and n.x > 0 and n.y > 0 and n.x < blocks and n.y < blocks and not signal_materials.is_empty()


## Tronçon entre deux carrefours voisins praticable : ni fleuve sans pont, ni esplanade de monument.
func can_drive(a: Vector2i, b: Vector2i) -> bool:
	if not in_grid(a) or not in_grid(b):
		return false
	var key := Vector4i(mini(a.x, b.x), mini(a.y, b.y), maxi(a.x, b.x), maxi(a.y, b.y))
	if not _edge_cache.has(key):
		_edge_cache[key] = path_clear(node_point(a), node_point(b))
	return _edge_cache[key]


## Carrefour voisin de `from` sur le plus court chemin vers `to` (parcours en largeur sur la grille,
## mis en cache par destination) ; `from` si `to` est inaccessible.
func route_step(from: Vector2i, to: Vector2i) -> Vector2i:
	var w := blocks + 1
	if to != _route_target:
		_route_target = to
		_route.resize(w * w)
		_route.fill(1 << 20)
		_route[to.y * w + to.x] = 0
		var queue: Array[Vector2i] = [to]
		var head := 0
		while head < queue.size():
			var n := queue[head]
			head += 1
			for d: Vector2i in DIRS:
				var m := n + d
				if can_drive(n, m) and _route[m.y * w + m.x] > _route[n.y * w + n.x] + 1:
					_route[m.y * w + m.x] = _route[n.y * w + n.x] + 1
					queue.append(m)
	var best := from
	for d: Vector2i in DIRS:
		var m := from + d
		if can_drive(from, m) and _route[m.y * w + m.x] < _route[best.y * w + best.x]:
			best = m
	return best


## Ligne droite praticable (coordonnées locales), échantillonnée tous les 6 m.
func path_clear(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / 6.0), 1)
	for t: int in steps + 1:
		var p := a.lerp(b, float(t) / steps)
		if is_clear(p) or (is_water(p) and not _on_bridge(p)):
			return false
	return true


func has_sidewalk(i: int, j: int) -> bool:
	var r := block_rect(i, j)
	return i >= 0 and j >= 0 and i < blocks and j < blocks and not _touches_water(r.grow(2.0)) and not _intersects_clear(r)


func _on_bridge(p: Vector2) -> bool:
	for b: Rect2 in _bridges:
		if b.has_point(p):
			return true
	return false


func spawn_point() -> Vector3:
	return street_point(profile["spawn"])


## Point sur l'axe de la rue est-ouest la plus proche (coordonnées monde).
func street_point(local: Vector2) -> Vector3:
	var k := clampi(roundi((local.y - ring - street * 0.5) / pitch), 0, blocks)
	return to_global(Vector3(local.x, 0.0, street_x(k) + street * 0.5))


func add_collider(shape: Shape3D, xf: Transform3D) -> void:
	ProcMesh.add_shape(_body, shape, xf)


## Pièce unique (monuments) : BoxMesh unité mise à l'échelle, collision optionnelle.
func add_box(box_size: Vector3, center: Vector3, mat: Material, collide: bool = true, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := ProcMesh.part(self, _unit_box, center, mat)
	mi.rotation.y = rot_y
	mi.scale = box_size
	if collide:
		add_collider(ProcMesh.box_shape(box_size), Transform3D(Basis(Vector3.UP, rot_y), center))
	return mi


func add_part(mesh: Mesh, mat: Material, pos: Vector3, collider_size: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := ProcMesh.part(self, mesh, pos, mat)
	if collider_size != Vector3.ZERO:
		add_collider(ProcMesh.box_shape(collider_size), Transform3D(Basis(), pos))
	return mi


## Maillage déjà en coordonnées locales (troncs de pyramide) ; collision convexe optionnelle.
func add_mesh(mesh: Mesh, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := ProcMesh.part(self, mesh, Vector3.ZERO, mat)
	if collide:
		add_collider(mesh.create_convex_shape(), Transform3D.IDENTITY)
	return mi


func stone(color: Color, block: Vector2 = Vector2(0.9, 0.45), joints: float = 1.0) -> ShaderMaterial:
	return ProcMesh.shader_material(STONE, {"color": color, "block": block, "joints": joints})


func water_material(wave: float = 1.0) -> ShaderMaterial:
	return ProcMesh.shader_material(WATER, {"wave": wave})


# --- Sol, eau, ponts, quais ----------------------------------------------------------------------

## Grille compressée sur les bords des plans d'eau : chaque cellule est soit terre soit eau.
func _edges(horizontal: bool) -> Array[float]:
	var values: Array[float] = [0.0, size]
	for r: Rect2 in _water:
		values.append(r.position.x if horizontal else r.position.y)
		values.append(r.end.x if horizontal else r.end.y)
	var unique: Array[float] = []
	values.sort()
	for v: float in values:
		if unique.is_empty() or v - unique[-1] > 0.01:
			unique.append(clampf(v, 0.0, size))
	return unique


func _build_ground() -> void:
	var g := global_position
	var grid_end := street_x(blocks) + street
	var mat := ProcMesh.shader_material(ASPHALT, {
		"grid_markings": true, "pitch": pitch, "street": street,
		"grid_rect": Vector4(g.x + ring, g.z + ring, g.x + grid_end, g.z + grid_end)})
	var xs := _edges(true)
	var zs := _edges(false)
	for zi: int in zs.size() - 1:
		var run_start := -1
		for xi: int in xs.size():
			var land := xi < xs.size() - 1 and not is_water(Vector2((xs[xi] + xs[xi + 1]) * 0.5, (zs[zi] + zs[zi + 1]) * 0.5))
			if land and run_start < 0:
				run_start = xi
			elif not land and run_start >= 0:
				var s := Vector3(xs[xi] - xs[run_start], GROUND_DEPTH, zs[zi + 1] - zs[zi])
				_batch_box("ground", s, Vector3(xs[run_start] + s.x * 0.5, -GROUND_DEPTH * 0.5, zs[zi] + s.z * 0.5), mat, true)
				run_start = -1


func _build_water() -> void:
	var bed := stone(Color(0.2, 0.19, 0.16), Vector2(2.0, 2.0), 0.0)
	var water := water_material()
	for w: Rect2 in _water:
		var c := w.get_center()
		_batch_box("riverbed", Vector3(w.size.x, 1.0, w.size.y), Vector3(c.x, RIVER_BED - 0.5, c.y), bed, true)
		_batch("water", _unit_plane, water, Transform3D(Basis.from_scale(Vector3(w.size.x, 1.0, w.size.y)), Vector3(c.x, WATER_LEVEL, c.y)))


func _plan_bridges() -> void:
	if not profile["bridges"]:
		return
	var every: int = profile["bridge_every"]
	var lanes: Array[Vector2] = [Vector2(0.0, ring), Vector2(street_x(blocks) + street, size)] # périphérique
	for k: int in range(0, blocks + 1, every):
		lanes.append(Vector2(street_x(k), street_x(k) + street))
	for w: Rect2 in _water:
		var along_z := w.size.x >= w.size.y # fleuve est-ouest : ponts nord-sud
		for lane: Vector2 in lanes:
			var span := Rect2(lane.x, w.position.y, lane.y - lane.x, w.size.y) if along_z else Rect2(w.position.x, lane.x, w.size.x, lane.y - lane.x)
			var deck := span.intersection(w)
			if deck.size.x > 1.0 and deck.size.y > 1.0:
				_bridges.append(deck)
				_bridge_along_z.append(along_z)


func _build_bridges() -> void:
	var deck_mat := stone(Color(0.6, 0.57, 0.52))
	for i: int in _bridges.size():
		var b := _bridges[i]
		var c := b.get_center()
		_batch_box("bridge", Vector3(b.size.x, 1.0, b.size.y), Vector3(c.x, -0.5, c.y), deck_mat, true)
		var along_z := _bridge_along_z[i]
		var span := b.size.y if along_z else b.size.x
		for side: float in [-1.0, 1.0]: # garde-corps
			var offset := (b.size.x if along_z else b.size.y) * 0.5 - 0.2
			var pos := c + (Vector2(offset * side, 0.0) if along_z else Vector2(0.0, offset * side))
			var rail := Vector3(0.4, 1.0, span) if along_z else Vector3(span, 1.0, 0.4)
			_batch_box("bridge", rail, Vector3(pos.x, 0.5, pos.y), deck_mat, true)
		var piers := int(span / 45.0) # piles maçonnées
		for p: int in piers:
			var t := (p + 1.0) / (piers + 1.0) - 0.5
			var at := c + (Vector2(0.0, span * t) if along_z else Vector2(span * t, 0.0))
			var pier := Vector3(b.size.x * 0.8, 4.5, 4.0) if along_z else Vector3(4.0, 4.5, b.size.y * 0.8)
			_batch_box("bridge", pier, Vector3(at.x, -3.25, at.y), deck_mat, true)


## Parapets le long des berges, interrompus par les ponts.
func _build_quays() -> void:
	var mat := stone(Color(0.66, 0.62, 0.55))
	var xs := _edges(true)
	var zs := _edges(false)
	for zi: int in zs.size() - 1:
		for xi: int in xs.size() - 1:
			if not _cell_water(xs, zs, xi, zi):
				continue
			if zi > 0 and not _cell_water(xs, zs, xi, zi - 1):
				_parapet(zs[zi], xs[xi], xs[xi + 1], true, -0.2, mat)
			if zi < zs.size() - 2 and not _cell_water(xs, zs, xi, zi + 1):
				_parapet(zs[zi + 1], xs[xi], xs[xi + 1], true, 0.2, mat)
			if xi > 0 and not _cell_water(xs, zs, xi - 1, zi):
				_parapet(xs[xi], zs[zi], zs[zi + 1], false, -0.2, mat)
			if xi < xs.size() - 2 and not _cell_water(xs, zs, xi + 1, zi):
				_parapet(xs[xi + 1], zs[zi], zs[zi + 1], false, 0.2, mat)


func _cell_water(xs: Array[float], zs: Array[float], xi: int, zi: int) -> bool:
	return is_water(Vector2((xs[xi] + xs[xi + 1]) * 0.5, (zs[zi] + zs[zi + 1]) * 0.5))


func _parapet(line: float, a: float, b: float, horizontal: bool, offset: float, mat: Material) -> void:
	var pieces: Array[Vector2] = [Vector2(a, b)]
	for br: Rect2 in _bridges: # retire les débouchés de pont
		var touches := (br.position.y <= line + 0.01 and br.end.y >= line - 0.01) if horizontal else (br.position.x <= line + 0.01 and br.end.x >= line - 0.01)
		if not touches:
			continue
		var cut := Vector2(br.position.x, br.end.x) if horizontal else Vector2(br.position.y, br.end.y)
		var next: Array[Vector2] = []
		for p: Vector2 in pieces:
			if cut.y <= p.x or cut.x >= p.y:
				next.append(p)
				continue
			if cut.x > p.x:
				next.append(Vector2(p.x, cut.x))
			if cut.y < p.y:
				next.append(Vector2(cut.y, p.y))
		pieces = next
	for p: Vector2 in pieces:
		var length := p.y - p.x
		if length < 0.5:
			continue
		var mid := (p.x + p.y) * 0.5
		if horizontal:
			_batch_box("parapet", Vector3(length, 0.9, 0.4), Vector3(mid, 0.45, line + offset), mat, true)
		else:
			_batch_box("parapet", Vector3(0.4, 0.9, length), Vector3(line + offset, 0.45, mid), mat, true)


# --- Îlots ---------------------------------------------------------------------------------------

func _build_blocks() -> void:
	var pavement := stone(Color(0.52, 0.5, 0.48), Vector2(0.6, 0.6))
	var plaza := stone(Color(0.64, 0.61, 0.56), Vector2(1.2, 1.2))
	for r: Rect2 in _clear: # esplanades des monuments
		var c := r.get_center()
		_batch_box("plaza", Vector3(r.size.x, SIDEWALK_H, r.size.y), Vector3(c.x, SIDEWALK_H * 0.5, c.y), plaza, true)
	for i: int in blocks:
		for j: int in blocks:
			var r := block_rect(i, j)
			if not has_sidewalk(i, j):
				continue
			var c := r.get_center()
			_batch_box("sidewalk", Vector3(r.size.x, SIDEWALK_H, r.size.y), Vector3(c.x, SIDEWALK_H * 0.5, c.y), pavement, true)
			_furnish(r, i, j)
			var style := _style_at(c)
			var kind: String = STYLES[style]["kind"]
			if kind == "perimeter" and _rng.randf() < 0.07:
				_park(r)
			else:
				_buildings(r, style)


func _touches_water(r: Rect2) -> bool:
	for w: Rect2 in _water:
		if w.intersects(r):
			return true
	return false


func _intersects_clear(r: Rect2) -> bool:
	for cr: Rect2 in _clear:
		if cr.intersects(r):
			return true
	return false


func _style_at(p: Vector2) -> String:
	var style: String = profile["style"]
	for z: Dictionary in profile["zones"]:
		if (z["rect"] as Rect2).has_point(p):
			style = z["style"]
	return style


func _buildings(r: Rect2, style_name: String) -> void:
	var st: Dictionary = STYLES[style_name]
	var inner := r.grow(-SIDEWALK_W)
	var key := "bld_" + style_name
	var mat := _facade_material(style_name)
	var hr: Vector2 = st["h"]
	match st["kind"]:
		"perimeter":
			var d := minf(st["depth"], minf(inner.size.x, inner.size.y) * 0.5)
			_lot_row(inner.position.x, inner.end.x, inner.position.y, d, true, st, key, mat, -1)
			_lot_row(inner.position.x, inner.end.x, inner.end.y - d, d, true, st, key, mat, 1)
			_lot_row(inner.position.y + d, inner.end.y - d, inner.position.x, d, false, st, key, mat, -1)
			_lot_row(inner.position.y + d, inner.end.y - d, inner.end.x - d, d, false, st, key, mat, 1)
		"hall":
			var halls := 2 if inner.size.x > 44.0 else 1
			var hw := (inner.size.x - (halls - 1) * 6.0) / halls
			for k: int in halls:
				var s := Vector3(hw, _rng.randf_range(hr.x, hr.y), inner.size.y - 4.0)
				_building(s, Vector2(inner.position.x + hw * 0.5 + k * (hw + 6.0), inner.get_center().y), true, key, mat, st)
		"slab":
			var slabs := 2 if inner.size.y > 45.0 else 1
			for k: int in slabs:
				var s := Vector3(inner.size.x * 0.8, _rng.randf_range(hr.x, hr.y), 13.0)
				var z := inner.get_center().y if slabs == 1 else inner.position.y + 8.0 + k * (inner.size.y - 16.0)
				_building(s, Vector2(inner.get_center().x, z), true, key, mat, st)


## face : côté de la rue (-1/+1) le long de l'axe perpendiculaire à la rangée.
func _lot_row(a: float, b: float, band: float, depth: float, along_x: bool, st: Dictionary, key: String, mat: Material, face: int) -> void:
	var lot: Vector2 = st["lot"]
	var hr: Vector2 = st["h"]
	var pos := a
	while b - pos > 1.0:
		var w := _rng.randf_range(lot.x, lot.y)
		if b - pos - w < lot.x:
			w = b - pos
		var s := Vector3(w, _rng.randf_range(hr.x, hr.y), depth) if along_x else Vector3(depth, _rng.randf_range(hr.x, hr.y), w)
		var c := Vector2(pos + w * 0.5, band + depth * 0.5) if along_x else Vector2(band + depth * 0.5, pos + w * 0.5)
		_building(s, c, along_x, key, mat, st, face)
		pos += w


func _building(s: Vector3, c: Vector2, ridge_x: bool, key: String, mat: Material, st: Dictionary, face: int = 0) -> void:
	var tv: float = profile["tint_var"]
	var tint := Color(1.0 + _rng.randf_range(-tv, tv), 1.0 + _rng.randf_range(-tv, tv) * 0.8, 1.0 + _rng.randf_range(-tv, tv) * 0.6, _rng.randf_range(0.01, 1.0))
	_batch_box(key, s, Vector3(c.x, SIDEWALK_H + s.y * 0.5, c.y), mat, true, tint)
	if _cornice_mat == null:
		_cornice_mat = ProcMesh.material((profile["stone"] as Color) * 1.04, 0.85)
	var top := SIDEWALK_H + s.y
	_batch_box("cornice", Vector3(s.x + 0.5, 0.35, s.z + 0.5), Vector3(c.x, top - 0.2, c.y), _cornice_mat, false)
	var roof_h: float = st["roof_h"]
	_roof_clutter(s, c, top, roof_h, ridge_x)
	if face != 0:
		_street_details(s, c, Vector3(0.0, 0.0, face) if ridge_x else Vector3(face, 0.0, 0.0), st)
	if roof_h > 0.0:
		var mansard: bool = profile["roof_kind"] == "mansard" and st["kind"] == "perimeter"
		var length := s.x if ridge_x else s.z
		var width := s.z if ridge_x else s.x
		var basis := Basis(Vector3.UP, 0.0 if ridge_x else PI * 0.5) * Basis.from_scale(Vector3(length, roof_h, width))
		_batch("roof_mansard" if mansard else "roof", _mansard if mansard else _gable, _roof_material(), Transform3D(basis, Vector3(c.x, SIDEWALK_H + s.y + roof_h * 0.5, c.y)))
		if mansard:
			_dormers(length, width, c, top, roof_h, ridge_x)
	building_count += 1


## Côté rue : balcons filants des 2e et 5e étages, store banne au-dessus de la boutique.
func _street_details(s: Vector3, c: Vector2, n: Vector3, st: Dictionary) -> void:
	var f := Basis(Vector3.UP, atan2(n.x, n.z)) # repère local : +z sort de la façade
	var w := (s.z if n.x != 0.0 else s.x) - 0.6
	var half := (s.x if n.x != 0.0 else s.z) * 0.5
	var base := Vector3(c.x, SIDEWALK_H, c.y)
	var fc: Dictionary = st["facade"]
	var gh: float = fc.get("ground_h", 4.2)
	var fh: float = fc.get("floor_h", 3.1)
	if fc.get("balconies", false):
		for fi: int in [1, 4]:
			var y := gh + fi * fh
			if y + 1.5 > s.y:
				continue
			_batch("balcony", _unit_box, _cornice_mat, Transform3D(f * Basis.from_scale(Vector3(w, 0.16, 0.6)), base + f * Vector3(0.0, y, half + 0.3)))
			_batch("rail", _unit_box, _rail_mat, Transform3D(f * Basis.from_scale(Vector3(w, 0.95, 0.04)), base + f * Vector3(0.0, y + 0.55, half + 0.58)))
	if fc.get("shopfronts", false) and _rng.randf() < 0.45:
		var i := _rng.randi() % _awning_mats.size()
		var tilt := f * Basis(Vector3.RIGHT, 0.35) * Basis.from_scale(Vector3(w * 0.9, 0.05, 1.6))
		_batch("awning_%d" % i, _unit_box, _awning_mats[i], Transform3D(tilt, base + f * Vector3(0.0, gh - 0.85, half + 0.78)))


## Lucarnes régulières sur les deux brisis du toit mansardé.
func _dormers(length: float, width: float, c: Vector2, top: float, roof_h: float, ridge_x: bool) -> void:
	var along := Vector3(1.0, 0.0, 0.0) if ridge_x else Vector3(0.0, 0.0, 1.0)
	var across := Vector3(0.0, 0.0, 1.0) if ridge_x else Vector3(1.0, 0.0, 0.0)
	var count := int(length / 5.4)
	var body := Vector3(1.1, 1.6, 1.2) if ridge_x else Vector3(1.2, 1.6, 1.1)
	var cap := Basis(Vector3.UP, PI * 0.5 if ridge_x else 0.0) * Basis.from_scale(Vector3(1.3, 0.6, 1.3))
	for side: float in [-1.0, 1.0]:
		for k: int in count:
			var p := Vector3(c.x, top + roof_h * 0.4, c.y) + along * ((k + 0.5) / count - 0.5) * length + across * side * (width * 0.444 - 0.3)
			_batch_box("dormer", body, p, _cornice_mat, false)
			_batch_box("dormer_glass", body * (Vector3.ONE - across) * 0.6 + across * 0.04, p + across * side * (body.dot(across) * 0.5 + 0.01) + Vector3.UP * 0.05, _dark, false)
			_batch("dormer_cap", _gable, _roof_material(), Transform3D(cap, p + Vector3.UP * 1.1))


## Silhouettes de toits : cheminées sur les toits pentus ; climatiseurs, cage d'escalier et antenne
## sur les toits plats.
func _roof_clutter(s: Vector3, c: Vector2, top: float, roof_h: float, ridge_x: bool) -> void:
	var length := s.x if ridge_x else s.z
	var along := Vector2(1.0, 0.0) if ridge_x else Vector2(0.0, 1.0)
	if roof_h > 0.0:
		for k: int in maxi(int(length / 7.0), 1):
			var t := (k + 0.5) / maxi(int(length / 7.0), 1) - 0.5
			var p := c + along * t * length * 0.85 + along.orthogonal() * _rng.randf_range(-0.8, 0.8)
			_batch_box("chimney", Vector3(0.7, roof_h + 1.4, 1.1), Vector3(p.x, top + (roof_h + 1.4) * 0.5, p.y), _chimney_mat, false)
		return
	for k: int in _rng.randi_range(1, 3):
		var p := c + Vector2(_rng.randf_range(-0.35, 0.35) * s.x, _rng.randf_range(-0.35, 0.35) * s.z)
		_batch_box("roof_ac", Vector3(1.4, 0.9, 1.8), Vector3(p.x, top + 0.45, p.y), _metal_mat, false)
	if _rng.randf() < 0.5:
		var p := c + Vector2(_rng.randf_range(-0.3, 0.3) * s.x, _rng.randf_range(-0.3, 0.3) * s.z)
		_batch_box("roof_stair", Vector3(2.6, 2.4, 3.0), Vector3(p.x, top + 1.2, p.y), _cornice_mat, false)
	if _rng.randf() < 0.4:
		var p := c + Vector2(_rng.randf_range(-0.4, 0.4) * s.x, _rng.randf_range(-0.4, 0.4) * s.z)
		_batch_box("antenna", Vector3(0.06, 3.5, 0.06), Vector3(p.x, top + 1.75, p.y), _metal_mat, false)


func _park(r: Rect2) -> void:
	var grass := ProcMesh.shader_material(STONE, {"color": Color(0.25, 0.32, 0.18), "joints": 0.0, "variation": 0.06})
	var c := r.get_center()
	_batch_box("lawn", Vector3(r.size.x - 6.0, 0.06, r.size.y - 6.0), Vector3(c.x, SIDEWALK_H + 0.03, c.y), grass, false)
	for k: int in _rng.randi_range(6, 12):
		_tree(Vector3(_rng.randf_range(r.position.x + 5.0, r.end.x - 5.0), SIDEWALK_H, _rng.randf_range(r.position.y + 5.0, r.end.y - 5.0)))
	var wood := ProcMesh.material(Color(0.35, 0.24, 0.15), 0.8)
	for k: int in 4:
		var at := c + Vector2(cos(k * PI * 0.5), sin(k * PI * 0.5)) * 8.0
		_batch_box("bench", Vector3(1.8, 0.45, 0.5), Vector3(at.x, SIDEWALK_H + 0.22, at.y), wood, false)


# --- Mobilier urbain -----------------------------------------------------------------------------

## Lampadaires sur tout le pourtour, arbres d'alignement sur les boulevards, colonnes Morris à Paris.
func _furnish(r: Rect2, i: int, j: int) -> void:
	var every: int = profile["tree_every"]
	var edges := [ # [début, fin, axe x ?, coordonnée fixe vers l'intérieur, rue bordante]
		[r.position.x, r.end.x, true, r.position.y + 0.7, j, Vector3.FORWARD], [r.position.x, r.end.x, true, r.end.y - 0.7, j + 1, Vector3.BACK],
		[r.position.y, r.end.y, false, r.position.x + 0.7, i, Vector3.LEFT], [r.position.y, r.end.y, false, r.end.x - 0.7, i + 1, Vector3.RIGHT]]
	for e: Array in edges:
		var a: float = e[0]
		var b: float = e[1]
		var fixed: float = e[3]
		var horizontal: bool = e[2]
		var t := a + 4.0
		while t < b - 3.0:
			_lamp(Vector3(t, SIDEWALK_H, fixed) if horizontal else Vector3(fixed, SIDEWALK_H, t), e[5] as Vector3)
			t += 26.0
		if street >= 12.0: # en dessous, la file garée mordrait sur la voie de circulation
			var out: Vector3 = e[5]
			_parked_cars(a, b, horizontal, fixed + (out.z if horizontal else out.x) * 0.7, out)
		if int(e[4]) % every == 0:
			var inset := 1.2 if fixed - (r.position.y if horizontal else r.position.x) < 1.0 else -1.2
			t = a + 9.0
			while t < b - 6.0:
				_tree(Vector3(t, SIDEWALK_H, fixed + inset) if horizontal else Vector3(fixed + inset, SIDEWALK_H, t))
				t += 9.0
	if profile.get("morris", false) and _rng.randf() < 0.25:
		var p := Vector3(r.position.x + 2.0, SIDEWALK_H, r.position.y + 2.0)
		_batch("morris", _morris_mesh, _morris_mat, Transform3D(Basis(), p + Vector3.UP * 1.6))
		_batch("morris_cap", _morris_cap, _morris_mat, Transform3D(Basis(), p + Vector3.UP * 3.3))


## Voitures garées le long du trottoir : décor statique (même carrosserie que les véhicules), avec collision.
func _parked_cars(a: float, b: float, horizontal: bool, curb: float, out: Vector3) -> void:
	var t := a + 9.0
	while t < b - 9.0:
		var p := (Vector3(t, 0.0, curb) if horizontal else Vector3(curb, 0.0, t)) + out * 1.15
		if _rng.randf() < 0.55 and not is_water(Vector2(p.x, p.z)) and not is_clear(Vector2(p.x, p.z)):
			var yaw := (PI * 0.5 if horizontal else 0.0) + (PI if _rng.randf() < 0.5 else 0.0) + _rng.randf_range(-0.03, 0.03)
			var xf := Transform3D(Basis(Vector3.UP, yaw), p + Vector3.DOWN * 0.05)
			var ci := _rng.randi() % _parked_mats.size()
			_batch("parked_%d" % ci, _parked_body, _parked_mats[ci], xf.translated_local(Vector3(0.0, 0.62, 0.0)))
			for w: int in 4:
				var wx := xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.82 if w % 2 == 0 else -0.82, 0.39, 1.35 if w < 2 else -1.35))
				_batch("parked_tyre", _parked_tyre, _dark, wx)
				_batch("parked_rim", _parked_rim, _metal_mat, wx)
			for side: float in [-1.0, 1.0]: # phares, feux arrière (éteints), plaques avant et arrière
				_batch("parked_head", _unit_box, _parked_head_mat, xf * Transform3D(Basis.from_scale(Vector3(0.36, 0.11, 0.06)), Vector3(0.58 * side, 0.74, 2.12)))
				_batch("parked_tail", _unit_box, _parked_tail_mat, xf * Transform3D(Basis.from_scale(Vector3(0.36, 0.12, 0.06)), Vector3(0.6 * side, 0.8, -2.12)))
				_batch("parked_plate", _unit_box, _parked_plate_mat, xf * Transform3D(Basis.from_scale(Vector3(0.52, 0.11, 0.02)), Vector3(0.0, 0.5 if side > 0.0 else 0.62, 2.2 * side)))
			add_collider(ProcMesh.box_shape(Vector3(1.8, 1.1, 4.3)), xf.translated_local(Vector3(0.0, 0.85, 0.0)))
		t += _rng.randf_range(5.6, 7.0)


static func _paints() -> Array[Material]:
	var mats: Array[Material] = []
	for c: Color in [Color(0.42, 0.44, 0.47), Color(0.08, 0.08, 0.09), Color(0.85, 0.85, 0.83), Color(0.45, 0.06, 0.06), Color(0.1, 0.16, 0.32), Color(0.55, 0.55, 0.5)]:
		mats.append(ProcMesh.shader_material("res://src/vehicles/car_paint.gdshader", {"paint": c}))
	return mats


## Maillages instanciés par milliers : peu de segments.
static func _lowpoly(m: PrimitiveMesh, segments: int) -> PrimitiveMesh:
	m.set("radial_segments", segments)
	m.set("rings", int(segments * 0.5) if m is SphereMesh else 1)
	return m


static func _car_mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Vehicle.body_arrays())
	return m


## out : direction de la chaussée (la crosse penche au-dessus de la rue).
func _lamp(p: Vector3, out: Vector3) -> void:
	var b := Basis(Vector3.UP, atan2(out.x, out.z))
	_batch("lamp_base", _lamp_base_mesh, _lamp_pole_mat, Transform3D(Basis(), p + Vector3.UP * 0.5))
	_batch("lamp_pole", _lamp_pole_mesh, _lamp_pole_mat, Transform3D(Basis(), p + Vector3.UP * 3.5))
	_batch("lamp_arm", _lamp_arm_mesh, _lamp_pole_mat, Transform3D(b, p + b * Vector3(0.0, 5.85, 0.45)))
	_batch("lamp_head", _lamp_head_mesh, _lamp_head_mat, Transform3D(b, p + b * Vector3(0.0, 5.6, 0.9)))
	_batch("lamp_cap", _lamp_cap_mesh, _lamp_pole_mat, Transform3D(b, p + b * Vector3(0.0, 5.74, 0.9)))


func _tree(p: Vector3) -> void:
	var s := _rng.randf_range(0.85, 1.2)
	_batch("trunk", _trunk_mesh, _trunk_mat, Transform3D(Basis.from_scale(Vector3(1.0, s, 1.0)), p + Vector3.UP * 2.2 * s))
	var yaw := _rng.randf() * TAU
	for k: int in 3:
		var bb := Basis(Vector3.UP, yaw + TAU * k / 3.0) * Basis(Vector3.RIGHT, _rng.randf_range(0.45, 0.7))
		_batch("branch", _branch_mesh, _trunk_mat, Transform3D(bb.scaled(Vector3.ONE * s), p + (Vector3.UP * 4.1 + bb.y * 1.3) * s))
	for k: int in 7:
		var a := yaw + TAU * k / 6.0
		var off := Vector3(cos(a) * 1.5, _rng.randf_range(-0.4, 0.6), sin(a) * 1.5) if k < 6 else Vector3(0.0, 1.1, 0.0)
		var r := _rng.randf_range(1.5, 2.1)
		_batch("crown", _crown_mesh, _crown_mat, Transform3D(Basis.from_scale(Vector3.ONE * r * s), p + (Vector3.UP * 6.4 + off) * s))


## Feux tricolores (un pour chaque sens d'approche, à droite avant le carrefour) et éclairage
## au sodium suspendu au-dessus des carrefours.
func _build_intersections() -> void:
	var o := street * 0.5 + 1.2
	for k: int in blocks + 1:
		for l: int in blocks + 1:
			var c := Vector2(street_x(k) + street * 0.5, street_x(l) + street * 0.5)
			if is_water(c) or is_clear(c):
				continue
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(c.x, 7.5, c.y)
			lamp.light_color = Color(1.0, 0.72, 0.42)
			lamp.light_energy = 2.2
			lamp.omni_range = 24.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 90.0
			lamp.distance_fade_length = 30.0
			lamp.visible = DayNight.lights_on
			lamp.add_to_group(&"night_lights")
			add_child(lamp)
			if not has_traffic_light(Vector2i(k, l)):
				continue
			_signal(c + Vector2(-o, o), Vector3.LEFT, 0) # vers l'est : coin sud-ouest
			_signal(c + Vector2(o, -o), Vector3.RIGHT, 0) # vers l'ouest : coin nord-est
			_signal(c + Vector2(-o, -o), Vector3.FORWARD, 1) # vers le sud : coin nord-ouest
			_signal(c + Vector2(o, o), Vector3.BACK, 1) # vers le nord : coin sud-est


func _signal(p: Vector2, facing: Vector3, axis: int) -> void:
	var base := Vector3(p.x, SIDEWALK_H, p.y)
	_batch("sig_pole", _sig_pole, _dark, Transform3D(Basis(), base + Vector3.UP * 1.8))
	_batch("sig_head", _sig_head, _dark, Transform3D(Basis(), base + Vector3.UP * 3.1))
	for color: int in 3: # 0 vert (bas), 1 orange, 2 rouge (haut)
		var lamp_pos := base + Vector3.UP * (3.1 + (color - 1) * 0.3) + facing * 0.17
		_batch("sig_%d_%d" % [axis, color], _sig_lamp, signal_materials[axis * 3 + color], Transform3D(Basis(), lamp_pos))


# --- Matériaux et lots MultiMesh -----------------------------------------------------------------

func _facade_material(style_name: String) -> Material:
	if not _mats.has(style_name):
		var st: Dictionary = STYLES[style_name]
		var base: Color = st.get("color", profile["stone"])
		var m := ProcMesh.shader_material(FACADE, st["facade"])
		m.set_shader_parameter("stone", base * float(st.get("darken", 1.0)))
		m.set_shader_parameter("roof", profile["roof"])
		_mats[style_name] = m
	return _mats[style_name]


func _roof_material() -> Material:
	if not _mats.has("roof"):
		_mats["roof"] = stone(profile["roof"], Vector2(0.35, 0.22), 0.6) # tuiles, ardoises ou zinc
	return _mats["roof"]


func _batch_box(key: String, box_size: Vector3, center: Vector3, mat: Material, collide: bool, custom: Color = Color(1.0, 1.0, 1.0, 0.0)) -> void:
	_batch(key, _unit_box, mat, Transform3D(Basis.from_scale(box_size), center), custom)
	if collide:
		add_collider(ProcMesh.box_shape(box_size), Transform3D(Basis(), center))


func _batch(key: String, mesh: Mesh, mat: Material, xf: Transform3D, custom: Color = Color(1.0, 1.0, 1.0, 0.0)) -> void:
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "mat": mat, "xf": [], "custom": []}
	var b: Dictionary = _batches[key]
	(b["xf"] as Array).append(xf)
	(b["custom"] as Array).append(custom)


func _flush() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		var mmi := ProcMesh.multimesh(self, b["mesh"], b["mat"], b["xf"], b["custom"])
		mmi.visibility_range_end = VIEW_RANGE
	_batches.clear()
