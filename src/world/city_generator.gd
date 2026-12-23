class_name CityGenerator
extends Node3D
## Génère une ville à partir d'un profil CityData : sol et quais, eau, ponts, îlots bâtis selon le
## style du quartier (toits à deux pans ou mansardes), parcs, mobilier urbain, feux tricolores,
## éclairage public et monuments. Coordonnées locales (origine = coin nord-ouest de la tuile).
## Le décor répétitif passe par des MultiMesh : un par ville pour les volumes, un par carré de CELL mètres
## pour les détails modélisés (tools/props.py), affichés seulement de près.

const SIDEWALK_H: float = 0.15
const SIDEWALK_W: float = 3.5
const GROUND_DEPTH: float = 6.0
const WATER_LEVEL: float = -1.2
const RIVER_BED: float = -5.0
const VIEW_RANGE: float = 1800.0
const ASPHALT := "res://src/world/shaders/asphalt.gdshader"
const SHADOWS := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const NO_SHADOW := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const SHADOW_ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const FLAT_PROPS: Array[String] = ["encadrement", "garde_corps", "bandeau", "porte", "terrasse", "arbre_a_feuilles", "arbre_b_feuilles", "volet", "loggia_garde", "parabole", "linge", "haie", "grille"] # ombre négligeable, ou portée par une version légère
const CELL: float = 128.0
const NEAR: float = 95.0 # détails fins (encadrements, garde-corps)
const MID: float = 200.0 # mobilier, arbres et voitures détaillés
const FACADE := "res://src/world/shaders/facade.gdshader"
const WATER := "res://src/world/shaders/water.gdshader"
const LAMP := "res://src/world/shaders/lamp.gdshader"
const FOLIAGE := "res://src/world/shaders/foliage.gdshader"
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## kind : perimeter (immeubles en bordure d'îlot, cour au centre), hall (halles), slab (barres) ;
## cite, pavillons, commerce : îlots de banlieue composés par Suburbs.
const STYLES: Dictionary = {
	"haussmann": {"walls": ["pierre"], "kind": "perimeter", "h": Vector2(18.0, 21.0), "depth": 15.0, "lot": Vector2(14.0, 22.0), "roof_h": 3.6,
		"facade": {"floor_h": 3.1, "ground_h": 4.4, "bay": 2.7, "balconies": true, "shopfronts": true, "lit_ratio": 0.4}},
	"faubourg": {"walls": ["enduit", "brique", "enduit"], "kind": "perimeter", "h": Vector2(12.0, 18.0), "depth": 12.0, "lot": Vector2(8.0, 16.0), "roof_h": 2.5, "darken": 0.82,
		"facade": {"floor_h": 2.9, "ground_h": 3.8, "bay": 2.4, "shopfronts": true, "lit_ratio": 0.5}},
	"old_town": {"walls": ["enduit", "pierre", "enduit"], "kind": "perimeter", "h": Vector2(9.0, 16.0), "depth": 12.0, "lot": Vector2(7.0, 15.0), "roof_h": 3.0,
		"facade": {"floor_h": 3.0, "ground_h": 3.8, "bay": 2.3, "shopfronts": true, "lit_ratio": 0.35}},
	"industrial": {"walls": ["brique", "beton"], "kind": "hall", "h": Vector2(8.0, 13.0), "color": Color(0.42, 0.45, 0.48), "roof_h": 0.0,
		"facade": {"floor_h": 5.0, "ground_h": 5.5, "bay": 7.0, "window_w": 0.7, "window_h": 0.25, "shopfronts": false, "lit_ratio": 0.15}},
	"warehouse": {"walls": ["pierre", "brique"], "kind": "hall", "h": Vector2(9.0, 12.0), "color": Color(0.74, 0.68, 0.56), "roof_h": 3.0,
		"facade": {"floor_h": 4.5, "ground_h": 5.0, "bay": 5.0, "window_w": 0.4, "window_h": 0.5, "shopfronts": false, "lit_ratio": 0.1}},
	"grands_ensembles": {"walls": ["beton"], "kind": "slab", "h": Vector2(27.0, 45.0), "color": Color(0.66, 0.64, 0.6), "roof_h": 0.0,
		"facade": {"floor_h": 2.8, "ground_h": 2.8, "bay": 3.2, "window_w": 0.55, "shopfronts": false, "lit_ratio": 0.55}},
	"cite": {"walls": ["beton", "crepi", "crepi"], "kind": "cite", "color": Color(0.76, 0.73, 0.67), "roof_h": 0.0,
		"facade": {"floor_h": 2.8, "ground_h": 0.4, "bay": 3.0, "window_w": 0.5, "window_h": 0.5, "recess": 0.12, "shopfronts": false, "lit_ratio": 0.5}},
	"pavillons": {"walls": ["crepi"], "kind": "pavillons", "roof_h": 2.6,
		"facade": {"floor_h": 2.7, "ground_h": 0.25, "bay": 2.9, "window_w": 0.42, "window_h": 0.45, "recess": 0.14, "shopfronts": false, "lit_ratio": 0.4}},
	"commerce": {"walls": ["beton"], "kind": "commerce", "color": Color(0.7, 0.71, 0.72), "roof_h": 0.0,
		"facade": {"floor_h": 5.0, "ground_h": 5.5, "bay": 7.0, "window_w": 0.7, "window_h": 0.2, "shopfronts": false, "lit_ratio": 0.2}},
}

