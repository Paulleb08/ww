class_name Vehicle
extends VehicleBody3D
## Berline procédurale à physique lourde (façon GTA IV) : propulsion, boîte auto 5 rapports + marche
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

@export var paint: Color = Color(0.42, 0.44, 0.47)
## 1.0 = sec ; ~0.65 = chaussée mouillée (piloté par la météo au Jalon 2).
@export var grip: float = 1.0

var driver: Player
var ai: AIDriver # conducteur PNJ (circulation, police) ; null = garée ou conduite par le joueur
var gear: int = 1 # -1 = marche arrière
var rpm: float = IDLE_RPM
var engine_health: float = 100.0
var body_health: float = 100.0

var _wheels: Array[VehicleWheel3D] = []
var _punctured: Array[bool] = [false, false, false, false]
var _steer: float = 0.0
var _shift_timer: float = 0.0
var _prev_velocity: Vector3 = Vector3.ZERO
var _body_mesh: MeshInstance3D
var _body_arrays: Array = []
var _smoke: CPUParticles3D
var _engine_audio: EngineAudio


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
	mass = 1450.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.45, 0.05) # assez haut pour un roulis visible
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(BODY_SIZE.x, 1.0, BODY_SIZE.z)
	col.shape = shape
	col.position.y = 0.8
	add_child(col)
	_build_body()
	var tyre_mat := ProcMesh.material(Color(0.05, 0.05, 0.05), 0.85)
	var rim_mat := ProcMesh.material(Color(0.7, 0.7, 0.72), 0.25, 0.9)
	var rim := ProcMesh.cylinder(0.21, 0.21, 0.25)
	for i: int in 4:
		var front := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var w := VehicleWheel3D.new()
		w.position = Vector3(0.82 * side, 0.55, 1.35 if front else -1.35)
		w.use_as_steering = front
		w.use_as_traction = not front
		w.wheel_radius = WHEEL_RADIUS
		w.wheel_rest_length = 0.25
		w.suspension_travel = 0.22
		w.suspension_stiffness = 28.0 # souple : roulis et plongée au freinage
		w.suspension_max_force = 12000.0
		w.damping_compression = 1.7
		w.damping_relaxation = 2.3
		w.wheel_roll_influence = 0.2 # roulis visible sans tonneau au moindre virage serré
		w.wheel_friction_slip = BASE_GRIP
		add_child(w)
		var cyl := CylinderMesh.new()
		cyl.top_radius = WHEEL_RADIUS
		cyl.bottom_radius = WHEEL_RADIUS
		cyl.height = 0.24
		ProcMesh.part(w, cyl, Vector3.ZERO, tyre_mat).rotation.z = PI / 2.0
		ProcMesh.part(w, rim, Vector3.ZERO, rim_mat).rotation.z = PI / 2.0 # jante alu
		var hub := ProcMesh.part(w, ProcMesh.cylinder(0.06, 0.06, 0.27), Vector3.ZERO, tyre_mat)
		hub.rotation.z = PI / 2.0
		for k: int in 5: # rayons, sur la face extérieure
			var spoke := ProcMesh.part(w, ProcMesh.box(Vector3(0.03, 0.3, 0.045)), Vector3(0.12 * side, 0.0, 0.0), rim_mat)
			spoke.rotation.x = TAU * k / 5.0
		_wheels.append(w)
	_build_smoke()
	_prev_velocity = linear_velocity


func _physics_process(delta: float) -> void:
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
	_smoke.emitting = engine_health < 45.0
	_smoke.color = Color(0.25, 0.25, 0.25) if engine_health < 15.0 else Color.WHITE


func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)


## Balle ou coup reçu : dégâts localisés (moteur à l'avant, pneu si l'impact est sur une roue).
func apply_damage(amount: float, at: Vector3) -> void:
	body_health = maxf(body_health - amount * 0.5, 0.0)
	if to_local(at).z > 0.8:
		engine_health = maxf(engine_health - amount * 0.4, 0.0)
	for i: int in 4:
		if _wheels[i].global_position.distance_to(at) < WHEEL_RADIUS + 0.1:
			_puncture(i)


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
	_wheels[i].wheel_radius = WHEEL_RADIUS * 0.82 # la caisse s'affaisse sur la jante


## Enfonce les sommets de la carrosserie autour du point d'impact.
func _deform(local_dir: Vector3, severity: float) -> void:
	# shortcut: normales non recalculées après déformation ; passer par SurfaceTool.generate_normals si l'éclairage gêne.
	var verts: PackedVector3Array = _body_arrays[Mesh.ARRAY_VERTEX]
	var center := local_dir * BODY_SIZE * 0.6
	var depth := clampf(severity * 0.03, 0.02, 0.22)
	for i: int in verts.size():
		var falloff := 1.0 - verts[i].distance_to(center)
		if falloff > 0.0:
			verts[i] -= local_dir * depth * falloff
	_body_arrays[Mesh.ARRAY_VERTEX] = verts
	_rebuild_body()


