class_name Pedestrian
extends CharacterBody3D
## Passant ou policier à pied. Civils : font le tour de leur pâté de maisons sur le trottoir,
## fuient les coups de feu. Policiers (tier 0-4) : courent vers le joueur, l'interpellent à 1 étoile,
## tirent à partir de 2 étoiles. Mort (balles ou voiture) : ragdoll physique, membres articulés.
## Truands de mission (`gang`) : armés, ignorent la panique, tirent dès qu'ils poursuivent le joueur.
## Les voitures ne collisionnent pas avec eux (couche 4) : le choc est détecté par proximité.

enum State { WALK, FLEE, CHASE }

const WALK_SPEED: float = 1.4
const RUN_SPEED: float = 5.2
const HEAR_RANGE: float = 35.0
const FIRE_RANGE: float = 32.0
const CLOTHES: Array[Color] = [Color(0.12, 0.13, 0.16), Color(0.35, 0.3, 0.24), Color(0.45, 0.1, 0.1), Color(0.2, 0.28, 0.4),
	Color(0.5, 0.48, 0.44), Color(0.1, 0.25, 0.18), Color(0.6, 0.55, 0.3), Color(0.08, 0.08, 0.08)]
const GANG: Dictionary = {"accuracy": 0.3, "damage": 7.0}
const HAIR: Array[Color] = [Color(0.05, 0.04, 0.03), Color(0.18, 0.11, 0.06), Color(0.35, 0.24, 0.12), Color(0.55, 0.45, 0.3), Color(0.5, 0.5, 0.5)]
static var SHOE_MAT := ProcMesh.material(Color(0.06, 0.05, 0.05), 0.5)
const SKINS: Array[Color] = [Color(0.86, 0.7, 0.6), Color(0.72, 0.55, 0.42), Color(0.5, 0.36, 0.26), Color(0.32, 0.22, 0.16)]

var city: CityGenerator
var block: Vector2i
var tier: int = -1 # -1 = civil, sinon indice dans Police.TIERS
var gang: bool = false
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
var _walk_phase: float = 0.0
var _parts: Array[MeshInstance3D] = [] # torse, tête, bras G/D, jambes G/D (ordre du ragdoll)
var _torso: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []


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
	_walk_phase = randf() * TAU
	if city != null:
		_set_block(block)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _check_vehicle_hits():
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
	_animate(delta, speed if dir.length() > 0.1 else 0.0, aiming)


## Appelé par call_group à chaque tir du joueur.
func hear_shot(from: Vector3) -> void:
	if tier < 0 and not gang and not _dead and global_position.distance_to(from) < HEAR_RANGE:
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
	if _dead:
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


## Ragdoll : chaque membre devient un RigidBody3D, reliés au torse par des rotules à débattement limité.
func die(impulse: Vector3) -> void:
	if _dead:
		return
	_dead = true
	var corpse := Node3D.new()
	corpse.name = "Corps"
	get_parent().add_child(corpse)
	corpse.add_to_group(&"corpses")
	var masses: Array[float] = [32.0, 5.0, 4.0, 4.0, 10.0, 10.0]
	var bodies: Array[RigidBody3D] = []
	for i: int in _parts.size():
		var mi := _parts[i]
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 2 | 8
		rb.mass = masses[i]
		var cs := CollisionShape3D.new()
		if mi.mesh is SphereMesh:
			var sphere := SphereShape3D.new()
			sphere.radius = (mi.mesh as SphereMesh).radius
			cs.shape = sphere
		else:
			cs.shape = ProcMesh.box_shape(mi.mesh.get_aabb().size)
		rb.add_child(cs)
		var vis := MeshInstance3D.new()
		vis.mesh = mi.mesh
		vis.material_override = mi.material_override
		rb.add_child(vis)
		corpse.add_child(rb)
		rb.global_transform = mi.global_transform
		rb.linear_velocity = velocity + impulse * randf_range(0.8, 1.2)
		rb.angular_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		bodies.append(rb)
	var pivots: Array[Vector3] = [_torso.to_global(Vector3(0.0, 0.64, 0.0)), _arms[0].global_position, _arms[1].global_position,
		_legs[0].global_position, _legs[1].global_position]
	for i: int in 5:
		var joint := ConeTwistJoint3D.new()
		corpse.add_child(joint)
		joint.global_position = pivots[i]
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(70.0 if i > 0 else 40.0))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(30.0))
		joint.node_a = joint.get_path_to(bodies[0])
		joint.node_b = joint.get_path_to(bodies[i + 1])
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
	_set_block(b if city.has_sidewalk(b.x, b.y) else block)