var profile: Dictionary
var signal_materials: Array[Material] = []
var building_count: int = 0
var size: float = 0.0
var pitch: float = 0.0
var street: float = 0.0
var ring: float = 0.0
var blocks: int = 0

static var _parked: Dictionary = {}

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
var hangouts: Array[Transform3D] = [] # pieds d'immeubles où des habitants discutent (Traffic)
var _shutters: Array[Material] = []
var _occupied: Array[Rect2] = [] # emprises au sol des cités, à éviter pour les arbres
var _lamps := PackedVector3Array() # lanternes : World y promène un nombre fixe de lumières
var _awning_mats: Array[Material] = [_awning(Color(0.34, 0.04, 0.04)), _awning(Color(0.05, 0.16, 0.1)), _awning(Color(0.05, 0.07, 0.18))]
var _unit_plane: PlaneMesh = PlaneMesh.new()
var _mansard: ArrayMesh = ProcMesh.frustum(Vector3(0.0, -0.5, 0.0), Vector2(0.5, 0.5), Vector3(0.0, 0.5, 0.0), Vector2(0.36, 0.36))
var _gable: ArrayMesh = ProcMesh.frustum(Vector3(0.0, -0.5, 0.0), Vector2(0.5, 0.5), Vector3(0.0, 0.5, 0.0), Vector2(0.5, 0.01))
# Ressources partagées du mobilier (une seule instance par ville).
var _dark := ProcMesh.material(Color(0.06, 0.06, 0.06), 0.5, 0.5)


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
		if lm.has("blocks"): # emprise donnée en îlots (i, j, largeur, hauteur)
			var b: Rect2i = lm["blocks"]
			lm["clear"] = block_rect(b.position.x, b.position.y).merge(block_rect(b.end.x - 1, b.end.y - 1))
			lm["pos"] = (lm["clear"] as Rect2).get_center()
		if lm.has("clear"):
			_clear.append(lm["clear"])
	for c: Color in profile.get("shutters", []):
		_shutters.append(ProcMesh.material(c, 0.55))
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
	_city_signs()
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


func add_part(mesh: Mesh, mat: Material, pos: Vector3, collider_size: Vector3 = Vector3.ZERO, turn: Basis = Basis()) -> MeshInstance3D:
	var mi := ProcMesh.part(self, mesh, pos, mat)
	mi.basis = turn
	if collider_size != Vector3.ZERO:
		add_collider(ProcMesh.box_shape(collider_size), Transform3D(Basis(), pos))
	return mi