## Profil de berline, de l'arrière (-Z) à l'avant (+Z) : [z, bas, ceinture, dessus,
## demi-largeur à la ceinture, demi-largeur du dessus]. Coordonnées du véhicule.
const PROFILE: Array = [
	[-2.16, 0.42, 0.78, 0.82, 0.8, 0.74],
	[-2.08, 0.34, 0.88, 0.93, 0.87, 0.82],
	[-1.7, 0.32, 0.92, 0.98, 0.9, 0.86],
	[-1.25, 0.32, 0.93, 1.0, 0.9, 0.8],
	[-0.6, 0.32, 0.93, 1.42, 0.9, 0.67],
	[-0.1, 0.32, 0.93, 1.43, 0.9, 0.67],
	[0.0, 0.32, 0.93, 1.43, 0.9, 0.67],
	[0.45, 0.32, 0.93, 1.43, 0.9, 0.67],
	[1.2, 0.32, 0.93, 0.99, 0.9, 0.8],
	[1.8, 0.33, 0.88, 0.92, 0.89, 0.84],
	[2.1, 0.36, 0.78, 0.82, 0.86, 0.8],
	[2.17, 0.44, 0.7, 0.74, 0.8, 0.74],
]
const PILLAR: Vector2 = Vector2(-0.1, 0.0) # montant central entre ces deux z
const ARCH_Z: Array[float] = [-1.35, 1.35] # passages de roue (centres des roues)
const ARCH_Y: float = 0.38
const ARCH_R: float = 0.43