func _corner_world(i: int) -> Vector3:
	return city.to_global(Vector3(_corners[i].x, 0.0, _corners[i].y))


func _build_body() -> void:
	var top: Color
	var legs: Color
	if tier >= 0:
		top = Police.TIERS[tier]["uniform"]
		legs = top.darkened(0.3)
	elif gang: # blouson de cuir, jean
		top = Color(0.07, 0.06, 0.06)
		legs = Color(0.12, 0.16, 0.25)
	else:
		top = CLOTHES.pick_random()
		legs = CLOTHES.pick_random().darkened(0.2)
	var top_mat := ProcMesh.material(top, 0.8)
	var legs_mat := ProcMesh.material(legs, 0.9)
	var skin_mat := ProcMesh.material(SKINS.pick_random(), 0.8)
	var s := randf_range(0.92, 1.06) # tailles variées
	var visual := Node3D.new()
	visual.scale = Vector3.ONE * s
	add_child(visual)
	_torso = Node3D.new()
	_torso.position.y = 0.92
	visual.add_child(_torso)
	_parts.append(ProcMesh.part(_torso, ProcMesh.torso(0.6, Vector2(0.22, 0.12), Vector2(0.17, 0.1)), Vector3(0.0, 0.32, 0.0), top_mat))
	var head := SphereMesh.new()
	head.radius = 0.12
	head.height = 0.26
	_parts.append(ProcMesh.part(_torso, head, Vector3(0.0, 0.76, 0.0), skin_mat))
	ProcMesh.part(_torso, ProcMesh.cylinder(0.05, 0.055, 0.1), Vector3(0.0, 0.64, 0.0), skin_mat) # cou
	var hair := SphereMesh.new()
	hair.radius = 0.128
	hair.height = 0.2
	ProcMesh.part(_torso, hair, Vector3(0.0, 0.81, 0.015), ProcMesh.material(HAIR.pick_random(), 0.9))
	for side: float in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.29 * side, 0.58, 0.0)
		_torso.add_child(shoulder)
		_parts.append(ProcMesh.part(shoulder, ProcMesh.capsule(0.06, 0.6), Vector3(0.0, -0.29, 0.0), top_mat))
		_arms.append(shoulder)
	for side: float in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(0.11 * side, 0.92, 0.0)
		visual.add_child(hip)
		_parts.append(ProcMesh.part(hip, ProcMesh.capsule(0.085, 0.9), Vector3(0.0, -0.45, 0.0), legs_mat))
		ProcMesh.part(hip, ProcMesh.box(Vector3(0.12, 0.08, 0.26)), Vector3(0.0, -0.88, -0.05), SHOE_MAT) # chaussure
		_legs.append(hip)
	if tier >= 0 or gang: # arme
		ProcMesh.part(_arms[1], ProcMesh.box(Vector3(0.06, 0.22, 0.12)), Vector3(0.0, -0.62, -0.05), ProcMesh.material(Color(0.05, 0.05, 0.05), 0.4, 0.6))


func _animate(delta: float, speed: float, aiming: bool) -> void:
	var swing := clampf(speed / RUN_SPEED, 0.0, 1.0) * 0.9
	_walk_phase += delta * (3.0 + speed * 1.6)
	for i: int in 2:
		var a := sin(_walk_phase + PI * i) * swing
		_legs[i].rotation.x = a
		_arms[i].rotation.x = -a * 0.8
	if aiming:
		_arms[1].rotation.x = PI / 2.0
		_arms[0].rotation.x = PI / 2.0 * 0.8
	elif state == State.FLEE:
		_arms[0].rotation.x = -2.6 # bras levés, panique
		_arms[1].rotation.x = -2.6
