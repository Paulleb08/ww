class_name CityGenerator
extends Node3D
## Ville réelle à l'échelle 1:1, lue dans assets/cities/<id>.bin (préparé par tools/cities.py à partir de la BD TOPO® de l'IGN).
## Coordonnées locales en mètres (origine = coin nord-ouest, x vers l'est, z vers le sud, chaussée à y = 0).
## Le décor est chargé par carrés de CHUNK mètres autour de la caméra, dans des fils d'exécution séparés :
##   « vue »  (VIEW m)  : murs, toits, sols, eau, en trois ou quatre lots par carré ;
##   « près » (CLOSE m) : collisions, mobilier urbain, voitures garées, détails de façade modélisés.
## Navigation : graphe des vraies rues. Une « voie » (leg) = tronçon × 2 (+ 1 dans le sens inverse).

const CHUNK: float = 200.0
const VIEW: float = 1300.0
const CLOSE: float = 330.0
const SIDEWALK_H: float = 0.15
const MAX_TASKS: int = 3
const SHADOWS := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const NO_SHADOW := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const SHADOW_ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const WATER := "res://src/world/shaders/water.gdshader"
const LAMP := "res://src/world/shaders/lamp.gdshader"
const FOLIAGE := "res://src/world/shaders/foliage.gdshader"
const PROPS := "props/props"
const KIT := "props/facades"

## Mêmes noms, même ordre que tools/cities.py ; mêmes cotes que facade_commun.gdshaderinc. w, h : baie ; sill, sill0 : appui en étage, au rez-de-chaussée.
const STYLES: Array[Dictionary] = [
	{"id": "haussmann", "ground": 4.4, "floor": 3.1, "bay": 2.7, "w": 1.15, "h": 2.25, "sill": 0.30, "sill0": 1.15, "door": 1.9},
	{"id": "faubourg", "ground": 3.8, "floor": 2.9, "bay": 2.4, "w": 1.05, "h": 1.75, "sill": 0.75, "sill0": 1.2, "door": 1.3},
	{"id": "ancien", "ground": 3.8, "floor": 3.0, "bay": 2.3, "w": 1.10, "h": 2.05, "sill": 0.45, "sill0": 1.0, "door": 1.3},
	{"id": "hall", "ground": 5.5, "floor": 5.0, "bay": 7.0},
	{"id": "cite", "ground": 0.4, "floor": 2.8, "bay": 3.0, "w": 1.6, "h": 1.35, "sill": 0.95, "sill0": 0.0},
	{"id": "recent", "ground": 3.4, "floor": 2.8, "bay": 3.0, "w": 1.4, "h": 2.1, "sill": 0.15, "sill0": 0.9},
	{"id": "pavillon", "ground": 0.25, "floor": 2.7, "bay": 2.9, "w": 1.2, "h": 1.25, "sill": 0.9, "sill0": 0.0},
	{"id": "bureaux", "ground": 5.0, "floor": 3.5, "bay": 1.8},
	{"id": "monument", "ground": 6.0, "floor": 7.0, "bay": 6.0, "w": 1.5, "h": 4.2, "sill": 1.6, "sill0": 1.2},
]
const SHOP_TOP: float = 0.95
## Façades anciennes de chaque région (pièces de tools/facades.py) : `noble` pour le premier étage, `window` au-dessus,
## `shutters` = part des immeubles à persiennes.
const REGIONS: Dictionary = {
	"nantes": {"window": "fen_a1", "noble": "fen_a2", "cornice": "corniche_s", "dormer": "lucarne_pierre", "shutters": 0.15, "quoins": true},
	"paris": {"window": "fen_a3", "noble": "fen_a3", "cornice": "corniche_s", "dormer": "lucarne_zinc", "shutters": 0.55, "quoins": false},
	"bordeaux": {"window": "fen_a1", "noble": "fen_a2", "cornice": "corniche_s", "dormer": "", "shutters": 0.3, "quoins": true},
	"marseille": {"window": "fen_a5", "noble": "fen_a5", "cornice": "genoise", "dormer": "", "shutters": 0.95, "quoins": false},
	"lyon": {"window": "fen_a4", "noble": "fen_a4", "cornice": "avant_toit", "dormer": "", "shutters": 0.1, "quoins": true},
}
const REGION_OF: Dictionary = {"nantes_nord": "nantes", "saint_denis": "paris", "merignac": "bordeaux", "marseille_nord": "marseille", "lyon_est": "lyon"}
## Couches de assets/textures/sols_*.png (tools/photos.py) ; 12 = zinc, dessiné par sols.gdshader.
enum Layer { TROTTOIR, GRANIT, PAVES, HERBE, TERRE, MOELLONS, BALLAST, PARKING, ARDOISE, TUILE, GRAVIER, DALLES, ZINC }
const GROUNDS: Dictionary = {
	"trottoir": [Layer.TROTTOIR, Color(0.46, 0.455, 0.445)], "bordure": [Layer.GRANIT, Color(0.55, 0.54, 0.525)], "place": [Layer.PAVES, Color(0.53, 0.51, 0.47)],
	"herbe": [Layer.HERBE, Color(0.34, 0.37, 0.24)], "cour": [Layer.TERRE, Color(0.47, 0.45, 0.41)], "quai": [Layer.MOELLONS, Color(0.60, 0.57, 0.51)],
	"parapet": [Layer.GRANIT, Color(0.74, 0.71, 0.64)], "ballast": [Layer.BALLAST, Color(0.42, 0.39, 0.36)], "stade": [Layer.PARKING, Color(0.24, 0.42, 0.34)],
	"tennis": [Layer.PARKING, Color(0.55, 0.30, 0.22)], "parking": [Layer.PARKING, Color(0.40, 0.40, 0.40)],
}
const ROOFS: Dictionary = {"zinc": [Layer.ZINC, Color(0.56, 0.59, 0.63)], "ardoise": [Layer.ARDOISE, Color(0.35, 0.37, 0.41)], "tuile": [Layer.TUILE, Color(0.54, 0.37, 0.29)],
	"gravier": [Layer.GRAVIER, Color(0.52, 0.51, 0.48)]}
const ACCENTS: Array[Color] = [Color(0.55, 0.34, 0.25), Color(0.30, 0.38, 0.44), Color(0.62, 0.54, 0.36), Color(0.36, 0.42, 0.34), Color(0.55, 0.52, 0.48), Color(0.42, 0.24, 0.22)]
const AWNINGS: Array[Color] = [Color(0.34, 0.04, 0.04), Color(0.05, 0.16, 0.1), Color(0.05, 0.07, 0.18)]
## Boîte de collision du mobilier : dimensions et hauteur du centre.
const SOLID: Dictionary = {"arbre": [Vector3(0.45, 4.0, 0.45), 2.0], "abribus": [Vector3(4.0, 2.4, 0.2), 1.2], "armoire": [Vector3(1.16, 1.3, 0.44), 0.65], "boite_lettres": [Vector3(0.46, 1.4, 0.34), 0.7],
	"morris": [Vector3(1.4, 4.0, 1.4), 2.0], "banc": [Vector3(1.9, 0.8, 0.5), 0.4], "haie": [Vector3(1.6, 1.3, 0.5), 0.65], "muret": [Vector3(1.55, 0.95, 0.22), 0.47], "grillage": [Vector3(1.6, 1.5, 0.06), 0.75],
	"lampadaire": [Vector3(0.16, 5.0, 0.16), 2.5], "feu": [Vector3(0.16, 3.4, 0.16), 1.7]}
## Mobilier que les voitures traversent sans le sentir, mais qu'elles emportent.
const FLIMSY: Dictionary = {"poubelle": [Vector3(0.5, 1.0, 0.5), 0.5], "horodateur": [Vector3(0.35, 1.5, 0.3), 0.75], "potelet": [Vector3(2.9, 1.0, 0.12), 0.5], "scooter": [Vector3(1.7, 1.1, 0.6), 0.55]}
## Ce qui s'arrache (choc ou explosion) : masse en kg. Le reste (arbres, colonnes) ne bouge pas.
const LOOSE: Dictionary = {"abribus": 300.0, "armoire": 120.0, "boite_lettres": 60.0, "banc": 70.0, "haie": 40.0, "muret": 400.0, "grillage": 25.0, "lampadaire": 130.0, "feu": 90.0,
	"poubelle": 15.0, "potelet": 30.0, "horodateur": 60.0, "scooter": 110.0, "voiture": 0.0}
const PIECE_CELL: float = 10.0
const MAX_DEBRIS: int = 40

