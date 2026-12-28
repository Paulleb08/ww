class_name Vehicle
extends VehicleBody3D
## Voiture (berline, citadine, SUV, utilitaire : modèles de tools/cars.py) à physique lourde (façon GTA IV) : propulsion, boîte auto 5 rapports + marche
## arrière, direction progressive, frein à main, roulis marqué, adhérence variable (pluie),
## dégâts localisés (carrosserie déformée, fumée moteur + perte de puissance, crevaisons).
## L'avant est +Z (convention VehicleBody3D), la gauche (côté conducteur) est +X.

const GEAR_RATIOS: Array[float] = [3.5, 2.1, 1.45, 1.1, 0.88]
const REVERSE_RATIO: float = 3.3
const FINAL_DRIVE: float = 3.7
const IDLE_RPM: float = 900.0
const REDLINE_RPM: float = 6800.0
const UPSHIFT_RPM: float = 6000.0
const DOWNSHIFT_RPM: float = 2600.0
const PEAK_TORQUE: float = 280.0 # N·m à 4200 tr/min
const SHIFT_TIME: float = 0.3 # coupure de couple pendant le passage
const WHEEL_RADIUS: float = 0.34
const MAX_BRAKE: float = 45.0 # impulsion max par roue et par tick
const HANDBRAKE: float = 70.0
const BASE_GRIP: float = 2.6
const DRAG: float = 0.42 # 0.5 · ρ · Cx · S
const ROLLING_RESISTANCE: float = 14.0
const IMPACT_THRESHOLD: float = 3.5 # m/s perdus en un tick = choc (un freinage max ≈ 0.12)
const BODY_SIZE: Vector3 = Vector3(1.8, 0.62, 4.3)

## Gabarits : rayon de roue, demi-voie, z des essieux (avant, arrière), boîte de collision, masse.
const KINDS: Dictionary = {
	&"berline": {"r": 0.335, "track": 0.78, "axles": Vector2(1.38, -1.36), "size": Vector3(1.8, 1.0, 4.45), "mass": 1450.0},
	&"citadine": {"r": 0.31, "track": 0.73, "axles": Vector2(1.24, -1.2), "size": Vector3(1.68, 1.05, 3.7), "mass": 1050.0},
	&"suv": {"r": 0.37, "track": 0.8, "axles": Vector2(1.38, -1.35), "size": Vector3(1.86, 1.2, 4.45), "mass": 1750.0},
	&"utilitaire": {"r": 0.345, "track": 0.84, "axles": Vector2(1.6, -1.5), "size": Vector3(1.92, 1.6, 5.1), "mass": 1950.0},
}
const GROUND: float = 0.05 # hauteur du sol dans le repère du véhicule, suspensions au repos

@export var kind: StringName = &"berline"
@export var paint: Color = Color(0.42, 0.44, 0.47)
## 1.0 = sec ; ~0.65 = chaussée mouillée (piloté par la météo au Jalon 2).
@export var grip: float = 1.0

var driver: Player
var ai: AIDriver # conducteur PNJ (circulation, police) ; null = garée ou conduite par le joueur
var gear: int = 1 # -1 = marche arrière
var rpm: float = IDLE_RPM
var engine_health: float = 100.0
var body_health: float = 100.0
var exploded: bool = false

var _wheels: Array[VehicleWheel3D] = []
var _punctured: Array[bool] = [false, false, false, false]
var _steer: float = 0.0
var _braking: bool = false
var _shift_timer: float = 0.0
var _prev_velocity: Vector3 = Vector3.ZERO
var _panels: Array[MeshInstance3D] = [] # caisse et détails, déformables
var _lights: MeshInstance3D
var _paint_mat: ShaderMaterial
var _smoke: CPUParticles3D
var _spray: CPUParticles3D
var _engine_audio: EngineAudio
var _fire: CPUParticles3D # top_level : les flammes montent même si la voiture est sur le toit
var _hearth: Vector3 # foyer, repère de la voiture
var _fuse: float = -1.0 # secondes avant l'explosion, une fois en feu
var _blame: bool = false # le joueur en est responsable


