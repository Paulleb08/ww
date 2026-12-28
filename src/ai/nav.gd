class_name Nav
extends Node
## Recherche de chemin à pied (Recast, intégré à Godot) : un carré de 150 m calculé dans un fil à part autour du joueur,
## refait quand il s'éloigne ou que le décor a pu changer, et seulement si quelqu'un cherche sa route.

const SPAN: float = 75.0
const CELL: float = 0.25
const REFRESH: float = 4.0

static var _current: Nav

var world: World
var player: Player

var _map: RID
var _region: RID
var _area := Rect2()
var _next_area := Rect2()
var _mesh: NavigationMesh
var _task: int = -1
var _age: float = INF
var _wanted: float = 0.0 # quelqu'un a demandé un chemin il y a peu


## Points à suivre de `from` à `to`, ou rien si le carré n'est pas (encore) calculé : on y va alors tout droit.
static func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if _current == null:
		return PackedVector3Array()
	_current._wanted = REFRESH
	if not _current._area.has_point(Vector2(from.x, from.z)):
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(_current._map, from, to, true)


func _ready() -> void:
	_current = self
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, CELL)
	NavigationServer3D.map_set_cell_height(_map, CELL)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, _map)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	NavigationServer3D.free_rid(_region)
	NavigationServer3D.free_rid(_map)
	_current = null


func _process(delta: float) -> void:
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			NavigationServer3D.region_set_navigation_mesh(_region, _mesh)
			_area = _next_area
		return
	_wanted -= delta
	_age += delta
	var at := Vector2(player.global_position.x, player.global_position.z)
	if _wanted > 0.0 and (_age > REFRESH or not _area.grow(-SPAN * 0.6).has_point(at)):
		bake(at)


func bake(at: Vector2) -> void:
	var city_i := world.city_index_at(Vector3(at.x, 0.0, at.y))
	if city_i < 0 or _task >= 0:
		return
	_age = 0.0
	_next_area = Rect2(at - Vector2.ONE * SPAN, Vector2.ONE * SPAN * 2.0)
	var city := world.cities[city_i]
	var soups: Array[PackedVector3Array] = []
	var boxes: Array = [] # [Transform3D, dimensions]
	for b: CityGenerator.Block in city.blocks_in(_next_area):
		soups.append(b.faces)
		for p: CityGenerator.Piece in b.pieces:
			if not p.broken() and _next_area.has_point(Vector2(p.xf.origin.x, p.xf.origin.z)):
				boxes.append([p.xf, p.size])
	for n: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var car := n as Vehicle
		if car.linear_velocity.length_squared() < 1.0:
			boxes.append([car.global_transform.translated_local(Vector3.UP), Vehicle.KINDS[car.kind]["size"]])
	_task = WorkerThreadPool.add_task(_bake.bind(soups, city.global_transform, boxes))


func _bake(soups: Array[PackedVector3Array], xf: Transform3D, boxes: Array) -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	for faces: PackedVector3Array in soups:
		if not faces.is_empty():
			source.add_faces(faces, xf)
	for box: Array in boxes:
		var at: Transform3D = box[0]
		var h: Vector3 = (box[1] as Vector3) * 0.5
		var foot := PackedVector3Array()
		for c: Vector2 in [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]:
			foot.append(at * Vector3(c.x, 0.0, c.y))
		source.add_projected_obstruction(foot, at.origin.y - h.y - 0.5, h.y * 2.0 + 1.0, false)
	var mesh := NavigationMesh.new()
	mesh.cell_size = CELL
	mesh.cell_height = CELL
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	mesh.filter_baking_aabb = AABB(Vector3(_next_area.position.x, -3.0, _next_area.position.y), Vector3(_next_area.size.x, 12.0, _next_area.size.y))
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	_mesh = mesh