## Élément de mobilier posé : de quoi le retrouver, l'arracher et le contourner.
class Piece extends RefCounted:
	var kind: String
	var id: int
	var block: Block
	var xf: Transform3D # monde, au centre de la boîte
	var size: Vector3
	var shape: int = -1
	var rows: Array = [] # [lot, cellule, rang] de chaque instance affichée
	var car: StringName
	var paint: Color

	func broken() -> bool:
		return block.broken.has(id)

## Carré de décor et avancement de ses deux niveaux de détail.
class Block extends RefCounted:
	var rect: Rect2
	var offset: int
	var bytes: int
	var plain: int
	var nodes: Array[Node3D] = [null, null]
	var tasks: Array[int] = [-1, -1]
	var built: Array[Node3D] = [null, null] # terminé par un fil, pas encore ajouté à la scène
	var lamps := PackedVector3Array()
	var shops := PackedVector3Array()
	var body: StaticBody3D
	var faces := PackedVector3Array() # sol et bas des murs : collisions et recherche de chemin
	var pieces: Array[Piece] = []
	var meshes: Dictionary = {} # [lot, cellule] -> MultiMesh
	var broken: Dictionary = {} # rang des pièces arrachées, pour toute la partie

var profile: Dictionary
var building_count: int = 0
var size := Vector2.ZERO
var hangouts: Array[Transform3D] = [] # pieds d'immeubles où des habitants discutent (Traffic)
var node_points := PackedVector2Array()
var chart: Texture2D # carte du radar
var landmarks: Array = []

static var _wall_mat: ShaderMaterial
static var _ground_mat: ShaderMaterial
static var _road_mat: ShaderMaterial
static var _water_mats: Dictionary = {}
static var _lots: Dictionary = {}

var _file: String
var _pieces: Dictionary = {} # case de PIECE_CELL m (monde) -> Array de Piece
var _data_start: int
var _level: float # surface de l'eau
var _blocks: Array[Block] = []
var _grid: Dictionary = {} # Vector2i -> Block
var _timer: float = 0.0
var _landmarks: Array[Rect2] = []
var _pavement: Array = GROUNDS["trottoir"]

var _edge_points: PackedVector2Array
var _edge_start: PackedInt32Array
var _edge_meta: PackedInt32Array # 8 par tronçon : nœud a, nœud b, sens unique, nom, importance, largeur, décalage aller, retour (cm)
var _names: Array
var _radius: PackedFloat32Array
var _lit: Dictionary = {}
var _outs: Array[PackedInt32Array] = []
var _lanes: Dictionary = {} # leg -> Curve2D
var _edge_cells: Dictionary = {}
var _paths: PackedVector2Array
var _path_start: PackedInt32Array
var _path_cells: Dictionary = {}
var _routes: AStar2D
var _mask: PackedByteArray
var _mask_w: int
var _districts: Array
var _district_points: PackedVector2Array


func _ready() -> void:
	name = String(profile["name"])
	var origin: Vector2 = profile["origin"]
	position = Vector3(origin.x, 0.0, origin.y)
	_file = "res://assets/cities/%s.bin" % profile["id"]
	chart = load("res://assets/cities/%s_carte.png" % profile["id"]) as Texture2D
	var f := FileAccess.open(_file, FileAccess.READ)
	f.seek(4)
	var head := f.get_32()
	var plain := f.get_32()
	var index: Dictionary = bytes_to_var(f.get_buffer(head).decompress(plain, FileAccess.COMPRESSION_DEFLATE))
	_data_start = 12 + head
	var s: Array = index["size"]
	size = Vector2(s[0], s[1])
	building_count = index["buildings"]
	for c: Array in index["chunks"]:
		var b := Block.new()
		b.rect = Rect2(c[0] * CHUNK, c[1] * CHUNK, CHUNK, CHUNK)
		b.offset = c[2]
		b.bytes = c[3]
		b.plain = c[4]
		_blocks.append(b)
		_grid[Vector2i(c[0], c[1])] = b
	_mask = index["mask"]
	_mask_w = index["mask_w"]
	_districts = index["district_names"]
	_district_points = index["district_points"]
	_index_roads(index)
	_pavement = profile.get("pavement", GROUNDS["trottoir"])
	_level = index["water_level"]
	if not _water_mats.has(_level):
		_water_mats[_level] = ProcMesh.shader_material(WATER, {"wave": 1.0 if _level > -2.0 else 0.7})
	for p: Vector2 in index["spots"]:
		hangouts.append(global_transform * Transform3D(Basis(), Vector3(p.x, SIDEWALK_H, p.y)))
	landmarks = index["landmarks"]
	for lm: Dictionary in landmarks:
		Landmarks.build(self, lm)
	_signs()


func _exit_tree() -> void:
	for b: Block in _blocks:
		for level: int in 2:
			if b.tasks[level] >= 0:
				WorkerThreadPool.wait_for_task_completion(b.tasks[level])
				b.tasks[level] = -1
			if b.built[level] != null:
				b.built[level].free()
		_forget(b)


func bounds() -> Rect2:
	return Rect2(Vector2(position.x, position.z), size)


# --- Lieux ---------------------------------------------------------------------------------------

func _masked(p: Vector2, bit: int) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= size.x or p.y >= size.y:
		return false
	return _mask[int(p.y / 4.0) * _mask_w + int(p.x / 4.0)] & bit != 0


func is_water(p: Vector2) -> bool:
	return _masked(p, 1)


## Emprise d'un monument.
func is_clear(p: Vector2) -> bool:
	return _masked(p, 2)


## Ligne droite praticable (coordonnées locales) : ni eau, ni monument, ni bâtiment.
func path_clear(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / 4.0), 1)
	for t: int in steps + 1:
		if _masked(a.lerp(b, float(t) / steps), 7):
			return false
	return true


func spawn_point() -> Vector3:
	return street_point(profile["spawn"])


## Point le plus proche sur l'axe d'une rue (coordonnées monde).
func street_point(local: Vector2) -> Vector3:
	return street_pose(local).origin


## Rue la plus proche de `local` : point sur l'axe, +z dans le sens de la circulation (coordonnées monde).
func street_pose(local: Vector2) -> Transform3D:
	var hit := _nearest(local, _edge_cells, _edge_points)
	var a := _edge_points[hit]
	var b := _edge_points[hit + 1]
	var p := Geometry2D.get_closest_point_to_segment(local, a, b)
	var d := b - a
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), to_global(Vector3(p.x, 0.0, p.y)))


func street_name(local: Vector2) -> String:
	return String(_names[_edge_meta[_edge_of(_nearest(local, _edge_cells, _edge_points)) * 8 + 3]])


func district(local: Vector2) -> String:
	var best := ""
	var near := 700.0
	for i: int in _districts.size():
		var d := _district_points[i].distance_to(local)
		if d < near:
			near = d
			best = _districts[i]
	return best


## Lanternes des carrés chargés, ou devantures éclairées (shops).
func lamps(shops: bool = false) -> PackedVector3Array:
	var out := PackedVector3Array()
	for b: Block in _blocks:
		if b.nodes[1] != null:
			out.append_array(b.shops if shops else b.lamps)
	return out


# --- Navigation ----------------------------------------------------------------------------------

func _index_roads(index: Dictionary) -> void:
	node_points = index["nodes"]
	_radius = index["radius"]
	_edge_points = index["edge_points"]
	_edge_start = index["edge_start"]
	_edge_meta = index["edge_meta"]
	_names = index["names"]
	for n: int in index["lights"]:
		_lit[n] = true
	_outs.resize(node_points.size())
	for i: int in _edge_start.size() - 1:
		_outs[_edge_meta[i * 8]].append(i * 2)
		if _edge_meta[i * 8 + 2] == 0:
			_outs[_edge_meta[i * 8 + 1]].append(i * 2 + 1)
	_paths = index["paths"]
	_path_start = index["path_start"]
	_hash(_edge_points, _edge_start, _edge_cells)
	_hash(_paths, _path_start, _path_cells)


## Range les segments (indice de leur premier point) par carrés de 50 m.
func _hash(points: PackedVector2Array, starts: PackedInt32Array, cells: Dictionary) -> void:
	for l: int in starts.size() - 1:
		for i: int in range(starts[l], starts[l + 1] - 1):
			var a := points[i]
			var b := points[i + 1]
			var steps := int(a.distance_to(b) / 25.0) + 1
			var last := Vector2i(-1, -1)
			for k: int in steps + 1:
				var c := Vector2i(a.lerp(b, float(k) / steps) / 50.0)
				if c != last:
					last = c
					if not cells.has(c):
						cells[c] = PackedInt32Array()
					cells[c].append(i) # sans « as », qui ferait une copie