static func engine_torque(engine_rpm: float) -> float:
	var x := (engine_rpm - 4200.0) / 4200.0
	return PEAK_TORQUE * clampf(1.0 - 0.55 * x * x, 0.0, 1.0)


static func pick_gear(current: int, engine_rpm: float) -> int:
	if engine_rpm > UPSHIFT_RPM and current < GEAR_RATIOS.size():
		return current + 1
	if engine_rpm < DOWNSHIFT_RPM and current > 1:
		return current - 1
	return current


func _ready() -> void:
	add_to_group(&"vehicles")
	collision_layer = 2 # les piétons (couche 4) ne bloquent pas les voitures : collision gérée par proximité
	collision_mask = 1 | 2 | 8
	var spec: Dictionary = KINDS[kind]
	var radius: float = spec["r"]
	var box: Vector3 = spec["size"]
	mass = spec["mass"]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.45, 0.05) # assez haut pour un roulis visible
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	col.shape = shape
	col.position.y = 0.3 + box.y * 0.5
	add_child(col)
	_build_body()
	var axles: Vector2 = spec["axles"]
	for i: int in 4:
		var front := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var w := VehicleWheel3D.new()
		w.position = Vector3(float(spec["track"]) * side, 0.21 + radius, axles.x if front else axles.y)
		w.use_as_steering = front
		w.use_as_traction = not front
		w.wheel_radius = radius
		w.wheel_rest_length = 0.25
		w.suspension_travel = 0.22
		w.suspension_stiffness = 28.0 # souple : roulis et plongée au freinage
		w.suspension_max_force = 12000.0
		w.damping_compression = 1.7
		w.damping_relaxation = 2.3
		w.wheel_roll_influence = 0.2 # roulis visible sans tonneau au moindre virage serré
		w.wheel_friction_slip = BASE_GRIP
		add_child(w)
		var vis := ProcMesh.part(w, Assets.mesh("cars/" + kind, "roue"), Vector3.ZERO, null)
		vis.rotation.y = 0.0 if side > 0.0 else PI # face extérieure de la jante vers le dehors
		vis.visibility_range_end = 160.0
		_wheels.append(w)
	_smoke = _puffs(Vector3(0.0, 1.0, 1.7), 0.8, Color(0.22, 0.22, 0.22, 0.5))
	_spray = _puffs(Vector3(0.0, 0.2, -1.7), 1.0, Color(0.75, 0.77, 0.80, 0.30))
	_prev_velocity = linear_velocity


func _physics_process(delta: float) -> void:
	freeze = not World.solid(global_position) # garée dans un quartier déchargé : elle attend
	if freeze:
		return
	if _fire != null:
		_fire.global_position = to_global(_hearth)
	if _fuse > 0.0:
		_fuse -= delta
		if _fuse <= 0.0:
			explode()
	if linear_velocity.length_squared() > 25.0:
		World.ram(self)
	var throttle := 0.0
	var brake_input := 0.0
	var steer_input := 0.0
	var handbrake := false
	if driver != null:
		throttle = Input.get_action_strength(&"veh_accelerate")
		brake_input = Input.get_action_strength(&"veh_brake")
		steer_input = GameInput.shape_steer(Input.get_axis(&"veh_steer_right", &"veh_steer_left"))
		handbrake = Input.is_action_pressed(&"veh_handbrake")
	elif ai != null:
		throttle = ai.throttle
		brake_input = ai.brake
		steer_input = ai.steer
		handbrake = ai.handbrake
	_drive(delta, throttle, brake_input, steer_input, handbrake)
	_update_engine_audio(throttle)
	_detect_impact()
	_smoke.emitting = engine_health < 45.0 and not exploded
	var pace := linear_velocity.length()
	var sliding := pace > 5.0 and _wheels.any(func(w: VehicleWheel3D) -> bool: return w.is_in_contact() and w.get_skidinfo() < 0.35)
	_spray.emitting = sliding or (grip < 0.85 and pace > 12.0) # gomme brûlée, ou eau soulevée sur chaussée mouillée
	_lights.set_instance_shader_parameter(&"brake", 1.0 if _braking else 0.0)
	_smoke.color = Color(0.25, 0.25, 0.25) if engine_health < 15.0 else Color.WHITE


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


