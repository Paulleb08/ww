class_name Police
extends Node
## Avis de recherche à 5 étoiles. Chaque délit ajoute de la « chaleur » ; le niveau suit des paliers
## et fixe l'unité engagée : Police municipale, Police nationale, BAC, BRI, GIGN.
## Les voitures de patrouille arrivent hors champ, poursuivent le joueur, déposent deux agents
## à proximité. Semer la police (façon GTA IV) : sortir de la zone de recherche centrée sur la
## dernière position connue, puis rester hors de vue. Un agent au contact d'un joueur immobile
## procède à l'interpellation (signal `busted`).

signal busted

enum Crime { SHOTS, ASSAULT, CARJACK, MURDER, COP_ASSAULT, COP_MURDER, EXPLOSION }

const HEAT: Array[float] = [1.0, 2.0, 1.0, 6.0, 6.0, 20.0, 14.0] # par Crime
const THRESHOLDS: Array[float] = [1.0, 6.0, 20.0, 45.0, 80.0]
const SIGHT_RANGE: float = 90.0
const DEPLOY_RANGE: float = 24.0
const DESPAWN_RANGE: float = 320.0
const ARREST_RANGE: float = 1.8
const ARREST_TIME: float = 1.5
const TIERS: Array[Dictionary] = [
	{"name": "Police municipale", "paint": Color(0.9, 0.9, 0.88), "stripe": Color(0.1, 0.4, 0.62), "label": "POLICE MUNICIPALE",
		"uniform": Color(0.16, 0.26, 0.42), "accuracy": 0.2, "damage": 6.0, "health": 60.0, "cars": 2},
	{"name": "Police nationale", "paint": Color(0.92, 0.92, 0.92), "stripe": Color(0.05, 0.14, 0.45), "label": "POLICE",
		"uniform": Color(0.1, 0.14, 0.28), "accuracy": 0.28, "damage": 8.0, "health": 70.0, "cars": 3},
	{"name": "BAC", "paint": Color(0.2, 0.21, 0.22), "stripe": Color(0.0, 0.0, 0.0, 0.0), "label": "",
		"uniform": Color(0.22, 0.2, 0.18), "accuracy": 0.36, "damage": 10.0, "health": 85.0, "cars": 3},
	{"name": "BRI", "paint": Color(0.05, 0.05, 0.06), "stripe": Color(0.0, 0.0, 0.0, 0.0), "label": "",
		"uniform": Color(0.07, 0.07, 0.08), "accuracy": 0.45, "damage": 13.0, "health": 110.0, "cars": 4},
	{"name": "GIGN", "paint": Color(0.08, 0.1, 0.16), "stripe": Color(0.5, 0.5, 0.52), "label": "GIGN",
		"uniform": Color(0.06, 0.08, 0.13), "accuracy": 0.55, "damage": 16.0, "health": 160.0, "cars": 5},
]

var world: World
var traffic: Traffic
var player: Player
var level: int = 0
var heat: float = 0.0
var seen: bool = false

var last_seen: Vector3 = Vector3.ZERO
var _unseen: float = 0.0
var _spawn_timer: float = 0.0
var _arrest: float = 0.0
var _blink: float = 0.0
var _units: Array[Dictionary] = [] # {car, deployed, retired, lights: [rouge, bleu]}


static func level_for_heat(h: float) -> int:
	var l := 0
	for t: float in THRESHOLDS:
		if h >= t:
			l += 1
	return l


## Durée hors de vue et hors zone nécessaire pour semer la police.
static func evade_time(l: int) -> float:
	return 6.0 + 2.0 * l


## Rayon de la zone de recherche autour de la dernière position connue.
static func search_radius(l: int) -> float:
	return 40.0 + 30.0 * l


func _ready() -> void:
	add_to_group(&"police")


