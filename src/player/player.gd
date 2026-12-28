class_name Player
extends CharacterBody3D
## Le héros courant (Heroes.LIST) à pied : marche/course analogique, sprint, franchissement, couverture, visée à l'épaule,
## tir hitscan, rechargement, sélection d'arme, entrée/sortie de véhicule. Avant = -Z.

const WALK_SPEED: float = 1.8
const RUN_SPEED: float = 4.2
const SPRINT_SPEED: float = 6.8
const AIM_SPEED: float = 2.2
const COVER_SPEED: float = 1.6
const ACCEL: float = 14.0
signal died

const ENTER_RANGE: float = 3.5
const MAX_EXIT_SPEED: float = 6.0 # m/s

const WEAPONS: Array[Dictionary] = [
	{"name": "Poings", "damage": 15.0, "rate": 0.45, "mag": 0, "reserve": 0, "reload": 0.0, "range": 1.8, "spread": 0.0, "pellets": 1, "impulse": 60.0, "auto": false, "rumble": 0.2},
	{"name": "Pistolet", "damage": 25.0, "rate": 0.22, "mag": 15, "reserve": 60, "reload": 1.3, "range": 90.0, "spread": 0.012, "pellets": 1, "impulse": 12.0, "auto": false, "rumble": 0.35},
	{"name": "Pistolet-mitrailleur", "damage": 14.0, "rate": 0.08, "mag": 30, "reserve": 120, "reload": 1.8, "range": 70.0, "spread": 0.03, "pellets": 1, "impulse": 8.0, "auto": true, "rumble": 0.25},
	{"name": "Fusil à pompe", "damage": 12.0, "rate": 0.9, "mag": 6, "reserve": 24, "reload": 2.4, "range": 25.0, "spread": 0.08, "pellets": 8, "impulse": 6.0, "auto": false, "rumble": 0.8},
	{"name": "Grenade", "damage": 0.0, "rate": 0.8, "mag": 1, "reserve": 5, "reload": 0.7, "range": 0.0, "spread": 0.0, "pellets": 0, "impulse": 0.0, "auto": false, "rumble": 0.1, "throw": 15.0},
]

var hero: int = 0
var frozen: bool = false # changement de personnage en cours : ni commandes ni dégâts
var rig: CameraRig
var radio: Radio
var vehicle: Vehicle
var health: float = 100.0
var armor: float = 0.0
var dead: bool = false
var weapon_index: int = 1
var mag: PackedInt32Array = PackedInt32Array()
var reserve: PackedInt32Array = PackedInt32Array()
var aiming: bool = false
var in_cover: bool = false
var phone_open: bool = false # A/B/X/croix servent au téléphone : actions à pied suspendues

var _cover_normal: Vector3 = Vector3.ZERO
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _flash_timer: float = 0.0
var _vaulting: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _shape: CollisionShape3D
var _human: HumanBody
var _flash: OmniLight3D
var _hit_cooldown: float = 0.0
var _kits: Dictionary = {} # héros -> armes et gilet au moment où on l'a quitté


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"needs_ground")
	collision_mask = 1 | 2 | 4 # décor, véhicules, passants
	floor_max_angle = deg_to_rad(68.0) # monte les bordures de trottoir (15 cm) sans saut
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	_shape.shape = capsule
	_shape.position.y = 0.9
	add_child(_shape)
	become(hero)


func _physics_process(delta: float) -> void:
	_fire_cooldown -= delta
	_flash_timer -= delta
	_flash.visible = _flash_timer > 0.0
	if dead or frozen:
		return
	if vehicle != null:
		_drive_controls()
		return
	if _vaulting:
		return
	_check_vehicle_hits(delta)
	_update_reload(delta)
	if phone_open:
		aiming = false
		rig.aiming = false
		_move(delta)
		_animate(delta)
		return
	if Input.is_action_just_pressed(&"interact") and _try_enter_vehicle():
		return
	if Input.is_action_just_pressed(&"weapon_next"):
		_select_weapon(1)
	elif Input.is_action_just_pressed(&"weapon_prev"):
		_select_weapon(-1)
	if Input.is_action_just_pressed(&"reload"):
		_start_reload()
	if Input.is_action_just_pressed(&"cover"):
		_toggle_cover()
	aiming = Input.is_action_pressed(&"aim")
	rig.aiming = aiming
	var automatic: bool = WEAPONS[weapon_index]["auto"]
	if Input.is_action_pressed(&"fire") if automatic else Input.is_action_just_pressed(&"fire"):
		_try_fire()
	_move(delta)
	_animate(delta)