## Balle ou coup reçu : dégâts localisés (moteur à l'avant, pneu si l'impact est sur une roue).
func apply_damage(amount: float, at: Vector3, by_player: bool = true) -> void:
	body_health = maxf(body_health - amount * 0.5, 0.0)
	if to_local(at).z > 0.8:
		engine_health = maxf(engine_health - amount * 0.4, 0.0)
	for i: int in 4:
		if _wheels[i].global_position.distance_to(at) < WHEEL_RADIUS + 0.1:
			_puncture(i)
	if engine_health <= 0.0 or body_health <= 0.0:
		ignite(by_player)


## Prend feu (balles, souffle) ; explose quelques secondes plus tard. Un simple accident ne fait que casser le moteur.
func ignite(by_player: bool) -> void:
	if exploded or _fuse > 0.0:
		return
	_blame = by_player
	_fuse = randf_range(3.5, 5.5)
	_hearth = Vector3(0.0, 0.95, (KINDS[kind]["axles"] as Vector2).x)
	_burn()
	if ai != null:
		ai.flee()


func _burn() -> void:
	_fire = Blast.flames(self, Vector3.ZERO, 26, 1.3, 1.4)
	_fire.top_level = true
	_fire.global_position = to_global(_hearth)


func explode() -> void:
	if exploded:
		return
	exploded = true
	engine_health = 0.0
	body_health = 0.0
	if driver != null:
		driver.exit_vehicle()
	if ai != null:
		ai.queue_free()
		ai = null
	for i: int in 4:
		_puncture(i)
	for side: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(0.0, -0.9, 0.0), Vector3(-1.0, 0.0, 0.2), Vector3(1.0, 0.0, -0.3)]:
		_deform(side, 7.0)
	var char_mat := ProcMesh.material(Color(0.022, 0.02, 0.018), 0.95)
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = char_mat
	for n: Node in find_children("*", "Light3D", true, false):
		n.queue_free()
	var siren := get_node_or_null(^"Sirene") as AudioStreamPlayer3D
	if siren != null:
		siren.stop()
	if _fire == null:
		_burn()
	_hearth = Vector3(0.0, 0.7, 0.0)
	_fire.emission_sphere_radius = 1.1
	_fire.lifetime = 2.4
	get_tree().create_timer(28.0).timeout.connect(_fire.set_emitting.bind(false))
	World.explode(global_position + Vector3.UP * 0.6, _blame)


func _drive(delta: float, throttle: float, brake_input: float, steer_input: float, handbrake: bool) -> void:
	var speed := forward_speed()
	# LT à l'arrêt = marche arrière ; RT la quitte.
	if gear > 0 and speed < 0.8 and brake_input > 0.1 and throttle < 0.05:
		gear = -1
	elif gear < 0 and throttle > 0.1 and speed > -0.8:
		gear = 1
	var reversing := gear < 0
	var pedal := brake_input if reversing else throttle
	var brake_pedal := throttle if reversing else brake_input

	_braking = brake_pedal > 0.05 or handbrake

	var ratio := (REVERSE_RATIO if reversing else GEAR_RATIOS[gear - 1]) * FINAL_DRIVE
	var free_rpm := absf(speed) / WHEEL_RADIUS * 60.0 / TAU * ratio
	rpm = clampf(maxf(free_rpm, IDLE_RPM + pedal * 1800.0), IDLE_RPM, REDLINE_RPM) # patinage d'embrayage au démarrage
	if not reversing:
		var next := pick_gear(gear, free_rpm)
		if next != gear:
			gear = next
			_shift_timer = SHIFT_TIME
			if driver != null:
				GameInput.rumble(0.25, 0.0, 0.08)
	_shift_timer -= delta

	var power := 0.0 if engine_health <= 0.0 else lerpf(0.35, 1.0, engine_health / 100.0)
	var force := engine_torque(rpm) * ratio / WHEEL_RADIUS * pedal * power
	if free_rpm >= REDLINE_RPM or _shift_timer > 0.0:
		force *= 0.1
	if reversing:
		force = -force

	var parked := driver == null and ai == null
	var idle_brake := 8.0 if parked else (0.0 if pedal > 0.0 else 1.5) # frein de parking / frein moteur
	for i: int in 4:
		var w := _wheels[i]
		var slip := BASE_GRIP * grip
		w.engine_force = force * 0.5 if w.use_as_traction else 0.0
		w.brake = brake_pedal * MAX_BRAKE + idle_brake
		if handbrake and not w.use_as_steering:
			w.engine_force = 0.0
			w.brake = HANDBRAKE
			slip *= 0.45
		if _punctured[i]:
			slip *= 0.4
		w.wheel_friction_slip = slip

	# Direction lourde : angle max réduit avec la vitesse, braquage lent.
	var max_steer := lerpf(0.55, 0.14, clampf(absf(speed) / 40.0, 0.0, 1.0))
	_steer = move_toward(_steer, steer_input * max_steer, 1.6 * delta)
	steering = _steer

	var v := linear_velocity
	apply_central_force(-v * v.length() * DRAG - v * ROLLING_RESISTANCE)