## Maillage déjà en coordonnées locales (troncs de pyramide) ; collision convexe optionnelle.
func add_mesh(mesh: Mesh, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := ProcMesh.part(self, mesh, Vector3.ZERO, mat)
	if collide:
		add_collider(mesh.create_convex_shape(), Transform3D.IDENTITY)
	return mi


## Maçonnerie des monuments : pierre appareillée, ou béton lissé si `joints` est nul.
func stone(color: Color, block: Vector2 = Vector2(0.9, 0.45), joints: float = 1.0) -> ShaderMaterial:
	return Assets.surface("pierre" if joints > 0.0 else "beton", block.y * 10.0 if joints > 0.0 else 5.0, color / 0.72 if joints > 0.0 else color / 0.5)


func lamps() -> PackedVector3Array:
	return _lamps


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
		"tex_c": Assets.tex("bitume_c"), "tex_n": Assets.tex("bitume_n"), "wall_c": Assets.tex("pierre_c"), "grid_markings": true, "pitch": pitch, "street": street,
		"grid_rect": Vector4(g.x + ring, g.z + ring, g.x + grid_end, g.z + grid_end)})
	_mats["road"] = mat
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
		_batch_box("deck", Vector3(b.size.x, 1.0, b.size.y), Vector3(c.x, -0.5, c.y), _mats["road"], true)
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
	var pavement := Assets.surface("dalles", 3.0, Color(1.15, 1.12, 1.08))
	var plaza := Assets.surface("paves", 2.0, Color(1.7, 1.62, 1.5))
	var granite := Assets.surface("beton", 5.0, Color(0.82, 0.8, 0.78))
	for r: Rect2 in _clear: # esplanades des monuments
		var c := r.get_center()
		_batch_box("plaza", Vector3(r.size.x, SIDEWALK_H, r.size.y), Vector3(c.x, SIDEWALK_H * 0.5, c.y), plaza, true)
		if profile.get("morris", false): # Paris : bouche de métro et kiosque sur chaque esplanade
			var m := Vector3(r.position.x + 4.0, SIDEWALK_H, r.position.y + 5.0)
			_prop("metro", Transform3D(Basis(), m), 400.0)
			for side: float in [-1.42, 1.42]:
				add_collider(ProcMesh.box_shape(Vector3(0.2, 1.2, 5.2)), Transform3D(Basis(), m + Vector3(side, 0.6, 0.0)))
			var k := Vector3(r.end.x - 3.5, SIDEWALK_H, r.end.y - 3.5)
			_prop("kiosque", Transform3D(Basis(), k), 400.0)
			add_collider(ProcMesh.box_shape(Vector3(2.5, 3.4, 2.5)), Transform3D(Basis(), k + Vector3.UP * 1.7))
	for i: int in blocks:
		for j: int in blocks:
			var r := block_rect(i, j)
			if not has_sidewalk(i, j):
				continue
			var c := r.get_center()
			_batch_box("sidewalk", Vector3(r.size.x, SIDEWALK_H, r.size.y), Vector3(c.x, SIDEWALK_H * 0.5, c.y), pavement, true)
			for e: Array in [[Vector2(r.size.x + 0.1, 0.32), Vector2(c.x, r.position.y + 0.11)], [Vector2(r.size.x + 0.1, 0.32), Vector2(c.x, r.end.y - 0.11)],
					[Vector2(0.32, r.size.y + 0.1), Vector2(r.position.x + 0.11, c.y)], [Vector2(0.32, r.size.y + 0.1), Vector2(r.end.x - 0.11, c.y)]]: # bordures de granit
				var ks: Vector2 = e[0]
				var kc: Vector2 = e[1]
				_batch_box("kerb", Vector3(ks.x, SIDEWALK_H + 0.012, ks.y), Vector3(kc.x, (SIDEWALK_H + 0.012) * 0.5, kc.y), granite, false)
			_furnish(r, i, j)
			var style := _style_at(c)
			var kind: String = STYLES[style]["kind"]
			if kind == "perimeter" and _rng.randf() < 0.07:
				_park(r)
			elif kind in ["cite", "pavillons", "commerce"]:
				Suburbs.build(self, r, kind, Vector2i(i, j))
			else:
				_buildings(r, style)


func _touches_water(r: Rect2) -> bool:
	for w: Rect2 in _water:
		if w.intersects(r):
			return true
	return false


func _free_spot(p: Vector2, margin: float) -> bool:
	for r: Rect2 in _occupied:
		if r.grow(margin).has_point(p):
			return false
	return true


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
	var hr: Vector2 = st["h"]
	match st["kind"]:
		"perimeter":
			var d := minf(st["depth"], minf(inner.size.x, inner.size.y) * 0.5)
			_lot_row(inner.position.x, inner.end.x, inner.position.y, d, true, st, style_name, -1)
			_lot_row(inner.position.x, inner.end.x, inner.end.y - d, d, true, st, style_name, 1)
			_lot_row(inner.position.y + d, inner.end.y - d, inner.position.x, d, false, st, style_name, -1)
			_lot_row(inner.position.y + d, inner.end.y - d, inner.end.x - d, d, false, st, style_name, 1)
		"hall":
			var halls := 2 if inner.size.x > 44.0 else 1
			var hw := (inner.size.x - (halls - 1) * 6.0) / halls
			for k: int in halls:
				var s := Vector3(hw, _rng.randf_range(hr.x, hr.y), inner.size.y - 4.0)
				_building(s, Vector2(inner.position.x + hw * 0.5 + k * (hw + 6.0), inner.get_center().y), true, style_name, st)
		"slab":
			var slabs := 2 if inner.size.y > 45.0 else 1
			for k: int in slabs:
				var s := Vector3(inner.size.x * 0.8, _rng.randf_range(hr.x, hr.y), 13.0)
				var z := inner.get_center().y if slabs == 1 else inner.position.y + 8.0 + k * (inner.size.y - 16.0)
				_building(s, Vector2(inner.get_center().x, z), true, style_name, st)


## face : côté de la rue (-1/+1) le long de l'axe perpendiculaire à la rangée.
func _lot_row(a: float, b: float, band: float, depth: float, along_x: bool, st: Dictionary, style_name: String, face: int) -> void:
	var lot: Vector2 = st["lot"]
	var hr: Vector2 = st["h"]
	var pos := a
	while b - pos > 1.0:
		var w := _rng.randf_range(lot.x, lot.y)
		if b - pos - w < lot.x:
			w = b - pos
		var s := Vector3(w, _rng.randf_range(hr.x, hr.y), depth) if along_x else Vector3(depth, _rng.randf_range(hr.x, hr.y), w)
		var c := Vector2(pos + w * 0.5, band + depth * 0.5) if along_x else Vector2(band + depth * 0.5, pos + w * 0.5)
		var side := 0 # les rangées est-ouest tiennent les angles : leur pignon donne sur la rue nord-sud
		if along_x and pos == a:
			side = -1
		elif along_x and b - pos - w < 0.01:
			side = 1
		_building(s, c, along_x, style_name, st, face, side)
		pos += w