## Segment le plus proche de `p` (indice de son premier point).
func _nearest(p: Vector2, cells: Dictionary, points: PackedVector2Array) -> int:
	var c := Vector2i(p.clamp(Vector2.ZERO, size) / 50.0)
	var best := 0
	var near := INF
	for ring: int in 40:
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring or not cells.has(c + Vector2i(x, y)):
					continue
				for i: int in cells[c + Vector2i(x, y)] as PackedInt32Array:
					var d := Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1]).distance_squared_to(p)
					if d < near:
						near = d
						best = i
		if near < pow(ring * 50.0, 2.0):
			break
	return best


func _edge_of(point: int) -> int:
	return _edge_start.bsearch(point, false) - 1


func leg_from(leg: int) -> int:
	return _edge_meta[(leg >> 1) * 8 + (leg & 1)]


func leg_to(leg: int) -> int:
	return _edge_meta[(leg >> 1) * 8 + 1 - (leg & 1)]


func legs_out(node: int) -> PackedInt32Array:
	return _outs[node]


func leg_width(leg: int) -> float:
	return _edge_meta[(leg >> 1) * 8 + 5] * 0.01


func has_traffic_light(node: int) -> bool:
	return _lit.has(node)


## Milieu de la voie de droite, d'un carrefour à l'autre.
func lane(leg: int) -> Curve2D:
	if _lanes.has(leg):
		return _lanes[leg]
	var e := leg >> 1
	var pts := _edge_points.slice(_edge_start[e], _edge_start[e + 1])
	if leg & 1:
		pts.reverse()
	var off := _edge_meta[e * 8 + 6 + (leg & 1)] * 0.01
	var total := 0.0
	for i: int in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var trim := Vector2(minf(_radius[leg_from(leg)], total * 0.3), total - minf(_radius[leg_to(leg)], total * 0.3))
	var curve := Curve2D.new()
	var s := 0.0
	for i: int in pts.size():
		var d := Vector2.ZERO
		if i > 0:
			d += (pts[i] - pts[i - 1]).normalized()
		if i < pts.size() - 1:
			d += (pts[i + 1] - pts[i]).normalized()
		d = d.normalized()
		var step := pts[i].distance_to(pts[i + 1]) if i < pts.size() - 1 else 0.0
		var right := Vector2(-d.y, d.x) * off
		if s >= trim.x and s <= trim.y:
			curve.add_point(pts[i] + right)
		for cut: float in [trim.x, trim.y]:
			if step > 0.0 and cut > s and cut < s + step:
				var f := (pts[i + 1] - pts[i]) / step
				curve.add_point(pts[i] + f * (cut - s) + Vector2(-f.y, f.x) * off)
		s += step
	if curve.point_count < 2: # tronçon minuscule
		curve.clear_points()
		curve.add_point(pts[0])
		curve.add_point(pts[-1])
	_lanes[leg] = curve
	return curve


## Voie la plus proche de `local` dans le sens `forward`.
func nearest_leg(local: Vector2, forward: Vector2 = Vector2.ZERO) -> int:
	var i := _nearest(local, _edge_cells, _edge_points)
	var e := _edge_of(i)
	return e * 2 + (1 if _edge_meta[e * 8 + 2] == 0 and (_edge_points[i + 1] - _edge_points[i]).dot(forward) < 0.0 else 0)


## Tronçon au hasard à moins de `reach` m de `local` (-1 si aucun).
func random_leg(local: Vector2, reach: float) -> int:
	for attempt: int in 8:
		var c := Vector2i((local + Vector2.from_angle(randf() * TAU) * reach * sqrt(randf())) / 50.0)
		if _edge_cells.has(c):
			var e := _edge_of((_edge_cells[c] as PackedInt32Array)[randi() % (_edge_cells[c] as PackedInt32Array).size()])
			return e * 2 + (randi() % 2 if _edge_meta[e * 8 + 2] == 0 else 0)
	return -1