# --- Déplacement ---------------------------------------------------------------------------------

func _move(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var forward := Vector3(-sin(rig.yaw), 0.0, -cos(rig.yaw))
	var right := Vector3(cos(rig.yaw), 0.0, -sin(rig.yaw))
	var dir := right * input.x - forward * input.y # longueur = déflexion du stick (analogique)
	var speed := RUN_SPEED if input.length() > 0.6 else WALK_SPEED
	if aiming:
		speed = AIM_SPEED
	elif Input.is_action_pressed(&"sprint") and not phone_open:
		speed = SPRINT_SPEED
	if in_cover:
		var tangent := _cover_normal.cross(Vector3.UP)
		dir = tangent * dir.dot(tangent)
		speed = COVER_SPEED
		if _probe(Vector3.UP * 0.9, -_cover_normal, 0.8).is_empty():
			in_cover = false # bout du mur

	velocity.x = move_toward(velocity.x, dir.x * speed, ACCEL * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, ACCEL * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if Input.is_action_just_pressed(&"sprint") and not phone_open and is_on_floor() and dir.length() > 0.3 and _try_vault(dir.normalized()):
		return
	move_and_slide()

	if aiming:
		rotation.y = rig.yaw
	elif in_cover:
		rotation.y = lerp_angle(rotation.y, atan2(_cover_normal.x, _cover_normal.z), 10.0 * delta)
	elif dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)


## A face à un obstacle bas (genou touché, poitrine libre) : on passe par-dessus.
func _try_vault(dir: Vector3) -> bool:
	var low := _probe(Vector3.UP * 0.5, dir, 1.0)
	if low.is_empty() or not _probe(Vector3.UP * 1.6, dir, 1.2).is_empty():
		return false
	var space := get_world_3d().direct_space_state
	var from: Vector3 = (low["position"] as Vector3) + dir * 0.3 + Vector3.UP * 1.6
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6))
	if top.is_empty():
		return false
	var top_pos: Vector3 = top["position"]
	_vaulting = true
	in_cover = false
	velocity = Vector3.ZERO
	_shape.disabled = true
	var tw := create_tween()
	tw.tween_property(self, "global_position", top_pos + Vector3.UP * 0.05, 0.22)
	tw.tween_property(self, "global_position", top_pos + dir * 1.0, 0.25)
	tw.tween_callback(_end_vault)
	return true


func _end_vault() -> void:
	_vaulting = false
	_shape.disabled = false


func _toggle_cover() -> void:
	if in_cover:
		in_cover = false
		return
	var hit := _probe(Vector3.UP * 0.9, -global_basis.z, 1.6)
	if hit.is_empty() or not hit["collider"] is PhysicsBody3D:
		return
	var n: Vector3 = hit["normal"]
	if absf(n.y) > 0.3:
		return
	_cover_normal = Vector3(n.x, 0.0, n.z).normalized()
	var p: Vector3 = (hit["position"] as Vector3) + _cover_normal * 0.4
	global_position = Vector3(p.x, global_position.y, p.z)
	velocity = Vector3.ZERO
	in_cover = true


func _probe(offset: Vector3, dir: Vector3, length: float) -> Dictionary:
	var from := global_position + offset
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * length, 0xFFFFFFFF, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


# --- Armes ---------------------------------------------------------------------------------------

func _select_weapon(step: int) -> void:
	weapon_index = wrapi(weapon_index + step, 0, WEAPONS.size())
	_reload_timer = 0.0


func _start_reload() -> void:
	var cap: int = WEAPONS[weapon_index]["mag"]
	if cap == 0 or _reload_timer > 0.0 or mag[weapon_index] == cap or reserve[weapon_index] == 0:
		return
	_reload_timer = WEAPONS[weapon_index]["reload"]


func _update_reload(delta: float) -> void:
	if _reload_timer <= 0.0:
		return
	_reload_timer -= delta
	if _reload_timer <= 0.0:
		var cap: int = WEAPONS[weapon_index]["mag"]
		var take := mini(cap - mag[weapon_index], reserve[weapon_index])
		mag[weapon_index] += take
		reserve[weapon_index] -= take