func _building(s: Vector3, c: Vector2, ridge_x: bool, style_name: String, st: Dictionary, face: int = 0, side: int = 0) -> void:
	var wall: String = (st["walls"] as Array)[_rng.randi() % (st["walls"] as Array).size()]
	var mat := _facade_material(style_name, wall)
	var tv: float = profile["tint_var"]
	var tint := Color(1.0 + _rng.randf_range(-tv, tv), 1.0 + _rng.randf_range(-tv, tv) * 0.8, 1.0 + _rng.randf_range(-tv, tv) * 0.6, _rng.randf_range(0.01, 1.0))
	_batch_box("bld_" + style_name + wall, s, Vector3(c.x, SIDEWALK_H + s.y * 0.5, c.y), mat, true, tint)
	if _cornice_mat == null:
		_cornice_mat = Assets.surface("pierre", 4.0, (profile["stone"] as Color) / 0.74, {"local_jitter": 1.0})
	var top := SIDEWALK_H + s.y
	_batch_box("cornice", Vector3(s.x + 0.16, 0.35, s.z + 0.16), Vector3(c.x, top - 0.2, c.y), _cornice_mat, false)
	var roof_h: float = st["roof_h"]
	_roof_clutter(s, c, top, roof_h, ridge_x)
	if face != 0:
		_street_details(s, c, Vector3(0.0, 0.0, face) if ridge_x else Vector3(face, 0.0, 0.0), st)
	if side != 0:
		_street_details(s, c, Vector3(side, 0.0, 0.0), st)
	if roof_h > 0.0:
		var mansard: bool = profile["roof_kind"] == "mansard" and st["kind"] == "perimeter"
		var length := s.x if ridge_x else s.z
		var width := s.z if ridge_x else s.x
		var basis := Basis(Vector3.UP, 0.0 if ridge_x else PI * 0.5) * Basis.from_scale(Vector3(length, roof_h, width))
		_batch("roof_mansard" if mansard else "roof", _mansard if mansard else _gable, _roof_material(), Transform3D(basis, Vector3(c.x, SIDEWALK_H + s.y + roof_h * 0.5, c.y)))
		if mansard:
			_dormers(length, width, c, top, roof_h, ridge_x)
	building_count += 1


## Côté rue, en vrais modèles : corniche, bandeau, balcons et garde-corps de fonte, encadrements de baies,
## porte cochère, store banne. Les cotes reprennent celles du shader de façade.
func _street_details(s: Vector3, c: Vector2, n: Vector3, st: Dictionary) -> void:
	var f := Basis(Vector3.UP, atan2(n.x, n.z)) # repère local : +z sort de la façade
	var w := s.z if n.x != 0.0 else s.x
	var half := (s.x if n.x != 0.0 else s.z) * 0.5
	var base := Transform3D(f, Vector3(c.x, SIDEWALK_H, c.y) + n * half)
	var fc: Dictionary = st["facade"]
	var gh: float = fc.get("ground_h", 4.2)
	var fh: float = fc.get("floor_h", 3.1)
	var haussmann: bool = fc.get("balconies", false)
	var metres := maxi(roundi(w), 1)
	var step := w / metres
	for k: int in metres:
		var x := (k + 0.5) * step - w * 0.5
		_prop("corniche", base * Transform3D(Basis.from_scale(Vector3(step, 1.0, 1.0)), Vector3(x, s.y - 0.5, 0.0)), MID, _cornice_mat)
	_prop("bandeau", base * Transform3D(Basis.from_scale(Vector3(w, 1.0, 1.0)), Vector3(0.0, gh - 0.2, 0.0)), MID, _cornice_mat)
	var bays := maxi(int(w / float(fc["bay"])), 1)
	var bw := w / bays
	var win := Vector2(bw * float(fc.get("window_w", 0.45)), fh * float(fc.get("window_h", 0.58)))
	var shutter: Material = _shutters[_rng.randi() % _shutters.size()] if not _shutters.is_empty() and not haussmann and _rng.randf() < 0.85 else null
	for fi: int in int((s.y - gh) / fh):
		var y := gh + fi * fh
		var gallery: bool = haussmann and (fi == 1 or fi == 4) and y + 1.5 < s.y
		if gallery:
			for k: int in metres:
				var x := (k + 0.5) * step - w * 0.5
				var wide := Basis.from_scale(Vector3(step, 1.0, 1.0))
				_prop("balcon", base * Transform3D(wide, Vector3(x, y, 0.0)), MID, _cornice_mat)
				_prop("garde_corps", base * Transform3D(wide, Vector3(x, y + 0.14, 0.60)), NEAR)
		for b: int in bays:
			var foot := Vector3((b + 0.5) * bw - w * 0.5, y + 0.45 * fh - win.y * 0.5, 0.0)
			_prop("encadrement", base * Transform3D(Basis.from_scale(Vector3(win.x, win.y, 1.0)), foot), NEAR, _cornice_mat)
			if shutter != null:
				_prop("volet", base * Transform3D(Basis.from_scale(Vector3(win.x, win.y, 1.0)), foot), NEAR, shutter)
			if not gallery:
				_prop("garde_corps", base * Transform3D(Basis.from_scale(Vector3(win.x, 0.55, 1.0)), foot + Vector3(0.0, 0.05, 0.03)), NEAR)
	if fc.get("shopfronts", false):
		_prop("porte", base * Transform3D(Basis.from_scale(Vector3(minf(bw * 0.86 / 2.1, 1.05), (gh - 0.95) / 3.44, 1.0)), Vector3(bw * 0.5 - w * 0.5, 0.0, 0.17)), NEAR)
		if _rng.randf() < 0.45:
			_prop("store", base * Transform3D(Basis.from_scale(Vector3(w - bw - 0.3, 1.0, 1.0)), Vector3(bw * 0.5, gh - 0.95, 0.02)), MID, _awning_mats[_rng.randi() % _awning_mats.size()])
		if w > 9.0 and _rng.randf() < 0.3: # terrasse de café contre la devanture
			for k: int in int((w - bw - 2.0) / 2.1):
				_prop("terrasse", base * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.15, 0.15)), Vector3(bw - w * 0.5 + 1.4 + k * 2.1, 0.0, 0.55)), NEAR)