## Itinéraire praticable en voiture (points locaux), sens uniques respectés ; vide s'il n'y en a pas.
func route(from: Vector2, to: Vector2, forward: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	if _routes == null:
		_routes = AStar2D.new()
		_routes.reserve_space(node_points.size())
		for i: int in node_points.size():
			_routes.add_point(i, node_points[i])
		for leg: int in (_edge_start.size() - 1) * 2:
			if leg & 1 == 0 or _edge_meta[(leg >> 1) * 8 + 2] == 0:
				_routes.connect_points(leg_from(leg), leg_to(leg), false)
	var out := PackedVector2Array()
	var ids := _routes.get_id_path(leg_to(nearest_leg(from, forward if forward != Vector2.ZERO else to - from)), leg_from(nearest_leg(to, to - from)))
	for k: int in ids.size() - 1:
		for leg: int in _outs[ids[k]]:
			if leg_to(leg) == ids[k + 1]:
				var line := lane(leg)
				for s: int in int(line.get_baked_length() / 8.0) + 1:
					out.append(line.sample_baked(s * 8.0))
				break
	return out


# --- Trottoirs -----------------------------------------------------------------------------------

func path_count() -> int:
	return _path_start.size() - 1


## Point du trottoir le plus proche : [chemin, indice du point].
func nearest_path(local: Vector2) -> Vector2i:
	var i := _nearest(local, _path_cells, _paths)
	return Vector2i(_path_start.bsearch(i, false) - 1, i)


func path_point(i: int) -> Vector2:
	return _paths[i]


## Point suivant sur le chemin, demi-tour au bout : [indice, sens].
func path_step(path: int, i: int, way: int) -> Vector2i:
	if i + way < _path_start[path] or i + way >= _path_start[path + 1]:
		way = -way
	return Vector2i(clampi(i + way, _path_start[path], _path_start[path + 1] - 1), way)


## Segment de trottoir au hasard à moins de `reach` m (-1 si aucun).
func random_path_point(local: Vector2, reach: float) -> int:
	for attempt: int in 6:
		var c := Vector2i((local + Vector2.from_angle(randf() * TAU) * reach * sqrt(randf())) / 50.0)
		if _path_cells.has(c):
			var l: PackedInt32Array = _path_cells[c]
			return l[randi() % l.size()]
	return -1


# --- Chargement autour de la caméra --------------------------------------------------------------

func _process(delta: float) -> void:
	var added := 0
	var busy := 0
	for b: Block in _blocks:
		for level: int in 2:
			if b.tasks[level] < 0:
				continue
			if added < 2 and WorkerThreadPool.is_task_completed(b.tasks[level]):
				_attach(b, level)
				added += 1
			else:
				busy += 1
	_timer -= delta
	if _timer > 0.0 and added == 0:
		return
	_timer = 0.2
	var world := get_parent() as World
	var here := Vector2(position.x, position.z)
	var eyes: Array[Vector2] = []
	var feet: Array[Vector2] = []
	for e: Vector3 in world.eyes():
		if bounds().grow(VIEW + 200.0).has_point(Vector2(e.x, e.z)):
			eyes.append(Vector2(e.x, e.z) - here)
	for n: Node in get_tree().get_nodes_in_group(&"needs_ground"): # joueur, fuyard, voiture de mission : il leur faut un sol
		var at := Vector2((n as Node3D).global_position.x, (n as Node3D).global_position.z)
		if bounds().grow(CLOSE).has_point(at):
			feet.append(at - here)
	if eyes.is_empty() and feet.is_empty():
		for b: Block in _blocks:
			_drop(b, 0)
			_drop(b, 1)
		return
	var best: Array = [[INF, null, 0]] # les plus pressés d'abord ; les collisions passent avant le lointain
	for b: Block in _blocks:
		var d := INF
		for e: Vector2 in eyes:
			d = minf(d, _gap(b.rect, e))
		var close := d
		for f: Vector2 in feet:
			close = minf(close, _gap(b.rect, f) + 200.0)
		if d < VIEW and b.nodes[0] == null and b.tasks[0] < 0:
			best.append([d + 60.0, b, 0])
		elif d > VIEW + 200.0:
			_drop(b, 0)
		if close < CLOSE and b.nodes[1] == null and b.tasks[1] < 0:
			best.append([close, b, 1])
		elif close > CLOSE + 100.0:
			_drop(b, 1)
	if busy < MAX_TASKS and best.size() > 1:
		best.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		for k: int in mini(MAX_TASKS - busy, best.size() - 1):
			var b: Block = best[k][1]
			var level: int = best[k][2]
			b.tasks[level] = WorkerThreadPool.add_task(_build.bind(b, level))


static func _gap(r: Rect2, p: Vector2) -> float:
	return p.distance_to(p.clamp(r.position, r.end))


## Charge tout de suite (moins d'une seconde) le sol sous un point, ou avec `view` tout ce qu'on en voit.
func load_now(at: Vector3, view: bool = false) -> void:
	var p := Vector2(at.x - position.x, at.z - position.z)
	for b: Block in _blocks:
		for level: int in 2:
			var reach := (CLOSE if level == 1 else VIEW) if view else (60.0 if level == 1 else -1.0)
			if b.nodes[level] == null and _gap(b.rect, p) < reach:
				if b.tasks[level] < 0:
					_build(b, level)
				_attach(b, level)


## Le sol est-il chargé sous ce point ? Sans lui, piétons et voitures attendent sur place.
func is_solid(at: Vector3) -> bool:
	var p := Vector2(at.x - position.x, at.z - position.z)
	var b: Block = _grid.get(Vector2i((p / CHUNK).floor()))
	return b == null or b.nodes[1] != null


func _attach(b: Block, level: int) -> void:
	if b.tasks[level] >= 0:
		WorkerThreadPool.wait_for_task_completion(b.tasks[level])
		b.tasks[level] = -1
	b.nodes[level] = b.built[level]
	b.built[level] = null
	add_child(b.nodes[level])
	if level == 1:
		for p: Piece in b.pieces:
			var k := Vector2i((Vector2(p.xf.origin.x, p.xf.origin.z) / PIECE_CELL).floor())
			if not _pieces.has(k):
				_pieces[k] = []
			(_pieces[k] as Array).append(p)


func _drop(b: Block, level: int) -> void:
	if b.nodes[level] != null:
		if level == 1:
			for p: Piece in b.pieces:
				_pieces.erase(Vector2i((Vector2(p.xf.origin.x, p.xf.origin.z) / PIECE_CELL).floor()))
			_forget(b)
		b.nodes[level].queue_free()
		b.nodes[level] = null


## Pièces et carré se tiennent l'un l'autre : sans cela, rien ne serait jamais libéré.
func _forget(b: Block) -> void:
	b.pieces = []
	b.meshes = {}
	b.faces = PackedVector3Array()


func _build(b: Block, level: int) -> void:
	var f := FileAccess.open(_file, FileAccess.READ)
	f.seek(_data_start + b.offset)
	var data: Dictionary = bytes_to_var(f.get_buffer(b.bytes).decompress(b.plain, FileAccess.COMPRESSION_DEFLATE))
	var root := Node3D.new()
	if level == 0:
		_build_view(root, data)
	else:
		_build_close(root, data, b)
	b.built[level] = root


# --- Vue : murs, toits, sols, eau ----------------------------------------------------------------

func _surface(root: Node3D, arrays: Array, mat: Material, shadow: int, flags: int = 0) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var mi := ProcMesh.part(root, mesh, Vector3.ZERO, mat)
	mi.cast_shadow = shadow


func _build_view(root: Node3D, data: Dictionary) -> void:
	var w: PackedFloat32Array = data["walls"]
	var count := w.size() / 10
	if count > 0:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var tint := PackedColorArray()
		var custom := PackedFloat32Array()
		var idx := PackedInt32Array()
		for i: int in count:
			var o := i * 10
			var a := Vector2(w[o], w[o + 1])
			var b := Vector2(w[o + 2], w[o + 3])
			var y0 := w[o + 4]
			var y1 := w[o + 5]
			var length := a.distance_to(b)
			var out := Vector3(b.y - a.y, 0.0, a.x - b.x) / length
			v.append_array([Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), Vector3(a.x, y0, a.y)])
			n.append_array([out, out, out, out])
			var top := y1 - SIDEWALK_H
			var foot := y0 - SIDEWALK_H
			uv.append_array([Vector2(0.0, foot), Vector2(0.0, top), Vector2(length, top), Vector2(length, foot)])
			var dim := Vector2(length, top)
			uv2.append_array([dim, dim, dim, dim])
			var c := _wall_color(int(w[o + 8]))
			c.a = w[o + 9]
			tint.append_array([c, c, c, c])
			var code := int(w[o + 6])
			for k: int in 4:
				custom.append_array([float(code >> 4), float(code & 15), w[o + 7], 0.0])
			var q := i * 4
			idx.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = tint
		arrays[Mesh.ARRAY_CUSTOM0] = custom
		arrays[Mesh.ARRAY_INDEX] = idx
		_surface(root, arrays, _wall_mat, SHADOWS, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var ground: Dictionary = data["ground"]
	var solid := _Soup.new()
	for kind: String in ground:
		if GROUNDS.has(kind):
			var look: Array = _pavement if kind == "trottoir" else GROUNDS[kind]
			solid.add(ground[kind], _packed(look[1], int(look[0])))
	_soup(root, solid, _ground_mat, NO_SHADOW)
	var roofs: Dictionary = data["roofs"]
	var top := _Soup.new()
	for kind: String in roofs:
		top.add(roofs[kind], _packed(ROOFS[kind][1], int(ROOFS[kind][0])))
	_soup(root, top, _ground_mat, SHADOWS)
	var road := _Soup.new()
	if ground.has("route"):
		road.add(ground["route"], Color(0.0, 0.0, 0.0))
	if ground.has("marquage"):
		road.add(ground["marquage"], Color(1.0, 0.0, 0.0))
	_soup(root, road, _road_mat, NO_SHADOW)
	if ground.has("eau"):
		var water := _Soup.new()
		water.add(ground["eau"], Color.WHITE)
		_soup(root, water, _water_mats[_level], NO_SHADOW)


static func _wall_color(code: int) -> Color:
	return Color((code & 255) / 125.0, ((code >> 8) & 255) / 125.0, (code >> 16) / 125.0)


static func _packed(c: Color, layer: int) -> Color:
	return Color(c.r / 1.25, c.g / 1.25, c.b / 1.25, layer / 255.0)


## Triangles de plusieurs natures réunis dans un seul maillage, distingués par la couleur des sommets.
class _Soup extends RefCounted:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func add(part: Array, color: Color) -> void:
		var base := v.size()
		v.append_array(part[0] as PackedVector3Array)
		var tint := PackedColorArray()
		tint.resize((part[0] as PackedVector3Array).size())
		tint.fill(color)
		c.append_array(tint)
		if base == 0:
			i = part[1]
			return
		for k: int in part[1] as PackedInt32Array:
			i.append(base + k)


func _soup(root: Node3D, s: _Soup, mat: Material, shadow: int) -> void:
	if s.i.is_empty():
		return
	var up := PackedVector3Array()
	up.resize(s.v.size())
	up.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.v
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_COLOR] = s.c
	arrays[Mesh.ARRAY_INDEX] = s.i
	_surface(root, arrays, mat, shadow)


# --- Près : collisions, mobilier, détails --------------------------------------------------------

## Instances en attente, par lot puis par cellule ; écrites d'un bloc dans le tampon des MultiMesh.
class _Out extends RefCounted:
	var shops := PackedVector3Array()
	var lots: Dictionary = {}
	var rows: Array = [] # instances de la pièce en cours
	var rng := RandomNumberGenerator.new()

	func put(key: String, xf: Transform3D, custom: Color = Color(0.0, 0.0, 0.0, -1.0)) -> void:
		var cell: float = CityGenerator._lots[key]["cell"]
		var k := Vector2i(int(xf.origin.x / cell), int(xf.origin.z / cell))
		if not lots.has(key):
			lots[key] = {}
		var cells: Dictionary = lots[key]
		if not cells.has(k):
			cells[k] = PackedVector4Array()
		var b := xf.basis
		var o := xf.origin
		cells[k].append(Vector4(b.x.x, b.y.x, b.z.x, o.x)) # en place : une variable typée ferait une copie à chaque ajout
		cells[k].append(Vector4(b.x.y, b.y.y, b.z.y, o.y))
		cells[k].append(Vector4(b.x.z, b.y.z, b.z.z, o.z))
		if custom.a >= 0.0:
			cells[k].append(Vector4(custom.r, custom.g, custom.b, custom.a))
		rows.append([key, k, cells[k].size() / (4 if custom.a >= 0.0 else 3) - 1])


