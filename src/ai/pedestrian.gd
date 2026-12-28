class_name Pedestrian
extends CharacterBody3D
## Passant ou policier à pied. Civils : suivent les trottoirs de leur quartier,
## fuient les coups de feu. Policiers (tier 0-4) : courent vers le joueur, l'interpellent à 1 étoile,
## tirent à partir de 2 étoiles. Mort (balles ou voiture) : ragdoll physique, membres articulés.
## Truands de mission (`gang`) : armés, ignorent la panique, tirent dès qu'ils poursuivent le joueur.
## Héros au repos (`hero`) : se promène dans sa rue, intouchable. IDLE : discute sur place.
## Les voitures ne collisionnent pas avec eux (couche 4) : le choc est détecté par proximité.

enum State { WALK, FLEE, CHASE, IDLE }

const WALK_SPEED: float = 1.4
const RUN_SPEED: float = 5.2
const HEAR_RANGE: float = 35.0
const FIRE_RANGE: float = 32.0
const GANG: Dictionary = {"accuracy": 0.3, "damage": 7.0}

var city: CityGenerator
var tier: int = -1 # -1 = civil, sinon indice dans Police.TIERS
var gang: bool = false
var hero: int = -1 # indice dans Heroes.LIST quand le joueur incarne quelqu'un d'autre
var target: Player
var state: State = State.WALK
var health: float = 40.0

var _path: int = -1 # trottoir suivi (voir CityGenerator)
var _at: int = 0 # point visé
var _way: int = 1
var _drift: Vector2 = Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) # tout le monde ne marche pas sur la même ligne
var _threat: Vector3 = Vector3.ZERO
var _flee_time: float = 0.0
var _fire_timer: float = 1.0
var _dead: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _human: HumanBody
var _trail := PackedVector3Array() # chemin en cours (Nav)
var _trail_time: float = 0.0
var _detour: float = 0.0 # passant arrêté par un obstacle : il cherche son chemin un moment
var _blind: bool = false # le dernier tir a rencontré un mur


func _ready() -> void:
	add_to_group(&"pedestrians")
	if tier >= 0:
		add_to_group(&"cops")
		health = Police.TIERS[tier]["health"]
	elif gang:
		health = 60.0
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(68.0) # bordures de 15 cm : l'arête touche la capsule à 60°
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	col.shape = capsule
	col.position.y = 0.875
	add_child(col)
	_build_body()


func _physics_process(delta: float) -> void:
	if _dead or not World.solid(global_position):
		return
	if hero < 0 and _check_vehicle_hits():
		return
	var dir := Vector3.ZERO
	var speed := WALK_SPEED
	var aiming := false
	match state:
		State.WALK:
			if _path >= 0:
				var goal := city.path_point(_at) + _drift
				var flat := city.to_global(Vector3(goal.x, 0.0, goal.y)) - global_position
				flat.y = 0.0
				if flat.length() < 0.6:
					var step := city.path_step(_path, _at, _way)
					_at = step.x
					_way = step.y
				dir = flat.normalized()
				_detour = 2.5 if is_on_wall() else _detour - delta
				if _detour > 0.0:
					dir = _way_to(global_position + flat, delta)
		State.FLEE:
			_flee_time -= delta
			var away := Vector3(global_position.x - _threat.x, 0.0, global_position.z - _threat.z).normalized()
			dir = _way_to(global_position + away * 22.0, delta)
			speed = RUN_SPEED
			if _flee_time <= 0.0:
				go_home()
		State.CHASE:
			if not is_instance_valid(target) or target.dead:
				state = State.WALK
			else:
				var to := target.global_position - global_position
				to.y = 0.0
				var police := _police()
				var shooting := gang or (police != null and police.level >= 2)
				var keep := 8.0 if shooting and not _blind else 1.1
				if to.length() > keep:
					dir = _way_to(target.global_position, delta)
					speed = RUN_SPEED * (0.6 if to.length() < keep + 4.0 else 1.0)
				if not _blind:
					rotation.y = atan2(-to.x, -to.z)
				if shooting and to.length() < FIRE_RANGE:
					aiming = not _blind
					_fire_timer -= delta
					if _fire_timer <= 0.0:
						_fire_timer = randf_range(0.6, 1.2)
						_shoot()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()
	if dir.length() > 0.1 and not aiming:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
	_human.pose(delta, speed if dir.length() > 0.1 else 0.0, 0.0 if aiming else NAN, false, state == State.FLEE)


## Direction à prendre pour rejoindre `goal` en contournant murs, mobilier et voitures à l'arrêt.
func _way_to(goal: Vector3, delta: float) -> Vector3:
	_trail_time -= delta
	if _trail_time <= 0.0:
		_trail_time = randf_range(0.4, 0.7)
		_trail = Nav.path(global_position, goal)
	while not _trail.is_empty() and Vector2(_trail[0].x - global_position.x, _trail[0].z - global_position.z).length() < 0.5:
		_trail.remove_at(0)
	var to := (goal if _trail.is_empty() else _trail[0]) - global_position
	return Vector3(to.x, 0.0, to.z).normalized()


## Appelé par call_group à chaque tir du joueur.
func hear_shot(from: Vector3) -> void:
	if tier < 0 and hero < 0 and not gang and not _dead and global_position.distance_to(from) < HEAR_RANGE:
		panic(from)


func panic(from: Vector3) -> void:
	state = State.FLEE
	_threat = from
	_flee_time = randf_range(6.0, 10.0)


