class_name AIDriver
extends Node
## Pilote PNJ d'un Vehicle, via les mêmes commandes que le joueur (gaz, frein, direction, frein à main).
## CRUISE : suit les vraies rues sur la voie de droite, sens uniques compris, tourne aux carrefours,
##          respecte les feux, freine derrière un obstacle (voiture, piéton, joueur).
## CHASE  : poursuite de `target` (police) : ligne droite si elle est en vue, sinon par l'itinéraire
##          le plus court ; brûle les feux et percute sans hésiter.
## STOP   : immobilisé au frein à main.

enum Mode { CRUISE, CHASE, STOP }

const CRUISE_SPEED: float = 12.5 # 45 km/h
const GRIP: float = 3.2 # m/s² d'accélération latérale acceptés en virage
const CHASE_SPEED: float = 32.0
const DODGE: float = 3.3 # m de côté pour doubler une épave
const DECEL: float = 3.5 # m/s² visés pour s'arrêter en douceur

var mode: Mode = Mode.CRUISE
var world: World
var city: CityGenerator
var leg: int = -1 # voie suivie (voir CityGenerator)
var target: Node3D
var throttle: float = 0.0
var brake: float = 0.0
var steer: float = 0.0
var handbrake: bool = false
var cruise_speed: float = CRUISE_SPEED
var reckless: bool = false # fuyard de mission : brûle les feux
var stuck_time: float = 0.0 # cumul d'immobilisation non voulue (la circulation recycle les épaves)

var _car: Vehicle
var _next: int = -1 # voie prise au prochain carrefour (-1 : la rue sort de la carte)
var _path: Curve2D # voie suivie puis courbe de raccord vers la suivante
var _stop: float = 0.0 # abscisse de la ligne d'arrêt
var _route := PackedVector2Array() # poursuite
var _route_time: float = 0.0
var _reverse_time: float = 0.0
var _stall: float = 0.0
var _blocked: float = 0.0 # arrêté derrière un obstacle qui ne repartira pas (épave, débris)
var _dodge: float = 0.0 # secondes de contournement restantes
var _rng := RandomNumberGenerator.new()


## Voie suivante au hasard, tout droit deux fois plus probable ; demi-tour en dernier recours, -1 si la rue sort de la carte.
static func pick_leg(c: CityGenerator, from: int, roll: float) -> int:
	var line := c.lane(from).get_baked_points()
	var d := (line[-1] - line[-2]).normalized()
	var options := PackedInt32Array()
	var back := -1
	for l: int in c.legs_out(c.leg_to(from)):
		if l >> 1 == from >> 1:
			back = l
			continue
		options.append(l)
		var out := c.lane(l).get_baked_points()
		if (out[1] - out[0]).normalized().dot(d) > 0.8:
			options.append(l)
	return back if options.is_empty() else options[mini(int(roll * options.size()), options.size() - 1)]


func _ready() -> void:
	_car = get_parent() as Vehicle
	_car.ai = self
	_rng.randomize()
	if city != null and mode == Mode.CRUISE:
		_follow(leg)


func _follow(l: int) -> void:
	leg = l
	_next = pick_leg(city, l, _rng.randf())
	var lane := city.lane(l)
	_stop = lane.get_baked_length() - 2.0
	if _next < 0:
		_path = lane
		return
	_path = lane.duplicate() as Curve2D
	var a := lane.get_baked_points()
	var b := city.lane(_next).get_baked_points()
	var reach := a[-1].distance_to(b[0]) * 0.45
	_path.set_point_out(_path.point_count - 1, (a[-1] - a[-2]).normalized() * reach)
	_path.add_point(b[0], (b[0] - b[1]).normalized() * reach)


## Reprend la circulation normale depuis la position actuelle (fin de poursuite).
func resume_cruise() -> void:
	mode = Mode.CRUISE
	var l := city.to_local(_car.global_position)
	var f := _car.global_basis.z
	_follow(city.nearest_leg(Vector2(l.x, l.z), Vector2(f.x, f.z)))


## Coup de feu ou explosion : il fonce, feux grillés.
func flee() -> void:
	if mode == Mode.CRUISE:
		reckless = true
		cruise_speed = maxf(cruise_speed, 21.0)


func _exit_tree() -> void:
	if _car != null and _car.ai == self:
		_car.ai = null


func _physics_process(delta: float) -> void:
	handbrake = false
	if mode == Mode.STOP or (mode == Mode.CHASE and not is_instance_valid(target)):
		_hold()
		return
	if mode == Mode.CRUISE and _path == null:
		_hold()
		return
	var r := _cruise() if mode == Mode.CRUISE else _chase()
	var aim: Vector3 = r[0]
	var desired: float = r[1]
	var speed := _car.forward_speed()
	desired = minf(desired, _obstacle_limit(speed))
	var local := _car.to_local(aim)
	steer = clampf(atan2(local.x, local.z) * 2.0, -1.0, 1.0) # gauche = +X = braquage positif
	if _reverse_time > 0.0: # dégagement : marche arrière, roues inversées
		_reverse_time -= delta
		throttle = 0.0
		brake = 1.0
		steer = -steer
		return
	if desired < 0.3 and absf(speed) < 1.0:
		_hold()
		return
	var err := desired - speed
	throttle = clampf(err * 0.35, 0.0, 1.0)
	brake = clampf(-err * 0.8, 0.0, 1.0) if speed > 0.5 else 0.0
	if throttle > 0.3 and absf(speed) < 0.6: # bloqué contre un obstacle : on recule pour se dégager
		stuck_time += delta
		_stall += delta
		if _stall > 2.0:
			_stall = 0.0
			_reverse_time = 1.4
	elif absf(speed) > 2.0:
		_stall = 0.0
		stuck_time = maxf(stuck_time - delta, 0.0)