static func _awning(color: Color) -> StandardMaterial3D:
	var m := ProcMesh.material(color, 0.9)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Lucarnes de pierre à toit cintré, régulières sur les deux brisis du toit mansardé.
func _dormers(length: float, width: float, c: Vector2, top: float, _roof_h: float, ridge_x: bool) -> void:
	var count := int(length / 2.9)
	for side: float in [-1.0, 1.0]:
		var n := Vector3(0.0, 0.0, side) if ridge_x else Vector3(side, 0.0, 0.0)
		var base := Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), Vector3(c.x, top + 0.25, c.y) + n * (width * 0.5 - 0.35))
		for k: int in count:
			_prop("lucarne", base * Transform3D(Basis(), Vector3(((k + 0.5) / count - 0.5) * length, 0.0, 0.0)), MID + 120.0)


## Silhouettes de toits : cheminées sur les toits pentus ; climatiseurs, cage d'escalier et antenne
## sur les toits plats.
func _roof_clutter(s: Vector3, c: Vector2, top: float, roof_h: float, ridge_x: bool) -> void:
	var length := s.x if ridge_x else s.z
	var along := Vector2(1.0, 0.0) if ridge_x else Vector2(0.0, 1.0)
	if roof_h > 0.0:
		for k: int in maxi(int(length / 7.0), 1):
			var t := (k + 0.5) / maxi(int(length / 7.0), 1) - 0.5
			var p := c + along * t * length * 0.85 + along.orthogonal() * _rng.randf_range(-0.8, 0.8)
			_prop("souche", Transform3D(Basis(Vector3.UP, 0.0 if ridge_x else PI * 0.5).scaled(Vector3(1.0, (roof_h + 1.4) / 3.1, 1.0)), Vector3(p.x, top, p.y)), 500.0)
		if _rng.randf() < 0.5:
			_prop("antenne", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(c.x, top + roof_h - 0.2, c.y)), MID)
		return
	for k: int in _rng.randi_range(1, 3):
		var p := c + Vector2(_rng.randf_range(-0.35, 0.35) * s.x, _rng.randf_range(-0.35, 0.35) * s.z)
		_prop("clim", Transform3D(Basis(), Vector3(p.x, top, p.y)), 400.0)
	if _rng.randf() < 0.5:
		var p := c + Vector2(_rng.randf_range(-0.3, 0.3) * s.x, _rng.randf_range(-0.3, 0.3) * s.z)
		_batch_box("roof_stair", Vector3(2.6, 2.4, 3.0), Vector3(p.x, top + 1.2, p.y), _cornice_mat, false)
	if _rng.randf() < 0.4:
		var p := c + Vector2(_rng.randf_range(-0.4, 0.4) * s.x, _rng.randf_range(-0.4, 0.4) * s.z)
		_prop("antenne", Transform3D(Basis(), Vector3(p.x, top, p.y)), 400.0)


