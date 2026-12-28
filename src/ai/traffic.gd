class_name Traffic
extends Node
## Population autour du joueur dans la ville où il se trouve : voitures PNJ (AIDriver) et passants.
## Apparition hors champ entre SPAWN_MIN et SPAWN_MAX, recyclage au-delà de DESPAWN (ou épave bloquée).
## Gère aussi le vol de voiture avec conducteur (car-jacking).

const MAX_CARS: int = 16
const MAX_PEDS: int = 30
const HANGOUT_PEDS: int = 3 # habitants qui discutent au pied d'un immeuble
const SPAWN_MIN: float = 70.0
const SPAWN_MAX: float = 190.0
const DESPAWN: float = 240.0
const PAINTS: Array[Color] = [Color(0.85, 0.85, 0.83), Color(0.42, 0.44, 0.47), Color(0.12, 0.12, 0.13), Color(0.08, 0.1, 0.2),
	Color(0.35, 0.05, 0.06), Color(0.6, 0.6, 0.58), Color(0.15, 0.22, 0.18), Color(0.5, 0.42, 0.3)]

const KIND_MIX: Array[StringName] = [&"berline", &"berline", &"citadine", &"citadine", &"citadine", &"suv", &"suv", &"utilitaire"]

var world: World
var player: Player
var police: Police

var _cars: Array[Vehicle] = []
var _timer: float = 0.0


func _ready() -> void:
	add_to_group(&"traffic")


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or player == null:
		return
	_timer = 0.25
	var focus := player.global_position
	for i: int in range(_cars.size() - 1, -1, -1):
		var car := _cars[i]
		if not is_instance_valid(car) or car.driver != null:
			_cars.remove_at(i) # détruite, ou volée par le joueur : elle ne fait plus partie du flux
			continue
		var far := car.global_position.distance_to(focus) > DESPAWN
		var wreck := car.ai == null or car.ai.stuck_time > 20.0 or car.global_basis.y.y < 0.3 or car.global_position.y < -2.0
		if (far or (wreck and car.global_position.distance_to(focus) > 60.0)) and not _visible(car.global_position):
			car.queue_free()
			_cars.remove_at(i)
	for node: Node in get_tree().get_nodes_in_group(&"woken"): # voitures garées déplacées, épaves
		var car := node as Vehicle
		if car.driver == null and car.global_position.distance_to(focus) > DESPAWN:
			car.queue_free()
	var civilians := 0
	for node: Node in get_tree().get_nodes_in_group(&"pedestrians"):
		var ped := node as Pedestrian
		if ped.gang or ped.hero >= 0:
			continue # cibles de mission et héros : gérés par Missions et Switcher
		if ped.global_position.distance_to(focus) > DESPAWN and not _visible(ped.global_position):
			ped.queue_free()
		elif ped.tier < 0:
			civilians += 1
	var city_i := world.city_index_at(focus)
	if city_i < 0:
		return
	var city := world.cities[city_i]
	if _cars.size() < MAX_CARS:
		var spot := find_spawn(city, focus, SPAWN_MIN, SPAWN_MAX)
		if not spot.is_empty():
			_cars.append(spawn_car(city, spot["leg"], spot["s"], PAINTS.pick_random(), AIDriver.Mode.CRUISE))
	if civilians + HANGOUT_PEDS <= MAX_PEDS:
		var near := city.hangouts.filter(func(t: Transform3D) -> bool: return t.origin.distance_squared_to(focus) < SPAWN_MAX * SPAWN_MAX)
		if not near.is_empty():
			civilians += _spawn_group(city, near.pick_random() as Transform3D, focus)
	for k: int in 2:
		if civilians + k < MAX_PEDS:
			_spawn_pedestrian(city, focus)