func _build_close(root: Node3D, data: Dictionary, b: Block) -> void:
	var body := StaticBody3D.new()
	root.add_child(body)
	b.body = body
	b.pieces = []
	b.meshes = {}
	var faces := PackedVector3Array()
	var ground: Dictionary = data["ground"]
	for kind: String in ground:
		if kind != "marquage" and kind != "eau":
			var v: PackedVector3Array = ground[kind][0]
			for i: int in ground[kind][1] as PackedInt32Array:
				faces.append(v[i])
	var out := _Out.new()
	out.rng.seed = b.offset
	var w: PackedFloat32Array = data["walls"]
	for i: int in w.size() / 10:
		var o := i * 10
		var p := Vector3(w[o], w[o + 4], w[o + 1])
		var q := Vector3(w[o + 2], w[o + 4], w[o + 3])
		if p.y < 4.0:
			var up := Vector3.UP * (w[o + 5] - w[o + 4])
			faces.append_array([q, q + up, p + up, q, p + up, p])
		if int(w[o + 7]) & 1 == 0:
			_details(out, w, o)
	b.faces = faces
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		ProcMesh.add_shape(body, shape, Transform3D.IDENTITY)
	b.lamps = PackedVector3Array()
	b.shops = PackedVector3Array()
	for p: Vector3 in out.shops:
		b.shops.append(to_global_fast(p))
	var props: Dictionary = data["props"]
	for kind: String in props:
		_furniture(out, body, kind, props[kind], b)
	for key: String in out.lots:
		var lot: Dictionary = _lots[key]
		var cell: float = lot["cell"]
		for c: Vector2i in out.lots[key]:
			var rows: PackedVector4Array = out.lots[key][c]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = lot["custom"]
			mm.mesh = lot["mesh"]
			mm.instance_count = rows.size() / (4 if lot["custom"] else 3)
			mm.buffer = rows.to_byte_array().to_float32_array()
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = lot["mat"]
			mmi.cast_shadow = lot["shadow"]
			mmi.custom_aabb = AABB(Vector3(c.x * cell - 3.0, 0.0, c.y * cell - 3.0), Vector3(cell + 6.0, 45.0, cell + 6.0))
			mmi.visibility_range_begin = lot["near"]
			mmi.visibility_range_end = lot["far"]
			root.add_child(mmi)
			b.meshes[[key, c]] = mm
	for p: Piece in b.pieces:
		if p.broken():
			_hide(p)


func _furniture(out: _Out, body: StaticBody3D, kind: String, list: PackedFloat32Array, b: Block) -> void:
	for i: int in range(0, list.size(), 5):
		var p := Vector3(list[i], list[i + 1], list[i + 2])
		var turn := Basis(Vector3.UP, list[i + 3])
		var scale := list[i + 4]
		var xf := Transform3D(turn, p)
		out.rows = []
		match kind:
			"voiture":
				_parked_car(out, body, xf, b)
				continue
			"arbre":
				var id: String = "arbre_a" if out.rng.randf() < 0.5 else "arbre_b"
				xf = Transform3D(turn.scaled(Vector3.ONE * scale), p)
				for part: String in ["_bois", "_tronc", "_feuilles", "_ombre", "_loin"]:
					out.put(id + part, xf)
			"feu":
				out.put("feu", xf)
				for color: int in 3: # 0 vert (bas), 1 orange, 2 rouge (haut)
					out.put("feu_%d_%d" % [int(scale), color], xf)
			"lampadaire":
				out.put("lampadaire", xf)
				if not b.broken.has(b.pieces.size()):
					b.lamps.append(to_global_fast(p + turn.z + Vector3.UP * 5.2))
			"haie", "muret", "grillage":
				out.put(kind, xf)
			"but":
				out.put("but", xf)
			"souche":
				out.put("souche", Transform3D(turn.scaled(Vector3(1.0, 0.62, 1.0)), p))
			"souche_mur": # enduit clair
				out.put(kind, xf, Color(90 + 86 * 256 + 78 * 65536, 2 * 16 + 1, out.rng.randf(), 0.0))
			"scooter":
				out.put(kind, Transform3D(turn * Basis(Vector3.UP, PI * 0.5), p))
			"horodateur", "armoire", "boite_lettres", "poubelle":
				out.put(kind, Transform3D(turn * Basis(Vector3.UP, PI), p))
			"potelet":
				for k: int in 3:
					out.put(kind, xf * Transform3D(Basis(), Vector3(k * 1.4 - 1.4, 0.0, 0.1)))
			_:
				out.put(kind, xf)
		if SOLID.has(kind):
			_piece(b, out, kind, SOLID[kind], xf, body)
		elif FLIMSY.has(kind):
			_piece(b, out, kind, FLIMSY[kind], xf, null)


## Enregistre une pièce de mobilier et, si `body` est donné, sa boîte de collision (sauf si elle a déjà été arrachée).
func _piece(b: Block, out: _Out, kind: String, box: Array, xf: Transform3D, body: StaticBody3D) -> Piece:
	var p := Piece.new()
	p.kind = kind
	p.block = b
	p.id = b.pieces.size()
	p.size = box[0]
	var at := xf.orthonormalized().translated_local(Vector3(0.0, float(box[1]), 0.0))
	p.xf = Transform3D(at.basis, to_global_fast(at.origin))
	p.rows = out.rows
	b.pieces.append(p)
	if body != null and not p.broken():
		p.shape = ProcMesh.add_shape(body, ProcMesh.box_shape(p.size), at)
	return p


# --- Destruction ---------------------------------------------------------------------------------

## Pièces encore debout à moins de `radius` d'un point du monde.
func pieces_near(at: Vector3, radius: float) -> Array[Piece]:
	var found: Array[Piece] = []
	var p := Vector2(at.x, at.z)
	var lo := Vector2i(((p - Vector2.ONE * radius) / PIECE_CELL).floor())
	var hi := Vector2i(((p + Vector2.ONE * radius) / PIECE_CELL).floor())
	for x: int in range(lo.x, hi.x + 1):
		for y: int in range(lo.y, hi.y + 1):
			for piece: Piece in _pieces.get(Vector2i(x, y), []):
				if not piece.broken() and piece.xf.origin.distance_squared_to(at) < radius * radius:
					found.append(piece)
	return found


## Sols, murs et mobilier des carrés chargés qui touchent `area` (monde), pour Nav.
func blocks_in(area: Rect2) -> Array[Block]:
	area.position -= Vector2(position.x, position.z)
	return _blocks.filter(func(b: Block) -> bool: return b.nodes[1] != null and b.rect.intersects(area))


func _hide(p: Piece) -> void:
	for r: Array in p.rows:
		(p.block.meshes[[r[0], r[1]]] as MultiMesh).set_instance_transform(r[2], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Arrache une pièce, qui part à la vitesse `push`. Une voiture garée devient une vraie voiture.
func smash(p: Piece, push: Vector3) -> RigidBody3D:
	p.block.broken[p.id] = true
	if p.shape >= 0:
		p.block.body.shape_owner_set_disabled(p.shape, true)
	var rb: RigidBody3D
	if p.kind == "voiture":
		var car := Vehicle.new()
		car.kind = p.car
		car.paint = p.paint
		car.add_to_group(&"woken")
		get_parent().get_parent().add_child(car)
		car.global_transform = p.xf.translated_local(Vector3(0.0, -p.size.y * 0.5 - 0.2, 0.0))
		rb = car
	else:
		rb = RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 2 | 8
		rb.mass = LOOSE[p.kind]
		rb.add_to_group(&"debris")
		var inv := p.xf.affine_inverse() * global_transform
		for r: Array in p.rows:
			if String(r[0]).begins_with("feu_"):
				continue # lanternes éteintes
			var lot: Dictionary = _lots[r[0]]
			var mi := ProcMesh.part(rb, lot["mesh"], Vector3.ZERO, lot["mat"])
			mi.transform = inv * (p.block.meshes[[r[0], r[1]]] as MultiMesh).get_instance_transform(r[2])
		ProcMesh.add_shape(rb, ProcMesh.box_shape(p.size.max(Vector3.ONE * 0.12)), Transform3D.IDENTITY)
		get_parent().add_child(rb)
		rb.global_transform = p.xf
		var axis := Vector3.UP.cross(push)
		rb.angular_velocity = axis.limit_length(5.0) + Vector3.UP * randf_range(-2.0, 2.0)
		var old := get_tree().get_nodes_in_group(&"debris")
		if old.size() > MAX_DEBRIS:
			old[0].queue_free()
		if p.kind == "lampadaire":
			for i: int in p.block.lamps.size():
				if p.block.lamps[i].distance_to(p.xf.origin) < 3.5:
					p.block.lamps.remove_at(i)
					break
	rb.linear_velocity = push
	_hide(p)
	return rb


func to_global_fast(p: Vector3) -> Vector3:
	return p + Vector3(profile["origin"].x, 0.0, profile["origin"].y) # utilisable hors du fil principal


func _parked_car(out: _Out, body: StaticBody3D, xf: Transform3D, b: Block) -> void:
	var kind: StringName = Traffic.KIND_MIX[out.rng.randi() % Traffic.KIND_MIX.size()]
	var spec: Dictionary = Vehicle.KINDS[kind]
	var paint: Color = Traffic.PAINTS[out.rng.randi() % Traffic.PAINTS.size()]
	paint.a = out.rng.randf_range(0.3, 1.0) # saleté
	for part: String in ["caisse", "details", "habitacle", "ombre", "loin"]:
		out.put("%s_%s" % [kind, part], xf, paint)
	var axles: Vector2 = spec["axles"]
	for w: int in 4:
		var side := 1.0 if w % 2 == 0 else -1.0
		out.put("%s_roue" % kind, xf * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(float(spec["track"]) * side, float(spec["r"]), axles.x if w < 2 else axles.y)))
	var box: Vector3 = spec["size"]
	var p := _piece(b, out, "voiture", [box, 0.25 + box.y * 0.5], xf, body)
	p.car = kind
	p.paint = Color(paint, 1.0)


