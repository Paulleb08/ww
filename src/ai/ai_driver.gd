class_name AIDriver
extends Node
## Pilote PNJ d'un Vehicle, via les mêmes commandes que le joueur (gaz, frein, direction, frein à main).
## CRUISE : suit la grille des rues sur la voie de droite, tourne aux carrefours, respecte les feux,
##          freine derrière un obstacle (voiture, piéton, joueur).
## CHASE  : poursuite de `target` (police) : ligne droite si elle est en vue, sinon de carrefour en
##          carrefour vers elle ; brûle les feux et percute sans hésiter.
## STOP   : immobilisé au frein à main.

enum Mode { CRUISE, CHASE, STOP }

const CRUISE_SPEED: float = 12.5 # 45 km/h
const TURN_SPEED: float = 6.0
const CHASE_SPEED: float = 32.0
const DECEL: float = 3.5 # m/s² visés pour s'arrêter en douceur

var mode: Mode = Mode.CRUISE
var world: World
var city: CityGenerator
var node: Vector2i # carrefour visé
var heading: Vector2i # sens de circulation sur la grille
var target: Node3D
var throttle: float = 0.0
var brake: float = 0.0
var steer: float = 0.0
var handbrake: bool = false
var cruise_speed: float = CRUISE_SPEED
var reckless: bool = false # fuyard de mission : brûle les feux
var stuck_time: float = 0.0 # cumul d'immobilisation non voulue (la circulation recycle les épaves)

var _car: Vehicle
var _planned: Vector2i
var _reverse_time: float = 0.0
var _stall: float = 0.0
var _rng := RandomNumberGenerator.new()


## Prochain sens au carrefour n : tout droit, droite ou gauche au hasard parmi les tronçons praticables,
## demi-tour en dernier recours.
static func pick_heading(c: CityGenerator, n: Vector2i, h: Vector2i, roll: float) -> Vector2i:
	var right := Vector2i(-h.y, h.x)
	var options: Array[Vector2i] = []
	for d: Vector2i in [h, h, right, -right]: # tout droit deux fois plus probable
		if c.can_drive(n, n + d):
			options.append(d)
	if options.is_empty():
		return -h
	return options[mini(int(roll * options.size()), options.size() - 1)]


func _ready() -> void:
	_car = get_parent() as Vehicle
	_car.ai = self
	_rng.randomize()
	_planned = heading
	if city != null and mode == Mode.CRUISE:
		_planned = pick_heading(city, node, heading, _rng.randf())


## Reprend la circulation normale depuis la position actuelle (fin de poursuite).
func resume_cruise() -> void:
	mode = Mode.CRUISE
	var l := city.to_local(_car.global_position)
	var f := _car.global_basis.z
	heading = Vector2i(signi(roundi(f.x)), 0) if absf(f.x) > absf(f.z) else Vector2i(0, signi(roundi(f.z)))
	node = city.nearest_node(Vector2(l.x, l.z))
	_planned = heading


func _exit_tree() -> void:
	if _car != null and _car.ai == self:
		_car.ai = null


func _physics_process(delta: float) -> void:
	handbrake = false
	if mode == Mode.STOP or (mode == Mode.CHASE and not is_instance_valid(target)):
		_hold()
		return
	if mode == Mode.CRUISE and city == null:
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
	var hv := Vector2(heading)
	var center := city.node_point(node)
	var to_node := (center - p).dot(hv)
	if to_node < city.street * 0.25:
		heading = _planned
		node += heading
		_planned = pick_heading(city, node, heading, _rng.randf())
		hv = Vector2(heading)
		center = city.node_point(node)
		to_node = (center - p).dot(hv)
	var lane := Vector2(-hv.y, hv.x) * city.street * 0.25 # voie de droite
	var aim := center + lane
	var desired := cruise_speed
	if _planned != heading:
		desired = minf(desired, TURN_SPEED + maxf(to_node - 10.0, 0.0) * 0.5)
	if city.has_traffic_light(node) and not reckless:
		var state := World.signal_state(0 if heading.x != 0 else 1, world.signal_time)
		var stop_at := to_node - (city.street * 0.5 + 2.5) # distance à la ligne d'arrêt
		var engaged := stop_at < -3.0 or (state == World.Light.AMBER and stop_at < 5.0) # déjà dans le carrefour
		if state != World.Light.GREEN and not engaged:
			desired = minf(desired, sqrt(2.0 * DECEL * maxf(stop_at - 1.0, 0.0)))
	return [city.to_global(Vector3(aim.x, 0.0, aim.y)), desired]


func _chase() -> Array:
	var tp := target.global_position
	var me := _car.global_position
	var dist := me.distance_to(tp)
	var aim := tp
	var corner := INF # distance au prochain virage de l'itinéraire
	var a3 := Vector3.ZERO if city == null else city.to_local(me)
	var b3 := Vector3.ZERO if city == null else city.to_local(tp)
	if city != null and (dist > 70.0 or not _clear_line(me, tp) or not city.path_clear(Vector2(a3.x, a3.z), Vector2(b3.x, b3.z))):
		var a := city.nearest_node(Vector2(a3.x, a3.z))
		var goal := city.nearest_node(Vector2(b3.x, b3.z))
		var next := city.route_step(a, goal)
		if next != a:
			var n := city.node_point(next)
			aim = city.to_global(Vector3(n.x, 0.0, n.y))
			if city.route_step(next, goal) - next != next - a:
				corner = Vector2(a3.x, a3.z).distance_to(n)
	var local := _car.to_local(aim)
	var desired := CHASE_SPEED if absf(atan2(local.x, local.z)) < 0.5 else 9.0
	desired = minf(desired, 9.0 + maxf(corner - 8.0, 0.0) * 0.55) # freine avant de tourner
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
		return INF
	return maxf(from.distance_to(hit["position"] as Vector3) - 3.0, 0.0) * 0.9