func _park(r: Rect2) -> void:
	var grass := Assets.surface("herbe", 4.0, Color(1.15, 1.0, 0.95))
	var c := r.get_center()
	_batch_box("lawn", Vector3(r.size.x - 6.0, 0.06, r.size.y - 6.0), Vector3(c.x, SIDEWALK_H + 0.03, c.y), grass, false)
	for k: int in _rng.randi_range(6, 12):
		_tree(Vector3(_rng.randf_range(r.position.x + 5.0, r.end.x - 5.0), SIDEWALK_H, _rng.randf_range(r.position.y + 5.0, r.end.y - 5.0)))
	for k: int in 4:
		var at := c + Vector2(cos(k * PI * 0.5), sin(k * PI * 0.5)) * 8.0
		_prop("banc", Transform3D(Basis(Vector3.UP, PI * 0.5 - k * PI * 0.5), Vector3(at.x, SIDEWALK_H + 0.05, at.y)), MID)


## Panneaux d'entrée de ville sur les quatre côtés, ligne verte peinte au sol (Nantes).
func _city_signs() -> void:
	var white := ProcMesh.material(Color(0.82, 0.82, 0.8), 0.45)
	var red := ProcMesh.material(Color(0.6, 0.03, 0.03), 0.45)
	var mid := size * 0.5 + 14.0
	for e: Array in [[Vector2(mid, 4.0), PI], [Vector2(mid, size - 4.0), 0.0], [Vector2(4.0, mid), -PI * 0.5], [Vector2(size - 4.0, mid), PI * 0.5]]:
		var p: Vector2 = e[0]
		if is_water(p):
			continue
		var f := Transform3D(Basis(Vector3.UP, float(e[1])), Vector3(p.x, 0.0, p.y))
		_batch("panneau_rouge", _unit_box, red, f * Transform3D(Basis.from_scale(Vector3(3.0, 0.95, 0.05)), Vector3(0.0, 2.1, 0.0)))
		_batch("panneau_blanc", _unit_box, white, f * Transform3D(Basis.from_scale(Vector3(2.84, 0.79, 0.07)), Vector3(0.0, 2.1, 0.0)))
		for side: float in [-1.1, 1.1]:
			_batch("panneau_pied", _unit_box, _dark, f * Transform3D(Basis.from_scale(Vector3(0.08, 2.1, 0.08)), Vector3(side, 1.05, -0.06)))
		sign_text(String(profile["sign"]), f * Vector3(0.0, 2.1, 0.045), float(e[1]), 0.3, Color(0.02, 0.02, 0.02))
	if profile.get("green_line", false):
		var paint := ProcMesh.material(Color(0.08, 0.5, 0.12), 0.7)
		var k := street_x(6) + 3.0
		_batch_box("ligne_verte", Vector3(0.18, 0.012, street_x(blocks) - ring), Vector3(k, 0.012, size * 0.5), paint, false)
		_batch_box("ligne_verte", Vector3(street_x(blocks) - ring, 0.012, 0.18), Vector3(size * 0.5, 0.012, street_x(5) + 3.0), paint, false)