func report(crime: Crime) -> void:
	if player == null or player.dead:
		return
	heat += HEAT[crime]
	var before := level
	level = maxi(level, mini(level_for_heat(heat), 5))
	_unseen = 0.0
	last_seen = player.global_position
	if level > before:
		_spawn_timer = 0.0
		GameInput.rumble(0.3, 0.3, 0.2)


## Mission : au moins `l` étoiles d'un coup (ex. « la BRI te cherche »).
func alert(l: int) -> void:
	heat = maxf(heat, THRESHOLDS[l - 1])
	report(Crime.SHOTS)


## Voitures de patrouille encore en service (radar).
func unit_cars() -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	for u: Dictionary in _units:
		if not u["retired"] and is_instance_valid(u["car"]):
			out.append(u["car"] as Vehicle)
	return out


func tier_name() -> String:
	return "" if level == 0 else String(TIERS[level - 1]["name"])


## Avis levé (semé, arrêté ou mort) : les unités repartent, les agents à pied reprennent leur ronde.
func clear() -> void:
	level = 0
	heat = 0.0
	_unseen = 0.0
	_arrest = 0.0
	for u: Dictionary in _units:
		_retire(u)
	get_tree().call_group(&"cops", &"stand_down")


func _physics_process(delta: float) -> void:
	_update_units(delta)
	if level == 0 or player == null or player.dead:
		return
	seen = _player_seen()
	if seen:
		last_seen = player.global_position
	_unseen = 0.0 if seen or player.global_position.distance_to(last_seen) < search_radius(level) else _unseen + delta
	if _unseen > evade_time(level):
		clear()
		return
	_spawn_timer -= delta
	var active := 0
	for u: Dictionary in _units:
		if not u["retired"] and not u["deployed"]:
			active += 1
	if active < int(TIERS[level - 1]["cars"]) and _spawn_timer <= 0.0:
		_spawn_timer = 4.0
		_spawn_unit()
	_check_arrest(delta)


func _player_seen() -> bool:
	var eye := player.global_position + Vector3.UP * 1.4
	var space := player.get_world_3d().direct_space_state
	var watchers: Array[Node3D] = []
	for c: Node in get_tree().get_nodes_in_group(&"cops"):
		watchers.append(c as Node3D)
	for u: Dictionary in _units:
		if not u["retired"] and is_instance_valid(u["car"]):
			watchers.append(u["car"] as Node3D)
	for w: Node3D in watchers:
		var from := w.global_position + Vector3.UP * 1.5
		if from.distance_to(eye) < SIGHT_RANGE and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, eye, 1, [player.get_rid()])).is_empty():
			return true
	return false


func _check_arrest(delta: float) -> void:
	var slow := player.velocity.length() < 2.0 if player.vehicle == null else absf(player.vehicle.forward_speed()) < 1.0
	var reach := ARREST_RANGE if player.vehicle == null else 3.2
	var close := false
	if slow:
		for c: Node in get_tree().get_nodes_in_group(&"cops"):
			if (c as Node3D).global_position.distance_to(player.global_position) < reach:
				close = true
				break
	_arrest = _arrest + delta if close else 0.0
	if _arrest > ARREST_TIME:
		clear()
		busted.emit()


func _spawn_unit() -> void:
	var city_i := world.city_index_at(player.global_position)
	if city_i < 0:
		return # shortcut: pas de renforts en rase campagne ; les unités déjà lancées poursuivent
	var city := world.cities[city_i]
	var spot := traffic.find_spawn(city, player.global_position, 110.0, 200.0)
	if spot.is_empty():
		return
	var t: Dictionary = TIERS[level - 1]
	var car := traffic.spawn_car(city, spot["leg"], spot["s"], t["paint"], AIDriver.Mode.CHASE)
	car.ai.target = player
	_units.append({"car": car, "tier": level - 1, "deployed": false, "retired": false, "lights": _dress(car, t)})


