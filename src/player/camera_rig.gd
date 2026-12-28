class_name CameraRig
extends Node3D
## Caméra 3e personne : orbite libre (stick droit / souris), recentrage R3, visée par-dessus l'épaule,
## caméra de poursuite en véhicule (recentrage auto, FOV dynamique) et caméra cinématique (B).

const MOUSE_SENS: float = 0.0025
const PAD_SENS: float = 2.8 # rad/s à pleine déflexion
const PITCH_MIN: float = -1.2
const PITCH_MAX: float = 0.7
const RECENTER_DELAY: float = 1.2

var target: Node3D
var vehicle: Vehicle
var aiming: bool = false
var frozen: bool = false # la roue des personnages prend le stick droit et la souris
var cinematic: bool = false
var shake: float = 0.0 # souffle d'une explosion, retombe seul
var yaw: float = 0.0
var pitch: float = -0.2
var camera: Camera3D

var _spring: SpringArm3D
var _cine_cam: Camera3D
var _cine_side: float = 1.0
var _idle: float = 0.0
var _blur: ShaderMaterial
var _blur_rect: ColorRect


func _ready() -> void:
	top_level = true
	_spring = SpringArm3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_spring.shape = probe
	_spring.margin = 0.15
	_spring.collision_mask = 1 | 2 # décor et véhicules
	_spring.spring_length = 3.4
	add_child(_spring)
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 16000.0
	_spring.add_child(camera)
	camera.make_current()
	_cine_cam = Camera3D.new()
	_cine_cam.top_level = true
	_cine_cam.fov = 38.0
	_cine_cam.far = 16000.0
	add_child(_cine_cam)
	_blur = ProcMesh.shader_material("res://src/player/speed_blur.gdshader", {})
	_blur_rect = ColorRect.new()
	_blur_rect.material = _blur
	_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var under := CanvasLayer.new()
	under.layer = 0 # sous le HUD
	add_child(under)
	under.add_child(_blur_rect)


func set_target(node: Node3D, veh: Vehicle = null) -> void:
	target = node
	vehicle = veh
	cinematic = false
	camera.make_current()
	_spring.clear_excluded_objects()
	for body: Node3D in [node, veh]:
		if body is CollisionObject3D:
			_spring.add_excluded_object((body as CollisionObject3D).get_rid())
	recenter()


func toggle_cinematic() -> void:
	cinematic = not cinematic
	if not cinematic:
		camera.make_current()


func recenter() -> void:
	if target != null:
		yaw = _behind_yaw()
		pitch = -0.2


func _behind_yaw() -> float:
	if vehicle != null:
		var fwd := vehicle.global_basis.z # l'avant d'un VehicleBody3D est +Z
		return atan2(-fwd.x, -fwd.z)
	return target.global_rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		yaw -= motion.relative.x * MOUSE_SENS
		pitch = clampf(pitch - motion.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
		_idle = 0.0
	elif event.is_action_pressed(&"cam_center"):
		recenter()


# Mise à jour au tick physique : la cible bouge au même rythme, donc pas de saccade.
func _physics_process(delta: float) -> void:
	if target == null:
		return
	var look := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if look != Vector2.ZERO and not frozen:
		yaw -= look.x * PAD_SENS * delta
		pitch = clampf(pitch - look.y * PAD_SENS * 0.6 * delta, PITCH_MIN, PITCH_MAX)
		_idle = 0.0
	else:
		_idle += delta

	var pivot := target.global_position + Vector3.UP * 1.55
	var length := 3.4
	var fov := 70.0
	var shoulder := 0.55
	if vehicle != null:
		var speed := vehicle.linear_velocity.length()
		if _idle > RECENTER_DELAY and speed > 3.0:
			yaw = lerp_angle(yaw, _behind_yaw(), 2.5 * delta)
			pitch = lerpf(pitch, -0.18, 2.0 * delta)
		pivot = vehicle.global_position + Vector3.UP * 1.6
		length = lerpf(6.0, 8.5, clampf(speed / 45.0, 0.0, 1.0))
		fov = lerpf(68.0, 84.0, clampf(speed / 50.0, 0.0, 1.0))
		shoulder = 0.0
	elif aiming:
		length = 1.7
		fov = 50.0
		shoulder = 0.75

	shake = move_toward(shake, 0.0, delta * 1.3)
	var t := Time.get_ticks_msec() * 0.001
	rotation = Vector3(pitch + sin(t * 47.0) * 0.03 * shake * shake, yaw + sin(t * 39.0) * 0.025 * shake * shake, sin(t * 31.0) * 0.03 * shake * shake)
	global_position = pivot + global_basis.x * shoulder
	_spring.spring_length = lerpf(_spring.spring_length, length, 8.0 * delta)
	camera.fov = lerpf(camera.fov, fov, 6.0 * delta)
	var haste := smoothstep(12.0, 50.0, vehicle.linear_velocity.length()) if vehicle != null and not cinematic else 0.0
	_blur_rect.visible = haste > 0.0 and DayNight.quality >= 1
	_blur.set_shader_parameter(&"strength", haste * 0.11)
	if cinematic and vehicle != null:
		_update_cinematic()


## Plans fixes en bord de route, repositionnés devant la voiture quand elle s'éloigne.
func _update_cinematic() -> void:
	var car := vehicle.global_position
	if not _cine_cam.current or _cine_cam.global_position.distance_to(car) > 32.0:
		var heading := vehicle.linear_velocity
		heading.y = 0.0
		heading = heading.normalized() if heading.length() > 2.0 else vehicle.global_basis.z
		_cine_side = -_cine_side
		var side := heading.cross(Vector3.UP).normalized()
		_cine_cam.global_position = car + heading * 22.0 + side * 7.0 * _cine_side + Vector3.UP * 1.3
		_cine_cam.make_current()
	_cine_cam.look_at(car + Vector3.UP * 0.8)