func _hold() -> void:
	throttle = 0.0
	brake = 0.0
	handbrake = true


## [point visé (monde), vitesse voulue]
func _cruise() -> Array:
	var p3 := city.to_local(_car.global_position)
	var p := Vector2(p3.x, p3.z)
	var at := _path.get_closest_offset(p)
	var end := _path.get_baked_length()
	if at > end - 1.0:
		if _next < 0: # bout de la carte : la circulation la recyclera
			stuck_time = INF
			return [_car.global_position + _car.global_basis.z * 5.0, 0.0]
		_follow(_next)
		at = _path.get_closest_offset(p)
		end = _path.get_baked_length()
	var speed := maxf(_car.forward_speed(), 0.0)
	var aim := _path.sample_baked(at + 4.0 + speed * 0.55)
	var delta := get_physics_process_delta_time()
	_dodge -= delta
	if _blocked > 2.5:
		_blocked = 0.0
		_dodge = 4.5
	if _dodge > 0.0: # contourne par la gauche
		aim += (_path.sample_baked(at + 5.0) - _path.sample_baked(at + 3.0)).normalized().orthogonal() * DODGE
	var desired := cruise_speed
	for ahead: float in [2.0, 8.0, 16.0, 26.0]: # ralentit avant les virages, selon leur rayon
		if at + ahead + 4.0 > end:
			break
		var a := _path.sample_baked(at + ahead)
		var b := _path.sample_baked(at + ahead + 4.0)
		var c := _path.sample_baked(at + ahead + 8.0)
		var turn := absf((b - a).angle_to(c - b))
		desired = minf(desired, sqrt(GRIP * 4.0 / maxf(turn, 0.02) + 2.0 * DECEL * ahead))
	if city.has_traffic_light(city.leg_to(leg)) and not reckless and _stop > 6.0:
		var line := _path.sample_baked(_stop) - _path.sample_baked(_stop - 2.0)
		var state := World.signal_state(0 if absf(line.x) > absf(line.y) else 1, world.signal_time)
		var gap := _stop - at - 2.2 # du pare-chocs à la ligne d'arrêt
		var engaged := gap < -2.5 or (state == World.Light.AMBER and gap < 5.0) # déjà dans le carrefour
		if state != World.Light.GREEN and not engaged:
			desired = minf(desired, sqrt(2.0 * DECEL * maxf(gap - 0.5, 0.0)))
	return [city.to_global(Vector3(aim.x, 0.0, aim.y)), desired]


func _chase() -> Array:
	var tp := target.global_position
	var me := _car.global_position
	var dist := me.distance_to(tp)
	var aim := tp
	var corner := 1.0 # 1 = tout droit
	var there := world.city_index_at(tp)
	if there >= 0 and there == world.city_index_at(me):
		var c := world.cities[there]
		var a := c.to_local(me)
		var b := c.to_local(tp)
		var p := Vector2(a.x, a.z)
		var goal := Vector2(b.x, b.z)
		if dist > 70.0 or not _clear_line(me, tp) or not c.path_clear(p, goal):
			_route_time -= get_physics_process_delta_time()
			if _route_time <= 0.0:
				_route_time = 1.5
				_route = c.route(p, goal, Vector2(_car.global_basis.z.x, _car.global_basis.z.z))
			while _route.size() > 1 and (_route[0].distance_to(p) < 10.0 + maxf(_car.forward_speed(), 0.0) * 0.5 or _route[0].distance_to(p) > _route[1].distance_to(p)):
				_route.remove_at(0)
			if not _route.is_empty():
				aim = c.to_global(Vector3(_route[0].x, 0.0, _route[0].y))
				var far := _route[mini(4, _route.size() - 1)]
				corner = clampf((_route[0] - p).normalized().dot((far - p).normalized()), 0.0, 1.0)
	var local := _car.to_local(aim)
	var desired := lerpf(9.0, CHASE_SPEED, pow(corner, 6.0)) if absf(atan2(local.x, local.z)) < 0.5 else 8.0
	if dist < 14.0:
		desired = minf(desired, (dist - 6.0) * 1.5)
	return [aim, desired]


func _clear_line(a: Vector3, b: Vector3) -> bool:
	var exclude: Array[RID] = []
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.2, b + Vector3.UP * 1.2, 1, exclude)
	return _car.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Vitesse max permise par ce qui se trouve devant le pare-chocs (en chasse, seul le décor compte).
func _obstacle_limit(speed: float) -> float:
	var from := _car.global_position + _car.global_basis.z * 2.4 + Vector3.UP * 0.7
	var reach := 6.0 + maxf(speed, 0.0) * 1.3
	var mask := 1 if mode == Mode.CHASE else 0xFFFFFFFF
	var q := PhysicsRayQueryParameters3D.create(from, from + _car.global_basis.z * reach, mask, [_car.get_rid()])
	var hit := _car.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_blocked = 0.0
		return INF
	var gap := maxf(from.distance_to(hit["position"] as Vector3) - 3.0, 0.0) * 0.9
	var other: Object = hit["collider"]
	var parked := (other as Vehicle).ai == null and (other as Vehicle).driver == null if other is Vehicle else other is RigidBody3D
	_blocked = _blocked + get_physics_process_delta_time() if gap < 1.0 and parked else 0.0
	return maxf(gap, 2.5) if _dodge > 0.0 else gap