## Texte peint sur un panneau ou une enseigne ; `height` = hauteur des capitales en mètres.
func sign_text(text: String, at: Vector3, yaw: float, height: float, color: Color, glow: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = height / 46.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = not glow
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 400.0
	add_child(l)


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
		_street_furniture(a, b, horizontal, fixed, e[5] as Vector3)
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
		_prop("morris", Transform3D(Basis(), p), 400.0)
		add_collider(ProcMesh.box_shape(Vector3(1.4, 4.0, 1.4)), Transform3D(Basis(), p + Vector3.UP * 2.0))


## Petit mobilier entre les lampadaires, côté chaussée : le milieu du trottoir reste libre pour les passants.
func _street_furniture(a: float, b: float, horizontal: bool, fixed: float, out: Vector3) -> void:
	var f := Basis(Vector3.UP, atan2(out.x, out.z))
	var t := a + 7.0
	var shelter := _rng.randf() < 0.22
	while t < b - 6.0:
		var p := Vector3(t, SIDEWALK_H, fixed) if horizontal else Vector3(fixed, SIDEWALK_H, t)
		if fmod(t - a - 4.0, 26.0) > 3.0 and fmod(t - a - 4.0, 26.0) < 23.0:
			if shelter:
				shelter = false
				_prop("abribus", Transform3D(f, p + out * 0.02), MID)
				add_collider(ProcMesh.box_shape(Vector3(4.0, 2.4, 0.15)), Transform3D(f, p - out * 0.62 + Vector3.UP * 1.2))
			else:
				var pick := _rng.randi() % 11
				var item: String = ["poubelle", "potelet", "banc", "boite_lettres", "horodateur", "armoire", "scooter", "potelet", "potelet", "", ""][pick]
				if item == "potelet":
					for k: int in 4:
						var q := p + (Vector3.RIGHT if horizontal else Vector3.BACK) * (k * 1.4 - 2.1) + out * 0.25
						_prop("potelet", Transform3D(f, q), NEAR)
				elif item != "":
					var turn := Basis(Vector3.UP, PI * 0.5) if item == "scooter" else Basis(Vector3.UP, PI if item in ["horodateur", "armoire", "boite_lettres", "poubelle"] else 0.0)
					_prop(item, Transform3D(f * turn, p + out * 0.1), NEAR + 40.0)
					if item in ["armoire", "boite_lettres", "banc"]:
						add_collider(ProcMesh.box_shape(Vector3(1.4 if item != "boite_lettres" else 0.5, 1.0, 0.5)), Transform3D(f, p + out * 0.1 + Vector3.UP * 0.5))
		t += _rng.randf_range(6.0, 9.5)


## Voitures garées le long du trottoir : mêmes modèles que la circulation, version allégée au loin, avec collision.
func _parked_cars(a: float, b: float, horizontal: bool, curb: float, out: Vector3) -> void:
	var t := a + 9.0
	while t < b - 9.0:
		var p := (Vector3(t, 0.0, curb) if horizontal else Vector3(curb, 0.0, t)) + out * 1.08
		if _rng.randf() < 0.62 and not is_water(Vector2(p.x, p.z)) and not is_clear(Vector2(p.x, p.z)):
			var yaw := (PI * 0.5 if horizontal else 0.0) + (PI if _rng.randf() < 0.5 else 0.0) + _rng.randf_range(-0.03, 0.03)
			var xf := Transform3D(Basis(Vector3.UP, yaw), p)
			parked_car(xf)
		t += _rng.randf_range(5.7, 7.0)


## Voiture garée (décor) : roues au sol à la hauteur de l'origine de `xf`.
func parked_car(xf: Transform3D) -> void:
	var kind: StringName = Traffic.KIND_MIX[_rng.randi() % Traffic.KIND_MIX.size()]
	var spec: Dictionary = Vehicle.KINDS[kind]
	var paint: Color = Traffic.PAINTS[_rng.randi() % Traffic.PAINTS.size()]
	paint.a = _rng.randf_range(0.3, 1.0) # saleté
	for part: String in ["caisse", "details", "habitacle"]:
		_batch("%s_%s" % [kind, part], _parked_mesh(kind, part), null, xf, paint, 0.0, 75.0, NO_SHADOW)
	_batch("%s_ombre" % kind, _parked_mesh(kind, "loin"), null, xf, paint, 0.0, 75.0, SHADOW_ONLY)
	_batch("%s_loin" % kind, _parked_mesh(kind, "loin"), null, xf, paint, 75.0, 520.0, NO_SHADOW)
	var axles: Vector2 = spec["axles"]
	var track: float = spec["track"]
	for w: int in 4:
		var side := 1.0 if w % 2 == 0 else -1.0
		_batch("%s_roue" % kind, Assets.mesh("cars/" + kind, "roue"), null, xf * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(track * side, float(spec["r"]), axles.x if w < 2 else axles.y)), Color.WHITE, 0.0, 75.0, NO_SHADOW)
	var box: Vector3 = spec["size"]
	add_collider(ProcMesh.box_shape(box), xf.translated_local(Vector3(0.0, 0.25 + box.y * 0.5, 0.0)))


## Pièce de voiture garée : la peinture vient de la couleur d'instance.
static func _parked_mesh(kind: StringName, part: String) -> Mesh:
	var key := "%s_%s" % [kind, part]
	if not _parked.has(key):
		var m := Assets.mesh("cars/" + kind, part).duplicate() as ArrayMesh
		for s: int in m.get_surface_count():
			var src := m.surface_get_material(s)
			if src == null:
				continue
			if src.resource_name == "paint":
				var paint := Vehicle.paint_material(kind, Color.WHITE, 1.0)
				paint.set_shader_parameter(&"instanced", true)
				m.surface_set_material(s, paint)
			elif src.resource_name == "plate":
				m.surface_set_material(s, Vehicle.plate_material(kind.length() + part.length()))
			elif src is ShaderMaterial and (src as ShaderMaterial).get_shader_parameter(&"front") != null: # feux éteints
				var off := src.duplicate() as ShaderMaterial
				off.set_shader_parameter(&"always_off", true)
				m.surface_set_material(s, off)
		_parked[key] = m
	return _parked[key]


## out : direction de la chaussée (la crosse penche au-dessus de la rue).
func _lamp(p: Vector3, out: Vector3) -> void:
	_prop("lampadaire", Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), p), MID)
	_lamps.append(to_global(p + out * 1.0 + Vector3.UP * 5.2))