## Façades en vrais modèles : fenêtres posées dans les trous de murs.gdshader (mêmes travées), portes, devantures, corniches, balcons.
func _details(out: _Out, w: PackedFloat32Array, o: int) -> void:
	var a := Vector2(w[o], w[o + 1])
	var b := Vector2(w[o + 2], w[o + 3])
	var width := a.distance_to(b)
	var style := int(w[o + 6]) >> 4
	var flags := int(w[o + 7])
	var on_street := flags & 4 != 0
	var st: Dictionary = STYLES[style]
	var id: String = st["id"]
	var old := style <= 2
	if width < 1.0 or id == "hall" or ((old or id == "recent") and not on_street):
		return
	var f := _Face.new()
	f.out = out
	f.look = Color(w[o + 8], w[o + 6], w[o + 9], 0.0)
	f.width = width
	f.height = w[o + 5] - SIDEWALK_H
	var normal := Vector3(b.y - a.y, 0.0, a.x - b.x) / width
	f.base = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), Vector3((a.x + b.x) * 0.5, SIDEWALK_H, (a.y + b.y) * 0.5)) # +z sort de la façade
	f.gh = st["ground"]
	f.fh = st["floor"]
	f.bays = maxi(int(width / float(st["bay"])), 1)
	f.bw = width / f.bays
	f.floors = int((f.height - f.gh) / f.fh)
	f.pick = fposmod(w[o + 9] * 7.31, 1.0) # tous les pans d'un même immeuble se ressemblent
	if id == "bureaux":
		for bay: int in f.bays:
			for level: int in mini(f.floors, 12): # au-delà, trop haut pour être distingué
				f.put("meneau", bay * f.bw - width * 0.5, f.gh + level * f.fh)
		f.line("acrotere", f.height)
		return
	if f.bw < float(st["w"]) + 0.35: # pan trop étroit pour une fenêtre
		if old:
			f.line(REGIONS[REGION_OF.get(String(profile["id"]), String(profile["id"]))]["cornice"] if id != "haussmann" else "corniche_h", f.height)
		return
	f.sill = st["sill"]
	match id:
		"pavillon":
			_house(f, on_street)
		"monument":
			for bay: int in f.bays:
				for level: int in range(-1, f.floors):
					f.window("fen_m", bay, level, st["sill0"])
			f.line("corniche_s", f.height)
		"cite", "recent":
			_modern(f, id == "cite", on_street, flags & 2 != 0)
		_:
			_old_street(f, st, flags & 2 != 0)


## Pan de mur en cours d'habillage. look : couleur, style et matière, graine de l'immeuble, comme dans piece.gdshader.
class _Face extends RefCounted:
	var out: _Out
	var base: Transform3D
	var look: Color
	var width: float
	var height: float
	var gh: float
	var fh: float
	var bays: int
	var bw: float
	var floors: int
	var pick: float
	var sill: float

	func put(key: String, x: float, y: float, z: float = 0.0, scale: Vector3 = Vector3.ONE, cell: float = 0.0) -> void:
		out.put(key, base * Transform3D(Basis.from_scale(scale), Vector3(x, y, z)), Color(look.r, look.g, look.b, cell))

	## Lumière de vitrine sur le trottoir : un point tous les 7 m environ.
	func glow() -> void:
		var n := maxi(roundi(width / 7.0), 1)
		for k: int in n:
			out.shops.append(base * Vector3(((k + 0.5) / n - 0.5) * width, 2.3, 1.3))

	func x_of(bay: int) -> float:
		return (bay + 0.5) * bw - width * 0.5

	func foot(level: int, sill0: float) -> float:
		return sill0 if level < 0 else gh + level * fh + sill

	## level = -1 : rez-de-chaussée.
	func window(key: String, bay: int, level: int, sill0: float = 0.0) -> void:
		put(key, x_of(bay), foot(level, sill0), 0.0, Vector3.ONE, bay + (level + 1) * 1024.0)

	## Pièce d'un mètre répétée sur toute la longueur, de from à width.
	func line(key: String, y: float, from: float = 0.0) -> void:
		var n := maxi(roundi(width - from), 1)
		var step := (width - from) / n
		for k: int in n:
			var ids: Array[String] = [key]
			if key in ["corniche_h", "corniche_s", "genoise", "avant_toit"]:
				ids.append_array(["corniche_loin", "corniche_ombre"])
			elif key == "balcon_h":
				ids.append_array(["balcon_loin", "balcon_ombre"])
			for id: String in ids:
				put(id, from + (k + 0.5) * step - width * 0.5, y, 0.0, Vector3(step, 1.0, 1.0))


func _house(f: _Face, on_street: bool) -> void:
	var shutters: String = "volet_bois" if f.pick < 0.5 else "pers_ouv_p"
	for bay: int in f.bays:
		if on_street and f.width > 5.0 and bay == f.bays / 2:
			f.out.put("porte_pav", f.base * Transform3D(Basis.from_scale(Vector3(1.2, 1.0, 1.0)), Vector3(f.x_of(bay), 0.05, 0.03)))
			if f.floors > 1:
				f.window("fen_p", bay, 1)
			continue
		for level: int in f.floors:
			f.window("fen_p", bay, level)
			if f.pick < 0.8 and f.bw > 2.7:
				f.window(shutters if f.out.rng.randf() > 0.12 else "pers_fer_p", bay, level)
			if f.out.rng.randf() < 0.1:
				f.window("jardiniere", bay, level)
	f.line("rive", f.height)
	f.put("descente", f.width * 0.5 - 0.15, 0.0, 0.0, Vector3(1.0, f.height / 3.0, 1.0))


## Cités et immeubles récents : colonnes de balcons, volets roulants, paraboles et linge au hasard, halls en pied d'immeuble.
func _modern(f: _Face, cite: bool, on_street: bool, shop: bool) -> void:
	var pane := "fen_c" if cite else "fen_r"
	var low := 0 if cite else -1
	var entries: Array[int] = [] # travées occupées par un hall
	if on_street and f.width > 12.0 and f.height >= 8.0 and not shop:
		var halls := maxi(int(f.width / 24.0), 1)
		for k: int in halls:
			entries.append(int((k + 0.5) / halls * f.bays))
			f.out.put("hall", f.base * Transform3D(Basis(), Vector3(f.x_of(entries[-1]), 0.0, 0.0)))
	for bay: int in f.bays:
		for level: int in range(low, f.floors):
			if level == low and bay in entries:
				continue
			if level < 0 and shop:
				_shop_bay(f, bay, bay % 3 == 1)
				continue
			f.window(pane, bay, level, 0.9)
			if cite and f.out.rng.randf() < 0.4: # volet roulant plus ou moins baissé
				f.put("volet_roulant", f.x_of(bay), f.foot(level, 0.0) + 1.18, 0.0, Vector3(1.0, [0.3, 0.55, 1.17][f.out.rng.randi() % 3], 1.0))
	if shop:
		f.line("enseigne", f.gh - 0.95)
		f.glow()
	f.line("acrotere", f.height)
	if f.width < 9.0 or f.height < 8.0:
		return
	var accent := "loggia_garde_%d" % (int(f.pick * 97.0) % ACCENTS.size())
	var skip := 1 + int(f.pick * 13.0) % 3
	for bay: int in f.bays:
		if bay % (skip + 1) == skip:
			continue
		for level: int in range(1, f.floors):
			var xf := f.base * Transform3D(Basis(), Vector3(f.x_of(bay), f.gh + level * f.fh - 0.1, 0.0))
			var wide := xf * Transform3D(Basis.from_scale(Vector3(f.bw / 3.0, 1.0, 1.0)), Vector3.ZERO)
			f.out.put("loggia_dalle", wide)
			f.out.put(accent, wide)
			var roll := f.out.rng.randf()
			if cite and roll < 0.13:
				f.out.put("parabole", xf * Transform3D(Basis(Vector3.UP, f.out.rng.randf_range(-0.5, 0.5)), Vector3(0.8, 0.95, 1.25)))
			elif cite and roll < 0.22:
				f.out.put("linge", xf * Transform3D(Basis(), Vector3(0.0, 0.35, 1.36)))