## Rampe lumineuse, bandes, sérigraphie et sirène deux tons.
func _dress(car: Vehicle, t: Dictionary) -> Array[OmniLight3D]:
	var stripe: Color = t["stripe"]
	if stripe.a > 0.0:
		car.set_stripe(stripe)
	var label: String = t["label"]
	if label != "":
		for side: float in [-1.0, 1.0]:
			var text := Label3D.new()
			text.text = label
			text.font_size = 48
			text.pixel_size = 0.004
			text.modulate = Color(0.05, 0.1, 0.35) if stripe.a > 0.0 and t["paint"] != stripe else Color.WHITE
			text.position = Vector3(0.93 * side, 0.85, 0.0)
			text.rotation.y = PI * 0.5 * side
			car.add_child(text)
	var lights: Array[OmniLight3D] = []
	for i: int in 2:
		var color := Color(1.0, 0.1, 0.1) if i == 0 else Color(0.1, 0.3, 1.0)
		var side := -0.3 if i == 0 else 0.3
		ProcMesh.part(car, ProcMesh.box(Vector3(0.5, 0.1, 0.22)), Vector3(side, 1.55, -0.2), ProcMesh.material(color, 0.3, 0.0, 2.5))
		var lamp := OmniLight3D.new()
		lamp.light_color = color
		lamp.light_energy = 4.0
		lamp.omni_range = 9.0
		lamp.position = Vector3(side, 1.7, -0.2)
		car.add_child(lamp)
		lights.append(lamp)
	var siren := AudioStreamPlayer3D.new()
	siren.name = "Sirene"
	siren.stream = Sfx.stream(&"siren")
	siren.unit_size = 18.0
	siren.max_distance = 300.0
	car.add_child(siren)
	siren.play()
	return lights


func _update_units(delta: float) -> void:
	_blink += delta
	var phase := int(_blink * 5.0) % 2
	for i: int in range(_units.size() - 1, -1, -1):
		var u := _units[i]
		if not is_instance_valid(u["car"]):
			_units.remove_at(i)
			continue
		var car := u["car"] as Vehicle
		if car.exploded:
			for l: OmniLight3D in u["lights"]:
				l.visible = false
			_retire(u)
			_units.remove_at(i)
			car.add_to_group(&"woken") # épave : effacée par Traffic quand on s'éloigne
			continue
		var dist := car.global_position.distance_to(player.global_position)
		if dist > DESPAWN_RANGE or (u["retired"] and dist > 150.0 and car.driver == null):
			car.queue_free()
			_units.remove_at(i)
			continue
		var lights: Array[OmniLight3D] = u["lights"]
		for k: int in lights.size():
			lights[k].visible = not u["retired"] and k == phase
		if u["retired"] or u["deployed"] or car.ai == null:
			continue
		if car.global_basis.y.y < 0.3 or car.ai.stuck_time > 12.0: # sur le toit ou coincée : une autre unité prendra le relais
			_retire(u)
			continue
		var player_slow := player.vehicle == null or player.vehicle.linear_velocity.length() < 4.0
		if dist < DEPLOY_RANGE and player_slow:
			_deploy(u)


## Les agents descendent et poursuivent à pied ; la voiture reste sur place (et peut être volée).
func _deploy(u: Dictionary) -> void:
	var car := u["car"] as Vehicle
	u["deployed"] = true
	car.ai.mode = AIDriver.Mode.STOP
	for side: float in [-1.0, 1.0]:
		var cop := Pedestrian.new()
		cop.tier = u["tier"]
		cop.city = car.ai.city
		get_parent().add_child(cop)
		cop.global_position = car.global_position + car.global_basis.x * 1.6 * side + Vector3.UP * 0.2
		cop.chase(player)


func _retire(u: Dictionary) -> void:
	u["retired"] = true
	var car := u["car"] as Vehicle
	if not is_instance_valid(car):
		return
	var siren := car.get_node_or_null(^"Sirene") as AudioStreamPlayer3D
	if siren != null:
		siren.stop()
	if car.ai != null:
		if car.ai.city != null:
			car.ai.resume_cruise()
		else:
			car.ai.mode = AIDriver.Mode.STOP