func _detect_impact() -> void:
	var dv := _prev_velocity - linear_velocity
	_prev_velocity = linear_velocity
	var hit := dv.length()
	if hit < IMPACT_THRESHOLD:
		return
	var local := (global_basis.inverse() * dv).normalized() # côté de la carrosserie qui a encaissé
	if absf(local.y) > 0.75:
		return # réception de saut : encaissé par les suspensions
	var severity := hit - IMPACT_THRESHOLD
	body_health = maxf(body_health - severity * 2.5, 0.0)
	if local.z > 0.5:
		engine_health = maxf(engine_health - severity * 4.0, 0.0)
	elif absf(local.x) > 0.6 and severity > 4.0:
		var candidates: Array[int] = []
		for i: int in 4:
			if signf(_wheels[i].position.x) == signf(local.x):
				candidates.append(i)
		_puncture(candidates.pick_random())
	_deform(local, severity)
	Sfx.play(self, &"crash", global_position, linear_to_db(clampf(severity / 6.0, 0.25, 1.0)))
	if driver != null:
		GameInput.rumble(clampf(severity / 8.0, 0.2, 1.0), clampf(severity / 5.0, 0.3, 1.0), 0.3)


## Bruit moteur synthétisé seulement pour la voiture du joueur (coût CPU).
func _update_engine_audio(throttle: float) -> void:
	if driver != null and _engine_audio == null:
		_engine_audio = EngineAudio.new()
		_engine_audio.car = self
		add_child(_engine_audio)
	elif driver == null and _engine_audio != null:
		_engine_audio.queue_free()
		_engine_audio = null
	if _engine_audio != null:
		_engine_audio.throttle = throttle


func _puncture(i: int) -> void:
	if _punctured[i]:
		return
	_punctured[i] = true
	_wheels[i].wheel_radius = float(KINDS[kind]["r"]) * 0.82 # la caisse s'affaisse sur la jante


## Enfonce les sommets de la caisse et des garnitures autour du point d'impact, avec un froissement irrégulier.
func _deform(local_dir: Vector3, severity: float) -> void:
	var center := Vector3(0.0, 0.62, 0.0) + local_dir * BODY_SIZE * 0.6
	var depth := clampf(severity * 0.03, 0.02, 0.22)
	for mi: MeshInstance3D in _panels:
		var old := mi.mesh as ArrayMesh
		var m := ArrayMesh.new()
		for s: int in old.get_surface_count():
			var arrays := old.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i: int in verts.size():
				var falloff := 1.0 - verts[i].distance_to(center)
				if falloff > 0.0:
					var v := verts[i]
					var fold := sin(v.x * 23.0 + v.y * 31.0) * sin(v.z * 19.0 + v.y * 17.0)
					verts[i] = v - local_dir * depth * falloff * (1.0 + 0.5 * fold)
					normals[i] = (normals[i] + Vector3(fold, -fold, fold) * falloff * depth * 1.6).normalized()
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			m.surface_set_material(s, old.surface_get_material(s))
		mi.mesh = m