func chase(player: Player) -> void:
	target = player
	state = State.CHASE


## Fin d'alerte : les policiers reprennent une marche normale.
func stand_down() -> void:
	if tier >= 0:
		target = null
		go_home()


func apply_damage(amount: float, at: Vector3, by_player: bool = true, push: Vector3 = Vector3.ZERO) -> void:
	if _dead or hero >= 0:
		return
	health -= amount
	Sfx.play(get_parent(), &"hit", at, -6.0)
	var police := _police()
	if health <= 0.0:
		var from := at - Vector3.UP
		var shooter := get_tree().get_first_node_in_group(&"player") as Node3D
		if shooter != null:
			from = shooter.global_position
		if by_player and police != null:
			police.report(Police.Crime.COP_MURDER if tier >= 0 else Police.Crime.MURDER)
		die(push if push != Vector3.ZERO else (at - from).normalized() * 3.0 + Vector3.UP)
	else:
		if by_player and police != null:
			police.report(Police.Crime.COP_ASSAULT if tier >= 0 else Police.Crime.ASSAULT)
		if gang:
			chase(get_tree().get_first_node_in_group(&"player") as Player)
		elif tier < 0:
			panic(at)


## Mort : le squelette passe en ragdoll (voir HumanBody.ragdoll).
func die(impulse: Vector3) -> void:
	if _dead:
		return
	_dead = true
	var corpse := _human.ragdoll(get_parent(), velocity, impulse)
	corpse.add_to_group(&"corpses")
	get_tree().create_timer(45.0).timeout.connect(corpse.queue_free)
	var corpses := get_tree().get_nodes_in_group(&"corpses")
	if corpses.size() > 10:
		corpses[0].queue_free()
	queue_free()


# --- Interne -------------------------------------------------------------------------------------

func _police() -> Police:
	return get_tree().get_first_node_in_group(&"police") as Police


## Percuté par une voiture lancée : mort (ragdoll) et délit si le joueur conduisait.
func _check_vehicle_hits() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Vehicle
		var vel := v.linear_velocity
		if vel.length_squared() < 16.0 or v.global_position.distance_squared_to(global_position) > 16.0:
			continue
		var l := v.to_local(global_position + Vector3.UP * 0.9)
		if absf(l.x) < 1.2 and absf(l.z) < 2.6 and l.y > -0.5 and l.y < 2.2:
			Sfx.play(get_parent(), &"hit", global_position, 0.0, 0.8)
			var police := _police()
			if v.driver != null and police != null:
				police.report(Police.Crime.COP_MURDER if tier >= 0 else Police.Crime.MURDER)
			die(vel * 0.9 + Vector3.UP * 3.5)
			return true
	return false


func _shoot() -> void:
	var t: Dictionary = GANG if gang else Police.TIERS[tier]
	var eye := global_position + Vector3.UP * 1.5
	var aim := target.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(eye, aim, 1, [get_rid(), target.get_rid()])
	_blind = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if _blind:
		return # pas de ligne de tir (mur, couverture) : il s'approche
	Sfx.play(get_parent(), &"shot", eye, -2.0, 1.1)
	var chance: float = t["accuracy"]
	if target.velocity.length() > 4.0:
		chance *= 0.6
	if target.in_cover:
		chance *= 0.4
	if randf() >= chance:
		return
	var damage: float = t["damage"]
	if target.vehicle != null:
		target.vehicle.apply_damage(damage, target.vehicle.global_position + Vector3(randf_range(-0.8, 0.8), 0.8, randf_range(-2.0, 2.0)), false)
		damage *= 0.3
	target.apply_damage(damage, aim)


## Rejoint le trottoir le plus proche (apparition, fin d'une fuite ou d'une poursuite).
func go_home() -> void:
	if state != State.IDLE:
		state = State.WALK
	_path = -1
	if city == null:
		return
	var l := city.to_local(global_position)
	var here := Vector2(l.x, l.z)
	var near := city.nearest_path(here)
	if city.path_point(near.y).distance_to(here) > 80.0:
		return # quai, place : il attend sur place
	_path = near.x
	_way = 1 if randf() < 0.5 else -1
	_at = near.y + (1 if _way > 0 else 0)


func _build_body() -> void:
	var look := HumanBody.random_look()
	if tier >= 0:
		var uniform: Color = Police.TIERS[tier]["uniform"]
		look = {"model": [["police", "police_gilet"].pick_random(), ["police", "police_gilet"].pick_random(), "bac", "assaut", "assaut"][tier], "beard": randf() * 0.6, "shaved": 0.8, "tint": {}}
		for cloth: String in ["elvs_male_shirt_tie_tucked1", "mindfront_male_trousers_2", "cortu_cargo_pants", "mindfront_patrol_cap", "mindfront_tactical_vest_male", "mindfront_knitted_sweater_01", "mrgreaterthan_m1_helmet"]:
			look["tint"][cloth] = uniform.darkened(0.0 if cloth.begins_with("elvs") else 0.45)
	elif gang:
		look = {"model": ["truand1", "truand2"].pick_random(), "beard": randf(), "shaved": 0.9, "tint": {"elvs_hooded_sweat_jacket1": Color(0.05, 0.05, 0.055)}}
	if hero >= 0:
		look = Heroes.LIST[hero]["look"]
	_human = HumanBody.create(look)
	if hero < 0:
		_human.scale = Vector3.ONE * randf_range(0.94, 1.05) # tailles variées
	add_child(_human)
	if tier >= 0 or gang:
		_human.add_gun()