func _try_fire() -> void:
	if _fire_cooldown > 0.0 or _reload_timer > 0.0:
		return
	var w: Dictionary = WEAPONS[weapon_index]
	var melee: bool = w["mag"] == 0
	if not melee:
		if mag[weapon_index] == 0:
			_start_reload()
			return
		mag[weapon_index] -= 1
		if w.has("throw"):
			_fire_cooldown = w["rate"]
			_throw(w["throw"])
			return
		_flash_timer = 0.05
		Sfx.play(get_parent(), &"shot", global_position + Vector3.UP * 1.4, 0.0, 1.25 if weapon_index == 2 else (0.8 if weapon_index == 3 else 1.0))
		get_tree().call_group(&"pedestrians", &"hear_shot", global_position)
		_report(Police.Crime.SHOTS)
	_fire_cooldown = w["rate"]
	# Tir depuis la caméra (le réticule est au centre de l'écran), coup de poing depuis le torse.
	var origin := global_position + Vector3.UP * 1.4 if melee else rig.camera.global_position
	var aim_dir := -global_basis.z if melee else -rig.camera.global_basis.z
	var spread: float = w["spread"] * (0.4 if aiming else 1.0)
	var space := get_world_3d().direct_space_state
	for i: int in int(w["pellets"]):
		var dir := (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * float(w["range"]), 0xFFFFFFFF, [get_rid()])
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			_apply_hit(hit, dir, w["damage"], w["impulse"])
	var kick: float = w["rumble"]
	GameInput.rumble(kick * 0.5, kick, 0.08)


## Grenade : lancée vers le réticule, rebondit, explose après 2,6 s.
func _throw(speed: float) -> void:
	var ball := RigidBody3D.new()
	ball.collision_layer = 8
	ball.collision_mask = 1 | 2 | 8
	ball.mass = 0.4
	ball.angular_damp = 2.0
	ball.continuous_cd = true
	ProcMesh.add_shape(ball, ProcMesh.box_shape(Vector3(0.09, 0.12, 0.09)), Transform3D.IDENTITY)
	ProcMesh.part(ball, ProcMesh.box(Vector3(0.075, 0.12, 0.075)), Vector3.ZERO, ProcMesh.material(Color(0.05, 0.065, 0.035), 0.6))
	ProcMesh.part(ball, ProcMesh.box(Vector3(0.03, 0.05, 0.03)), Vector3.UP * 0.08, ProcMesh.material(Color(0.3, 0.3, 0.28), 0.4))
	get_parent().add_child(ball)
	ball.global_position = global_position + Vector3.UP * 1.55 - global_basis.z * 0.5
	ball.linear_velocity = velocity + (-rig.camera.global_basis.z + Vector3.UP * 0.28).normalized() * speed
	ball.angular_velocity = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
	get_tree().create_timer(2.6, false, true).timeout.connect(func() -> void:
		World.explode(ball.global_position, true)
		ball.queue_free())


func _apply_hit(hit: Dictionary, dir: Vector3, damage: float, impulse: float) -> void:
	var collider: Object = hit["collider"]
	var pos: Vector3 = hit["position"]
	if collider is StaticBody3D:
		collider = World.wake(pos, collider)
	if collider.has_method(&"apply_damage"):
		collider.call(&"apply_damage", damage, pos)
	if collider is RigidBody3D:
		var body := collider as RigidBody3D
		body.apply_impulse(dir * impulse, pos - body.global_position)


func _report(crime: Police.Crime) -> void:
	var police := get_tree().get_first_node_in_group(&"police") as Police
	if police != null:
		police.report(crime)


# --- Santé ---------------------------------------------------------------------------------------

## Balle ou choc : le gilet pare-balles encaisse d'abord.
func apply_damage(amount: float, _at: Vector3 = Vector3.ZERO) -> void:
	if dead or frozen:
		return
	var absorbed := minf(armor, amount * 0.7)
	armor -= absorbed
	health = maxf(health - (amount - absorbed), 0.0)
	GameInput.rumble(0.5, 0.7, 0.15)
	if health <= 0.0:
		dead = true
		died.emit()


## Réapparition (hôpital, commissariat) : santé pleine, à pied.
func revive(at: Vector3) -> void:
	if vehicle != null:
		exit_vehicle()
	dead = false
	health = 100.0
	global_position = at
	velocity = Vector3.ZERO