## Peinture de carrosserie pour un gabarit : atlas de joints et de saletés propre au modèle.
static func paint_material(model: StringName, color: Color, dirt: float) -> ShaderMaterial:
	return ProcMesh.shader_material("res://src/vehicles/car_paint.gdshader", {"paint": color, "dirt": dirt, "detail": load("res://assets/cars/%s_detail.png" % model)})


## Bande latérale des voitures de police.
func set_stripe(color: Color) -> void:
	_paint_mat.set_shader_parameter(&"stripe", color)
	_paint_mat.set_shader_parameter(&"stripe_on", 1.0)


## Plaque d'immatriculation tirée dans la planche de 16.
static func plate_material(index: int) -> StandardMaterial3D:
	var m := ProcMesh.material(Color.WHITE, 0.4)
	m.albedo_texture = Assets.tex("plaques_c")
	m.uv1_scale = Vector3(0.25, 0.25, 1.0)
	m.uv1_offset = Vector3((index % 4) * 0.25, floorf(index / 4.0) * 0.25, 0.0)
	return m


## Pose peinture et plaque sur les surfaces concernées d'une instance.
static func dress(mi: MeshInstance3D, body: Material, plate: Material) -> void:
	for s: int in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		var label := src.resource_name if src != null else ""
		if label == "paint":
			mi.set_surface_override_material(s, body)
		elif label == "plate":
			mi.set_surface_override_material(s, plate)


func _build_body() -> void:
	var body := paint_material(kind, paint, randf_range(0.2, 1.0))
	_paint_mat = body
	var plate := plate_material(randi() % 16)
	for part: String in ["caisse", "details", "habitacle"]:
		var mi := ProcMesh.part(self, Assets.mesh("cars/" + kind, part), Vector3(0.0, GROUND, 0.0), null)
		dress(mi, body, plate)
		if part == "habitacle":
			mi.visibility_range_end = 60.0
		else:
			_panels.append(mi)
	_lights = _panels[1]
	var nose: float = (KINDS[kind]["size"] as Vector3).z * 0.5
	for side: float in [-1.0, 1.0]:
		var beam := SpotLight3D.new() # phares, allumés avec l'éclairage public
		beam.position = Vector3(0.6 * side, 0.72, nose + 0.15)
		beam.rotation = Vector3(-0.07, PI, 0.0) # un SpotLight éclaire vers -Z ; l'avant est +Z
		beam.spot_range = 42.0
		beam.spot_angle = 30.0
		beam.spot_angle_attenuation = 1.6
		beam.light_energy = 9.0
		beam.light_specular = 0.08 # sinon le reflet des phares d'en face brûle la chaussée mouillée
		beam.light_volumetric_fog_energy = 1.2 # faisceau visible dans l'air humide
		beam.light_color = Color(1.0, 0.93, 0.82)
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 90.0
		beam.distance_fade_length = 30.0
		beam.visible = DayNight.lights_on
		beam.add_to_group(&"night_lights")
		add_child(beam)


## Bouffées de fumée : moteur touché, pneus qui glissent, gerbe d'eau.
func _puffs(at: Vector3, size: float, tint: Color) -> CPUParticles3D:
	var puffs := CPUParticles3D.new()
	puffs.position = at
	puffs.emitting = false
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puffs.emission_box_extents = Vector3(0.7, 0.05, 0.1)
	puffs.amount = 32
	puffs.lifetime = 1.8
	puffs.direction = Vector3.UP
	puffs.spread = 25.0
	puffs.initial_velocity_min = 0.6
	puffs.initial_velocity_max = 1.4
	puffs.gravity = Vector3(0.0, 0.8, 0.0)
	puffs.scale_amount_min = 0.6
	puffs.scale_amount_max = 1.8
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var soft := GradientTexture2D.new() # bouffée ronde aux bords fondus
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	mat.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	puffs.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, tint)
	ramp.set_color(1, Color(tint, 0.0))
	puffs.color_ramp = ramp
	add_child(puffs)
	return puffs