func _shop_bay(f: _Face, bay: int, door: bool) -> void:
	var kind := ("dev_a" if f.gh > 3.5 and f.pick < 0.7 else "dev_b") + ("_porte" if door else "")
	f.put(kind, f.x_of(bay), 0.0, 0.0, Vector3(f.bw / 2.4, (f.gh - SHOP_TOP) / 2.85, 1.0), bay)


func _old_street(f: _Face, st: Dictionary, shop: bool) -> void:
	var haussmann: bool = st["id"] == "haussmann"
	var region: Dictionary = REGIONS[REGION_OF.get(String(profile["id"]), String(profile["id"]))]
	var brick := int(f.look.g) & 15 == 2
	var size := "f" if st["id"] == "faubourg" else "a"
	var shutters: bool = not haussmann and f.pick < float(region["shutters"]) and f.bw > float(st["w"]) * 1.9
	var has_door := f.width > 4.0
	if has_door:
		f.put("porte_h" if haussmann else "porte_a", f.x_of(0), 0.0)
	for bay: int in f.bays:
		if bay == 0 and has_door:
			continue
		if shop:
			_shop_bay(f, bay, bay % 3 == 1)
			continue
		f.window("fen_h4" if haussmann else ("fen_f1" if size == "f" else "fen_a3"), bay, -1, st["sill0"])
		f.window("barreaux", bay, -1, st["sill0"])
	if shop:
		f.line("enseigne", f.gh - SHOP_TOP, f.bw if has_door else 0.0)
		f.glow()
		if f.width > 5.0 and f.out.rng.randf() < 0.45:
			f.out.put("store_%d" % (int(f.pick * 97.0) % AWNINGS.size()), f.base * Transform3D(Basis.from_scale(Vector3(f.width - f.bw - 0.3, 1.0, 1.0)), Vector3(f.bw * 0.5, f.gh - 0.95, 0.02)))
		if f.width > 9.0 and f.out.rng.randf() < 0.3: # terrasse de café contre la devanture
			for k: int in int((f.width - f.bw - 2.0) / 2.1):
				f.out.put("terrasse", f.base * Transform3D(Basis(Vector3.UP, f.out.rng.randf_range(-0.15, 0.15)), Vector3(f.bw - f.width * 0.5 + 1.4 + k * 2.1, 0.0, 0.55)))
	else:
		f.line("soubassement", 0.0, f.bw if has_door else 0.0)
	for level: int in f.floors:
		var gallery := haussmann and (level == 1 or level == f.floors - 1) and f.floors > 3 # balcons filants du deuxième et du dernier étage
		if gallery:
			f.line("balcon_h", f.gh + level * f.fh + 0.02)
			for bay: int in f.bays + 1:
				f.put("console_h", clampf(bay * f.bw - f.width * 0.5, 0.2 - f.width * 0.5, f.width * 0.5 - 0.2), f.gh + level * f.fh)
		var pane: String = region["noble"] if level == 0 and f.pick < 0.6 else region["window"]
		if haussmann:
			pane = "fen_h4" if gallery else (("fen_h3" if f.pick < 0.4 else "fen_h2") if level < 2 else "fen_h1")
		elif size == "f":
			pane = "fen_f2" if brick else "fen_f1"
		for bay: int in f.bays:
			f.window(pane, bay, level)
			var roll := f.out.rng.randf()
			if shutters:
				f.window(("pers_fer_" if roll < 0.14 else ("pers_mi_" if roll < 0.3 else "pers_ouv_")) + size, bay, level)
			if roll > 0.93:
				f.window("jardiniere", bay, level)
	f.line("bandeau_h", f.gh)
	f.line("corniche_h" if haussmann else region["cornice"], f.height)
	if region["quoins"] and not haussmann and f.width > 5.0:
		for level: int in f.floors:
			for side: float in [-1.0, 1.0]:
				f.put("harpe", side * (f.width * 0.5 - 0.3), f.gh + level * f.fh + 0.15, 0.0, Vector3(-side, f.fh / 3.1, 1.0))
	if f.pick > 0.35:
		f.put("descente", f.width * 0.5 - 0.12, 0.0, 0.04, Vector3(1.0, (f.height - 0.4) / 3.0, 1.0))
	if region["dormer"] != "" and (haussmann or region["dormer"] == "lucarne_pierre") and f.width > 4.5: # lucarnes du comble
		var count := maxi(int(f.width / (2.9 if haussmann else 4.2)), 1)
		for k: int in count:
			var stone: bool = region["dormer"] == "lucarne_pierre"
			for id: String in [region["dormer"], region["dormer"] + "_loin"]:
				f.put(id, ((k + 0.5) / count - 0.5) * f.width, f.height + (0.12 if stone else 0.25), 0.0 if stone else -0.4, Vector3.ONE, k)


# --- Matériaux et lots partagés ------------------------------------------------------------------