## Point d'une voie libre et hors champ, à bonne distance : {leg, s} ou {}.
func find_spawn(city: CityGenerator, focus: Vector3, min_d: float, max_d: float) -> Dictionary:
	var l := city.to_local(focus)
	for attempt: int in 12:
		var leg := city.random_leg(Vector2(l.x, l.z), max_d)
		if leg < 0:
			continue
		var length := city.lane(leg).get_baked_length()
		if length < 14.0:
			continue
		var s := randf_range(4.0, length - 8.0)
		var p := city.lane(leg).sample_baked(s)
		var pos := city.to_global(Vector3(p.x, 0.0, p.y))
		var d := pos.distance_to(focus)
		if d < min_d or d > max_d or (d < 150.0 and _visible(pos)) or not city.is_solid(pos) or _occupied(pos, 10.0):
			continue
		return {"leg": leg, "s": s}
	return {}


## Voiture posée à `s` mètres du début de la voie `leg`, dans le sens de la marche, pilotée par un AIDriver.
func spawn_car(city: CityGenerator, leg: int, s: float, paint: Color, mode: AIDriver.Mode) -> Vehicle:
	var car := Vehicle.new()
	if mode == AIDriver.Mode.CRUISE:
		car.kind = KIND_MIX.pick_random()
	car.paint = paint
	var ai := AIDriver.new()
	ai.world = world
	ai.city = city
	ai.mode = mode
	ai.leg = leg
	var p := city.lane(leg).sample_baked(s)
	var d := city.lane(leg).sample_baked(s + 1.0) - city.lane(leg).sample_baked(s - 1.0)
	get_parent().add_child(car)
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), city.to_global(Vector3(p.x, 0.6, p.y)))
	car.add_child(ai)
	return car


## Le joueur prend une voiture conduite par un PNJ : le conducteur est éjecté et s'enfuit.
func carjacked(car: Vehicle) -> void:
	if car.ai == null:
		return
	var city := car.ai.city
	car.ai.queue_free()
	car.ai = null
	var ped := Pedestrian.new()
	ped.city = city
	get_parent().add_child(ped)
	ped.global_position = car.global_position - car.global_basis.x * 1.6 + Vector3.UP * 0.2
	ped.panic(player.global_position)
	if police != null:
		police.report(Police.Crime.CARJACK)


func _spawn_pedestrian(city: CityGenerator, focus: Vector3) -> void:
	var l := city.to_local(focus)
	for attempt: int in 6:
		var i := city.random_path_point(Vector2(l.x, l.z), SPAWN_MAX)
		if i < 0:
			continue
		var p := city.path_point(i).lerp(city.path_point(i + 1), randf())
		var pos := city.to_global(Vector3(p.x, CityGenerator.SIDEWALK_H + 0.05, p.y))
		var d := pos.distance_to(focus)
		if d < SPAWN_MIN * 0.6 or d > SPAWN_MAX or (d < 120.0 and _visible(pos)) or not city.is_solid(pos):
			continue
		var ped := Pedestrian.new()
		ped.city = city
		get_parent().add_child(ped)
		ped.global_position = pos
		ped.go_home()
		return


## Petit groupe qui discute devant un hall, s'il est à portée, hors champ et libre.
func _spawn_group(city: CityGenerator, spot: Transform3D, focus: Vector3) -> int:
	var d := spot.origin.distance_to(focus)
	if d < SPAWN_MIN * 0.4 or d > SPAWN_MAX or not city.is_solid(spot.origin) or (d < 120.0 and _visible(spot.origin)):
		return 0
	for node: Node in get_tree().get_nodes_in_group(&"pedestrians"):
		if (node as Node3D).global_position.distance_to(spot.origin) < 4.0:
			return 0
	for k: int in HANGOUT_PEDS:
		var a := TAU * k / HANGOUT_PEDS + 0.4
		var ped := Pedestrian.new()
		ped.city = city
		ped.state = Pedestrian.State.IDLE
		get_parent().add_child(ped)
		ped.global_position = spot.origin + Vector3(sin(a), 0.05, cos(a)) * 0.85
		ped.rotation.y = a # face au centre du groupe
	return HANGOUT_PEDS


func _visible(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(pos)


func _occupied(pos: Vector3, radius: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"vehicles"):
		if (node as Node3D).global_position.distance_to(pos) < radius:
			return true
	return false