## Les voitures lancées traversent la capsule du joueur (exception de collision) et le renversent :
## sinon un VehicleBody3D buterait contre lui comme contre un mur.
func _check_vehicle_hits(delta: float) -> void:
	_hit_cooldown -= delta
	for node: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Vehicle
		var speed := v.linear_velocity.length()
		var near := v.global_position.distance_squared_to(global_position) < 49.0
		if speed > 3.0 and near:
			add_collision_exception_with(v)
		else:
			remove_collision_exception_with(v)
			continue
		var l := v.to_local(global_position + Vector3.UP * 0.9)
		if _hit_cooldown <= 0.0 and absf(l.x) < 1.2 and absf(l.z) < 2.6 and l.y > -0.5 and l.y < 2.2:
			_hit_cooldown = 1.0
			in_cover = false
			velocity = v.linear_velocity * 0.8 + Vector3.UP * 4.0
			Sfx.play(get_parent(), &"hit", global_position, 0.0, 0.8)
			apply_damage((speed - 3.0) * 6.0)


# --- Véhicules -----------------------------------------------------------------------------------

func _try_enter_vehicle() -> bool:
	var best: Vehicle = null
	var best_dist := ENTER_RANGE
	for node: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Vehicle
		var d := global_position.distance_to(v.global_position)
		if d < best_dist and v.driver == null and not v.exploded:
			best = v
			best_dist = d
	if best == null:
		best = World.wake(global_position, null, ENTER_RANGE) as Vehicle # voiture garée le long du trottoir
	if best == null:
		return false
	if best.ai != null: # conducteur PNJ : car-jacking
		get_tree().call_group(&"traffic", &"carjacked", best)
	enter_vehicle(best)
	return true


func enter_vehicle(v: Vehicle) -> void:
	vehicle = v
	v.driver = self
	in_cover = false
	aiming = false
	rig.aiming = false
	velocity = Vector3.ZERO
	visible = false
	_shape.disabled = true
	rig.set_target(v, v)
	if radio != null:
		radio.tune(randi_range(0, Radio.STATIONS.size() - 1)) # une station au hasard, comme on la trouve


func exit_vehicle() -> void:
	var v := vehicle
	v.driver = null
	vehicle = null
	global_position = v.global_position + v.global_basis.x * 1.5 + Vector3.UP * 0.2 # portière conducteur (gauche)
	rotation = Vector3(0.0, v.global_rotation.y + PI, 0.0)
	visible = true
	_shape.disabled = false
	rig.set_target(self)
	if radio != null:
		radio.tune(-1)


func _drive_controls() -> void:
	global_position = vehicle.global_position
	if Input.is_action_just_pressed(&"interact") and absf(vehicle.forward_speed()) < MAX_EXIT_SPEED:
		exit_vehicle()
	elif Input.is_action_just_pressed(&"veh_cinecam"):
		rig.toggle_cinematic()
	elif Input.is_action_just_pressed(&"veh_radio") and radio != null:
		radio.next_station()


# --- Corps articulé procédural -------------------------------------------------------------------

## Le joueur devient le héros `i` : on range les armes de l'un et on reprend celles de l'autre.
func become(i: int) -> void:
	if _human != null:
		_kits[hero] = [mag, reserve, weapon_index, armor]
		remove_child(_human)
		_human.queue_free()
	hero = i
	health = 100.0
	velocity = Vector3.ZERO
	in_cover = false
	_reload_timer = 0.0
	if _kits.has(i):
		mag = _kits[i][0]
		reserve = _kits[i][1]
		weapon_index = _kits[i][2]
		armor = _kits[i][3]
	else:
		mag = PackedInt32Array()
		reserve = PackedInt32Array()
		for w: Dictionary in WEAPONS:
			mag.append(w["mag"])
			reserve.append(w["reserve"])
		weapon_index = Heroes.LIST[i]["weapon"]
		armor = 0.0
	_build_body()


func _build_body() -> void:
	_human = HumanBody.create(Heroes.LIST[hero]["look"])
	add_child(_human)
	_human.add_gun()
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.omni_range = 4.0
	_flash.light_energy = 3.0
	_flash.position = Vector3(0.0, 0.0, 0.0)
	_human.hand.add_child(_flash)


func _animate(delta: float) -> void:
	_human.hand.get_child(0).visible = aiming # arme rangée hors visée
	_human.pose(delta, Vector2(velocity.x, velocity.z).length(), rig.pitch if aiming else NAN, in_cover and not aiming)