## Section interpolée du profil à la position z.
static func section(z: float) -> PackedFloat32Array:
	for i: int in PROFILE.size() - 1:
		var a := PackedFloat32Array(PROFILE[i])
		var b := PackedFloat32Array(PROFILE[i + 1])
		if z <= b[0] or i == PROFILE.size() - 2:
			var t := clampf((z - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			var out := PackedFloat32Array()
			for k: int in 6:
				out.append(lerpf(a[k], b[k], t))
			out[0] = z
			return out
	return PackedFloat32Array(PROFILE[0])


## Bas de caisse découpé en arc au-dessus de chaque roue.
static func arch_bottom(z: float, base: float) -> float:
	for zc: float in ARCH_Z:
		var d := absf(z - zc)
		if d < ARCH_R:
			return maxf(base, ARCH_Y + sqrt(ARCH_R * ARCH_R - d * d) - 0.16)
	return base


## Carrosserie lissée d'une seule pièce (pour la déformation), relative au point (0, 0.62, 0).
static func body_arrays() -> Array:
	var zs: Array[float] = []
	for raw: Array in PROFILE:
		zs.append(float(raw[0]))
	for zc: float in ARCH_Z:
		for k: int in 9:
			zs.append(zc - cos(PI * k / 8.0) * ARCH_R * 0.999)
	zs.sort()
	var secs: Array[PackedFloat32Array] = []
	for z: float in zs:
		var p := section(z)
		p[1] = arch_bottom(z, p[1])
		secs.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for p: PackedFloat32Array in secs:
		var y0 := p[1] - 0.62
		var hw := p[4]
		var low := y0 + 0.16 # haut du bas de caisse (remonté en arc au-dessus des roues)
		rings.append(PackedVector3Array([
			Vector3(-hw * 0.96, y0, p[0]), Vector3(-hw, low, p[0]), Vector3(-hw, p[2] - 0.62, p[0]), Vector3(-p[5], p[3] - 0.62, p[0]),
			Vector3(p[5], p[3] - 0.62, p[0]), Vector3(hw, p[2] - 0.62, p[0]), Vector3(hw, low, p[0]), Vector3(hw * 0.96, y0, p[0])]))
	for i: int in rings.size() - 1:
		var a := secs[i]
		var b := secs[i + 1]
		var cabin := a[3] - a[2] > 0.2 and b[3] - b[2] > 0.2
		var steep := absf(b[3] - a[3]) / maxf(b[0] - a[0], 0.01) > 0.35
		var pillar := a[0] >= PILLAR.x - 0.001 and b[0] <= PILLAR.y + 0.001
		for k: int in 8:
			var mask := Color(0.0, 0.0, 0.0) # peinture
			if k == 0 or k == 6 or k == 7:
				mask = Color(0.0, 1.0, 0.0) # bas de caisse, dessous, intérieur des passages de roue
			elif (k == 2 or k == 4) and cabin:
				mask = Color(0.0, 1.0, 0.0) if pillar else Color(1.0, 0.0, 0.0)
			elif k == 3 and steep:
				mask = Color(1.0, 0.0, 0.0) # pare-brise, lunette
			_quad(st, rings[i][k], rings[i][(k + 1) % 8], rings[i + 1][(k + 1) % 8], rings[i + 1][k], mask)
	for e: int in [0, rings.size() - 1]: # faces avant et arrière (pare-chocs)
		var ring := rings[e]
		var center := Vector3.ZERO
		for v: Vector3 in ring:
			center += v / ring.size()
		for k: int in 8:
			st.set_color(Color(0.0, 1.0, 0.0) if k == 0 or k > 5 else Color(0.0, 0.0, 0.0))
			st.add_vertex(center) # orientées vers l'extérieur (-Z derrière, +Z devant)
			st.add_vertex(ring[(k + 1) % 8] if e == 0 else ring[k])
			st.add_vertex(ring[k] if e == 0 else ring[(k + 1) % 8])
	st.index() # fusionne les sommets identiques : lissage, arêtes vives entre peinture et vitres
	st.generate_normals()
	return st.commit_to_arrays()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, mask: Color) -> void:
	st.set_color(mask)
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


func _build_body() -> void:
	_body_arrays = body_arrays()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/vehicles/car_paint.gdshader") as Shader
	mat.set_shader_parameter(&"paint", paint)
	_body_mesh = ProcMesh.part(self, null, Vector3(0.0, 0.62, 0.0), mat)
	_rebuild_body()
	var black := ProcMesh.material(Color(0.03, 0.03, 0.03), 0.5)
	var chrome := ProcMesh.material(Color(0.8, 0.8, 0.8), 0.2, 1.0)
	var plate := ProcMesh.material(Color(0.92, 0.92, 0.9), 0.4)
	var eu := ProcMesh.material(Color(0.05, 0.15, 0.6), 0.4)
	ProcMesh.part(self, ProcMesh.box(Vector3(1.0, 0.14, 0.04)), Vector3(0.0, 0.6, 2.16), black) # calandre
	for zf: float in [-1.0, 1.0]: # plaques françaises (bande bleue à gauche)
		var z := 2.2 * zf
		var y := 0.5 if zf > 0.0 else 0.62
		ProcMesh.part(self, ProcMesh.box(Vector3(0.52, 0.11, 0.02)), Vector3(0.0, y, z), plate)
		ProcMesh.part(self, ProcMesh.box(Vector3(0.05, 0.11, 0.025)), Vector3(0.235 * zf, y, z), eu)
	ProcMesh.part(self, ProcMesh.cylinder(0.035, 0.035, 0.25), Vector3(-0.5, 0.33, -2.1), chrome).rotation.x = PI / 2.0 # échappement
	for side: float in [-1.0, 1.0]:
		ProcMesh.part(self, ProcMesh.box(Vector3(0.2, 0.11, 0.09)), Vector3(0.97 * side, 1.0, 1.05), black) # rétroviseurs
		ProcMesh.part(self, ProcMesh.box(Vector3(0.05, 0.12, 0.08)), Vector3(0.9 * side, 0.96, 1.08), black)
		for z: float in [0.65, -0.55]: # poignées de portières
			ProcMesh.part(self, ProcMesh.box(Vector3(0.025, 0.035, 0.18)), Vector3(0.905 * side, 0.86, z), chrome)
	var head := ProcMesh.material(Color(1.0, 0.95, 0.8), 0.2, 0.0, 2.0)
	var tail := ProcMesh.material(Color(0.8, 0.05, 0.05), 0.3, 0.0, 1.5)
	for side: float in [-1.0, 1.0]:
		ProcMesh.part(self, ProcMesh.box(Vector3(0.36, 0.11, 0.06)), Vector3(0.58 * side, 0.74, 2.12), head)
		ProcMesh.part(self, ProcMesh.box(Vector3(0.36, 0.12, 0.06)), Vector3(0.6 * side, 0.8, -2.12), tail)
		var beam := SpotLight3D.new() # phares, allumés avec l'éclairage public
		beam.position = Vector3(0.6 * side, 0.75, 2.2)
		beam.rotation = Vector3(-0.06, PI, 0.0) # un SpotLight éclaire vers -Z ; l'avant est +Z
		beam.spot_range = 38.0
		beam.spot_angle = 28.0
		beam.light_energy = 3.0
		beam.light_color = Color(1.0, 0.95, 0.85)
		beam.visible = DayNight.lights_on
		beam.add_to_group(&"night_lights")
		add_child(beam)


func _rebuild_body() -> void:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _body_arrays)
	_body_mesh.mesh = m


func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(0.0, 1.0, 1.7)
	_smoke.emitting = false
	_smoke.amount = 32
	_smoke.lifetime = 1.8
	_smoke.direction = Vector3.UP
	_smoke.spread = 25.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.4
	_smoke.gravity = Vector3(0.0, 0.8, 0.0)
	_smoke.scale_amount_min = 0.4
	_smoke.scale_amount_max = 1.3
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	quad.material = mat
	_smoke.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.22, 0.22, 0.22, 0.5))
	ramp.set_color(1, Color(0.15, 0.15, 0.15, 0.0))
	_smoke.color_ramp = ramp
	add_child(_smoke)