## Créés une fois sur le fil principal : les fils de chargement ne font que les lire.
static func prepare(signals: Array[Material]) -> void:
	if not _lots.is_empty():
		_set_signals(signals)
		return
	_wall_mat = ProcMesh.shader_material("res://src/world/shaders/murs.gdshader", {"walls_c": load(Assets.TEX + "murs_c.png"), "walls_n": load(Assets.TEX + "murs_n.png"), "signs": Assets.tex("enseignes_c")})
	_ground_mat = ProcMesh.shader_material("res://src/world/shaders/sols.gdshader", {"ground_c": load(Assets.TEX + "sols_c.png"), "ground_n": load(Assets.TEX + "sols_n.png")})
	_road_mat = road_material()
	var piece := ProcMesh.shader_material("res://src/world/shaders/piece.gdshader", {"walls_c": load(Assets.TEX + "murs_c.png"), "walls_n": load(Assets.TEX + "murs_n.png"), "signs": Assets.tex("enseignes_c")})
	for id: String in ["fen_h1", "fen_h2", "fen_h3", "fen_h4", "fen_a1", "fen_a2", "fen_a3", "fen_a4", "fen_a5", "fen_f1", "fen_f2", "fen_c", "fen_r", "fen_p", "fen_m", "barreaux", "jardiniere", "volet_bois", "volet_roulant",
			"pers_ouv_a", "pers_mi_a", "pers_fer_a", "pers_ouv_f", "pers_mi_f", "pers_fer_f", "pers_ouv_p", "pers_fer_p", "porte_h", "porte_a", "dev_a", "dev_a_porte", "dev_b", "dev_b_porte", "enseigne", "soubassement",
			"bandeau_h", "console_h", "harpe", "descente", "meneau", "rive"]:
		_add_lot(id, Assets.mesh(KIT, id), 60.0, NO_SHADOW, 0.0, piece, true)
	for id: String in ["corniche_h", "corniche_s", "genoise", "avant_toit", "balcon_h"]: # détail puis silhouette, relayés cellule par cellule
		_add_lot(id, Assets.mesh(KIT, id), 40.0, NO_SHADOW, 0.0, piece, true, 100.0)
	for id: String in ["corniche", "balcon"]: # l'ombre portée se contente de la version simple
		_add_lot(id + "_loin", Assets.mesh(KIT, id + "_loin"), 180.0, NO_SHADOW, 40.0, piece, true, 100.0)
		_add_lot(id + "_ombre", Assets.mesh(KIT, id + "_loin"), 40.0, SHADOW_ONLY, 0.0, piece, true, 100.0)
	for id: String in ["lucarne_zinc", "lucarne_pierre"]:
		_add_lot(id, Assets.mesh(KIT, id), 50.0, NO_SHADOW, 0.0, piece, true, 100.0)
		_add_lot(id + "_loin", Assets.mesh(KIT, id + "_loin"), 220.0, NO_SHADOW, 50.0, piece, true, 100.0)
	for id: String in ["acrotere", "souche_mur"]:
		_add_lot(id, Assets.mesh(KIT, id), 160.0, SHADOWS if id == "souche_mur" else NO_SHADOW, 0.0, piece, true)
	for id: String in ["terrasse", "porte_pav", "potelet", "horodateur", "boite_lettres"]:
		_lot(id, id, 95.0, NO_SHADOW)
	for id: String in ["poubelle", "banc", "armoire", "scooter"]:
		_lot(id, id, 95.0, SHADOWS)
	for id: String in ["lampadaire", "abribus", "hall", "parabole", "linge", "morris"]:
		_lot(id, id, 200.0, SHADOWS if id != "linge" else NO_SHADOW)
	for id: String in ["feu", "but", "souche", "clim", "antenne", "kiosque", "metro"]:
		_lot(id, id, 280.0, NO_SHADOW if id in ["souche", "clim", "antenne"] else SHADOWS) # sur les toits, l'ombre ne se voit pas
	_lot("haie", "haie", 95.0, SHADOWS)
	_lot("loggia_dalle", "loggia_dalle", 280.0, SHADOWS, 0.0, Assets.surface("beton", 4.0, Color(1.02, 1.0, 0.96)))
	for i: int in ACCENTS.size():
		_lot("loggia_garde_%d" % i, "loggia_garde", 280.0, NO_SHADOW, 0.0, ProcMesh.material(ACCENTS[i], 0.75))
	for i: int in AWNINGS.size():
		var cloth := ProcMesh.material(AWNINGS[i], 0.9)
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lot("store_%d" % i, "store", 200.0, SHADOWS, 0.0, cloth)
	for id: String in ["arbre_a", "arbre_b"]:
		_lot(id + "_bois", id + "_bois", 60.0, SHADOWS)
		_lot(id + "_feuilles", id + "_feuilles", 60.0, NO_SHADOW)
		_lot(id + "_ombre", id + "_loin_feuilles", 60.0, SHADOW_ONLY)
		_lot(id + "_tronc", id + "_loin_bois", 400.0, SHADOWS, 60.0)
		_lot(id + "_loin", id + "_loin_feuilles", 400.0, SHADOWS, 60.0)
	var wall := ProcMesh.box(Vector3(1.56, 0.95, 0.2))
	(wall as BoxMesh).material = Assets.surface("crepi", 2.5, Color(1.1, 1.06, 0.98))
	_add_lot("muret", wall, 200.0, SHADOWS)
	var fence := QuadMesh.new()
	fence.size = Vector2(1.6, 1.5)
	fence.center_offset = Vector3(0.0, 0.75, 0.0)
	fence.material = Landmarks.lattice(Color(0.1, 0.2, 0.12), 0.1, 0.0, 0.1)
	_add_lot("grillage", fence, 95.0, NO_SHADOW)
	for kind: StringName in Vehicle.KINDS:
		for part: String in ["caisse", "details", "habitacle"]:
			_add_lot("%s_%s" % [kind, part], _parked_mesh(kind, part), 60.0, NO_SHADOW, 0.0, null, true)
		_add_lot("%s_ombre" % kind, _parked_mesh(kind, "loin"), 60.0, SHADOW_ONLY, 0.0, null, true)
		_add_lot("%s_loin" % kind, _parked_mesh(kind, "loin"), 330.0, NO_SHADOW, 60.0, null, true)
		_add_lot("%s_roue" % kind, Assets.mesh("cars/" + kind, "roue"), 60.0, NO_SHADOW)
	_set_signals(signals)


static func _lot(key: String, prop: String, far: float, shadow: int, near: float = 0.0, mat: Material = null) -> void:
	_add_lot(key, Assets.mesh(PROPS, prop), far, shadow, near, mat)


## far : distance d'affichage, mesurée au centre des cellules (d'où leur rayon ajouté).
static func _add_lot(key: String, mesh: Mesh, far: float, shadow: int, near: float = 0.0, mat: Material = null, custom: bool = false, cell: float = 0.0) -> void:
	if cell == 0.0:
		cell = 50.0 if far <= 100.0 or near > 0.0 else 100.0
	_lots[key] = {"mesh": mesh, "mat": mat, "near": near + cell * 0.7 if near > 0.0 else 0.0, "far": far + cell * 0.7, "shadow": shadow, "cell": cell, "custom": custom}


## Lanternes des feux : matériaux animés par World.
static func _set_signals(mats: Array[Material]) -> void:
	for axis: int in 2:
		for color: int in 3:
			_lot("feu_%d_%d" % [axis, color], "feu_%d" % color, 280.0, NO_SHADOW, 0.0, mats[axis * 3 + color])


static func road_material() -> ShaderMaterial:
	return ProcMesh.shader_material("res://src/world/shaders/route.gdshader", {"road_c": load(Assets.TEX + "routes_c.png"), "road_n": load(Assets.TEX + "routes_n.png")})


## Pièce de voiture garée : la peinture vient de la couleur d'instance.
static func _parked_mesh(kind: StringName, part: String) -> Mesh:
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
	return m


# --- Panneaux ------------------------------------------------------------------------------------

## Panneaux d'entrée de ville sur les grandes voies qui coupent le bord, panneaux de quartier des héros.
func _signs() -> void:
	var white := ProcMesh.material(Color(0.82, 0.82, 0.8), 0.45)
	var red := ProcMesh.material(Color(0.6, 0.03, 0.03), 0.45)
	var blue := ProcMesh.material(Color(0.05, 0.16, 0.3), 0.5)
	var green := ProcMesh.material(Color(0.05, 0.22, 0.12), 0.5)
	for e: int in _edge_start.size() - 1:
		if _edge_meta[e * 8 + 4] > 3:
			continue
		for leg: int in [e * 2, e * 2 + 1]:
			if leg & 1 and _edge_meta[e * 8 + 2] != 0:
				continue
			var p := node_points[leg_from(leg)]
			if minf(minf(p.x, p.y), minf(size.x - p.x, size.y - p.y)) > 1.0:
				continue
			var c := lane(leg)
			if c.get_baked_length() < 24.0:
				continue
			var at := c.sample_baked(16.0)
			var d := (c.sample_baked(17.0) - at).normalized()
			at += Vector2(-d.y, d.x) * (leg_width(leg) * 0.5 - _edge_meta[e * 8 + 6 + (leg & 1)] * 0.01 + 2.4)
			_board(Vector3(at.x, SIDEWALK_H, at.y), atan2(-d.x, -d.y), Vector2(3.0, 0.95), 2.1, String(profile["sign"]), red, white, Color(0.02, 0.02, 0.02))
			_board(Vector3(at.x, SIDEWALK_H, at.y), atan2(-d.x, -d.y), Vector2(3.0, 0.5), 1.33, String(profile["slogan"]), green, green, Color(0.9, 0.9, 0.88))
	for b: Array in profile.get("boards", []):
		var pose := street_pose(b[0])
		var at := to_local(pose.origin + pose.basis.x * -(leg_width(nearest_leg(b[0])) * 0.5 + 2.5))
		_board(at + Vector3.UP * SIDEWALK_H, pose.basis.get_euler().y + PI, Vector2(5.2, 1.5), 1.75, b[1], blue, blue, Color(0.9, 0.9, 0.88))


func _board(at: Vector3, yaw: float, s: Vector2, y: float, text: String, edge: Material, face: Material, ink: Color) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	ProcMesh.part(node, ProcMesh.box(Vector3(s.x, s.y, 0.05)), Vector3(0.0, y, 0.0), edge).visibility_range_end = 300.0
	ProcMesh.part(node, ProcMesh.box(Vector3(s.x - 0.16, s.y - 0.16, 0.07)), Vector3(0.0, y, 0.0), face).visibility_range_end = 300.0
	for side: float in [-1.0, 1.0]:
		ProcMesh.part(node, ProcMesh.box(Vector3(0.08, y, 0.08)), Vector3(side * (s.x * 0.5 - 0.4), y * 0.5, -0.06), Assets.mat("acier")).visibility_range_end = 150.0
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = minf(0.3 / 46.0, (s.x - 0.4) / maxf(text.length() * 40.0, 1.0))
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(0.0, y, 0.045)
	l.visibility_range_end = 120.0
	node.add_child(l)
