class_name Pedestrian
extends CharacterBody3D
## Passant ou policier à pied. Civils : font le tour de leur pâté de maisons sur le trottoir,
## fuient les coups de feu. Policiers (tier 0-4) : courent vers le joueur, l'interpellent à 1 étoile,
## tirent à partir de 2 étoiles. Mort (balles ou voiture) : ragdoll physique, membres articulés.
## Truands de mission (`gang`) : armés, ignorent la panique, tirent dès qu'ils poursuivent le joueur.
## Héros au repos (`hero`) : se promène autour de son îlot, intouchable. IDLE : discute sur place.
## Les voitures ne collisionnent pas avec eux (couche 4) : le choc est détecté par proximité.

enum State { WALK, FLEE, CHASE, IDLE }

const WALK_SPEED: float = 1.4
const RUN_SPEED: float = 5.2
const HEAR_RANGE: float = 35.0
const FIRE_RANGE: float = 32.0
const CLOTHES: Array[Color] = [Color(0.12, 0.13, 0.16), Color(0.35, 0.3, 0.24), Color(0.45, 0.1, 0.1), Color(0.2, 0.28, 0.4),
	Color(0.5, 0.48, 0.44), Color(0.1, 0.25, 0.18), Color(0.6, 0.55, 0.3), Color(0.08, 0.08, 0.08)]
const GANG: Dictionary = {"accuracy": 0.3, "damage": 7.0}
const HAIR: Array[Color] = [Color(0.05, 0.04, 0.03), Color(0.18, 0.11, 0.06), Color(0.35, 0.24, 0.12), Color(0.55, 0.45, 0.3), Color(0.5, 0.5, 0.5)]
const TROUSERS: Array[Color] = [Color(0.13, 0.19, 0.31), Color(0.07, 0.09, 0.15), Color(0.08, 0.08, 0.08), Color(0.2, 0.17, 0.13), Color(0.13, 0.15, 0.17)]
const SKINS: Array[Color] = [Color(0.86, 0.7, 0.6), Color(0.72, 0.55, 0.42), Color(0.5, 0.36, 0.26), Color(0.32, 0.22, 0.16)]

var city: CityGenerator
var block: Vector2i
var tier: int = -1 # -1 = civil, sinon indice dans Police.TIERS
var gang: bool = false
var hero: int = -1 # indice dans Heroes.LIST quand le joueur incarne quelqu'un d'autre
var target: Player
var state: State = State.WALK
var health: float = 40.0

var _corners: PackedVector2Array = PackedVector2Array()
var _corner: int = 0
var _threat: Vector3 = Vector3.ZERO
var _flee_time: float = 0.0
var _fire_timer: float = 1.0
var _dead: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _human: HumanBody


func _ready() -> void:
	add_to_group(&"pedestrians")
	if tier >= 0:
		add_to_group(&"cops")
		health = Police.TIERS[tier]["health"]
	elif gang:
		health = 60.0
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(60.0)
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	col.shape = capsule
	col.position.y = 0.875
	add_child(col)
	_build_body()
	if city != null:
		_set_block(block)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if hero < 0 and _check_vehicle_hits():
		return
	var dir := Vector3.ZERO
	var speed := WALK_SPEED
	var aiming := false
	match state:
		State.WALK:
			if _corners.size() == 4:
				var goal := _corner_world(_corner)
				var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
				if flat.length() < 0.6:
					_corner = (_corner + 1) % 4
				dir = flat.normalized()
		State.FLEE:
			_flee_time -= delta
			dir = Vector3(global_position.x - _threat.x, 0.0, global_position.z - _threat.z).normalized()
			speed = RUN_SPEED
			if _flee_time <= 0.0:
				_rehome()
		State.CHASE:
			if not is_instance_valid(target) or target.dead:
				state = State.WALK
			else:
				var to := target.global_position - global_position
				to.y = 0.0
				var police := _police()
				var shooting := gang or (police != null and police.level >= 2)
				var keep := 8.0 if shooting else 1.1
				if to.length() > keep:
					dir = to.normalized()
					speed = RUN_SPEED * (0.6 if to.length() < keep + 4.0 else 1.0)
				rotation.y = atan2(-to.x, -to.z)
				if shooting and to.length() < FIRE_RANGE:
					aiming = true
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
		_rehome()


func apply_damage(amount: float, at: Vector3, by_player: bool = true) -> void:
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
		die((at - from).normalized() * 3.0 + Vector3.UP)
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
	Sfx.play(get_parent(), &"shot", eye, -2.0, 1.1)
	var q := PhysicsRayQueryParameters3D.create(eye, aim, 1, [get_rid(), target.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return # pas de ligne de tir (mur, couverture)
	var chance: float = t["accuracy"]
	if target.velocity.length() > 4.0:
		chance *= 0.6
	if target.in_cover:
		chance *= 0.4
	if randf() >= chance:
		return
	var damage: float = t["damage"]
	if target.vehicle != null:
		target.vehicle.apply_damage(damage, target.vehicle.global_position + Vector3(randf_range(-0.8, 0.8), 0.8, randf_range(-2.0, 2.0)))
		damage *= 0.3
	target.apply_damage(damage, aim)


func _set_block(b: Vector2i) -> void:
	block = b
	var r := city.block_rect(b.x, b.y).grow(-1.75) # milieu du trottoir
	_corners = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var best := INF
	for i: int in 4:
		var d := _corner_world(i).distance_squared_to(global_position)
		if d < best:
			best = d
			_corner = i


## Retour au pâté de maisons le plus proche après une fuite ou une poursuite.
func _rehome() -> void:
	state = State.WALK
	if city == null:
		return
	var l := city.to_local(global_position)
	var b := Vector2i(floori((l.x - city.ring - city.street) / city.pitch), floori((l.z - city.ring - city.street) / city.pitch))
	if hero >= 0 and not city.has_sidewalk(b.x, b.y):
		_corners.clear() # quai, place : il attend sur place
		return
	_set_block(b if city.has_sidewalk(b.x, b.y) else block)


func _corner_world(i: int) -> Vector3:
	return city.to_global(Vector3(_corners[i].x, 0.0, _corners[i].y))


func _build_body() -> void:
	var look := HumanBody.random_look()
	if tier >= 0:
		var uniform: Color = Police.TIERS[tier]["uniform"]
		look.merge({"female": false, "hair": "ras", "top": "uniforme", "bare": false, "leather": false, "belt": true,
			"hat": "police" if tier < 2 else "casquette", "hat_color": uniform.darkened(0.3), "top_color": uniform, "leg_color": uniform.darkened(0.35)}, true)
	elif gang: # blouson de cuir, jean
		look.merge({"female": false, "hair": "ras", "top": "blouson", "bare": false, "leather": true, "hat": "", "top_color": Color(0.06, 0.05, 0.05), "leg_color": TROUSERS[0]}, true)
	if hero >= 0:
		look = Heroes.LIST[hero]["look"]
	_human = HumanBody.create(look)
	if hero < 0:
		_human.scale = Vector3.ONE * randf_range(0.94, 1.05) # tailles variées
	add_child(_human)
	if tier >= 0 or gang:
		_human.add_gun()