func _tree(p: Vector3) -> void:
	var s := _rng.randf_range(0.85, 1.15)
	var id: String = ["arbre_a", "arbre_b"][_rng.randi() % 2]
	var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), p)
	_prop(id + "_bois", xf, 85.0)
	_batch(id + "_tronc", Assets.mesh("props/props", id + "_loin_bois"), null, xf, Color.WHITE, 85.0, 450.0)
	_prop(id + "_feuilles", xf, 85.0)
	_batch(id + "_ombre", Assets.mesh("props/props", id + "_loin_feuilles"), null, xf, Color.WHITE, 0.0, 85.0, SHADOW_ONLY)
	_batch(id + "_loin", Assets.mesh("props/props", id + "_loin_feuilles"), null, xf, Color.WHITE, 85.0, 900.0)


## Modèle de props.glb, affiché jusqu'à `far` mètres ; `mat` remplace ses matériaux si donné.
func _prop(id: String, xf: Transform3D, far: float, mat: Material = null) -> void:
	_batch(id + (str(mat.get_instance_id()) if mat != null else ""), Assets.mesh("props/props", id), mat, xf, Color.WHITE, 0.0, far, NO_SHADOW if id in FLAT_PROPS else SHADOWS)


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
	var xf := Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)), base)
	_prop("feu", xf, 400.0)
	for color: int in 3: # 0 vert (bas), 1 orange, 2 rouge (haut)
		_prop("feu_%d" % color, xf, 400.0, signal_materials[axis * 3 + color])


# --- Matériaux et lots MultiMesh -----------------------------------------------------------------

func _facade_material(style_name: String, wall: String) -> Material:
	var key := style_name + wall
	if not _mats.has(key):
		var st: Dictionary = STYLES[style_name]
		var base: Color = st.get("color", profile["stone"])
		var m := facade_material(st["facade"], wall, base * float(st.get("darken", 1.0)))
		m.set_shader_parameter("roof", profile["roof"] if float(st["roof_h"]) > 0.0 else Color(0.3, 0.3, 0.29)) # toits plats : gravier
		_mats[key] = m
	return _mats[key]


## Façade de matière `wall`, teintée vers `color` (la brique garde presque sa couleur).
static func facade_material(params: Dictionary, wall: String, color: Color) -> ShaderMaterial:
	var mean: float = {"pierre": 0.72, "enduit": 0.7, "crepi": 0.75, "beton": 0.5, "brique": 0.36}[wall]
	var m := ProcMesh.shader_material(FACADE, params)
	m.set_shader_parameter("wall_c", Assets.tex(wall + "_c"))
	m.set_shader_parameter("wall_n", Assets.tex(wall + "_n"))
	m.set_shader_parameter("signs", Assets.tex("enseignes_c"))
	m.set_shader_parameter("metres", {"pierre": 4.0, "enduit": 5.0, "crepi": 2.5, "beton": 5.0, "brique": 3.0}[wall])
	m.set_shader_parameter("stone", Color(1.15, 1.1, 1.05) if wall == "brique" else color / mean)
	return m


func _roof_material() -> Material:
	if not _mats.has("roof"):
		var kind := "zinc" if profile["roof_kind"] == "mansard" else ("ardoise" if (profile["roof"] as Color).b > (profile["roof"] as Color).r else "tuile")
		_mats["roof"] = Assets.surface(kind, {"zinc": 3.0, "ardoise": 2.0, "tuile": 2.0}[kind], Color.WHITE, {"local_space": true})
	return _mats["roof"]


func _batch_box(key: String, box_size: Vector3, center: Vector3, mat: Material, collide: bool, custom: Color = Color(1.0, 1.0, 1.0, 0.0)) -> void:
	_batch(key, _unit_box, mat, Transform3D(Basis.from_scale(box_size), center), custom)
	if collide:
		add_collider(ProcMesh.box_shape(box_size), Transform3D(Basis(), center))


## near/far : distances d'affichage ; far = 0 → un seul lot pour toute la ville, visible jusqu'à VIEW_RANGE.
func _batch(key: String, mesh: Mesh, mat: Material, xf: Transform3D, custom: Color = Color(1.0, 1.0, 1.0, 0.0), near: float = 0.0, far: float = 0.0, shadow: int = SHADOWS) -> void:
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "mat": mat, "near": near, "far": far, "shadow": shadow, "cells": {}}
	var cells: Dictionary = _batches[key]["cells"]
	var cell := Vector2i.ZERO if far == 0.0 else Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))
	if not cells.has(cell):
		cells[cell] = [[], []]
	(cells[cell][0] as Array).append(xf)
	(cells[cell][1] as Array).append(custom)


func _flush() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		var cells: Dictionary = b["cells"]
		var far: float = b["far"]
		for cell: Vector2i in cells:
			var mmi := ProcMesh.multimesh(self, b["mesh"], b["mat"], cells[cell][0], cells[cell][1])
			mmi.cast_shadow = b["shadow"]
			mmi.visibility_range_begin = b["near"]
			mmi.visibility_range_end = far if far > 0.0 else VIEW_RANGE
	_batches.clear()
