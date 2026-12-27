class_name Switcher
extends Control
## Changement de personnage : croix bas (ou Tab) maintenue = ralenti et portraits des trois héros,
## choix au stick droit ou à la souris, relâcher pour valider. La caméra monte au-dessus de la carte,
## glisse jusqu'à l'autre héros et redescend. Les héros délaissés vivent leur vie (Pedestrian.hero).

const SLOW: float = 0.2
const CARD := Vector2(230.0, 300.0)
const NEAR: float = 200.0 # m : en dessous, simple travelling
const AWAY_TIME: float = 150.0 # s : au-delà, le héros est retrouvé dans une de ses habitudes
const STEPS: Array[float] = [28.0, 110.0, 380.0]

var hud: Hud
var busy: bool = false
var others: Array[Pedestrian] = [null, null, null]

var _cars: Array[Vehicle] = [null, null, null] # voiture laissée par chaque héros
var _left_at: Array[float] = [-1.0, -1.0, -1.0] # horloge de jeu au départ (-1 : pas encore incarné)
var _clock: float = 0.0
var _open: bool = false
var _choice: int = 0
var _pull: Vector2 = Vector2.ZERO # déplacement cumulé de la souris
var _views: Array[SubViewport] = []
var _frames: Array[StyleBoxFlat] = []
var _wheel: VBoxContainer
var _name: Label
var _cam: Camera3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam = Camera3D.new()
	_cam.top_level = true
	_cam.far = 16000.0
	hud.player.get_parent().add_child.call_deferred(_cam)
	_build_wheel()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _input(event: InputEvent) -> void:
	if _open and event is InputEventMouseMotion:
		_pull = (_pull + (event as InputEventMouseMotion).relative).limit_length(120.0)


func _process(delta: float) -> void:
	_clock += delta
	if busy:
		return
	if not _open:
		if Input.is_action_just_pressed(&"switch") and not hud.phone.is_open:
			var why := blocked()
			if why == "":
				_show_wheel()
			else:
				hud.toast(why, 2.5)
		return
	var pull := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if pull.length() < 0.5:
		pull = _pull / 60.0
	if pull.length() > 0.5:
		_choose(0 if pull.x < -0.5 * pull.length() else (2 if pull.x > 0.5 * pull.length() else 1))
	if not Input.is_action_pressed(&"switch"):
		_close()
		if _choice != hud.player.hero and blocked() == "":
			switch_to(_choice)
	elif blocked() != "":
		_close()


## Raison qui interdit de changer de personnage ("" si c'est possible).
func blocked() -> String:
	if hud.player.dead or hud.player._vaulting:
		return "Impossible maintenant."
	if hud.police.level > 0:
		return "Impossible de changer de personnage : tu es recherché."
	if not hud.missions.active.is_empty():
		return "Impossible de changer de personnage pendant une mission."
	return ""


## Pose le héros `h` (non incarné) dans le monde.
func place(h: int, at: Vector3) -> void:
	if is_instance_valid(others[h]):
		others[h].queue_free()
	others[h] = null
	if h == hud.player.hero:
		return
	var ped := Pedestrian.new()
	ped.hero = h
	var ci := hud.world.city_index_at(at)
	if ci >= 0:
		ped.city = hud.world.cities[ci]
	hud.player.get_parent().add_child(ped)
	ped.global_position = at + Vector3.UP * 0.05
	ped.go_home()
	others[h] = ped


## Prend le contrôle du héros `h`. Hors mission, il a pu bouger entre-temps.
func switch_to(h: int) -> void:
	var p := hud.player
	if busy or h == p.hero:
		return
	busy = true
	p.frozen = true
	var line := ""
	var to := others[h].global_position
	if hud.missions.active.is_empty() and _left_at[h] >= 0.0 and _clock - _left_at[h] > AWAY_TIME:
		var haunt: Array = (Heroes.LIST[h]["haunts"] as Array).pick_random()
		to = hud.world.cities[haunt[0]].street_point(haunt[1])
		line = haunt[2]
		_cars[h] = null
	hud.world.preview = to # le quartier d'arrivée se charge pendant le survol
	var from := p.global_position
	var eye := get_viewport().get_camera_3d()
	_cam.fov = eye.fov
	_cam.global_transform = eye.global_transform
	_cam.make_current()
	Sfx.play(p.get_parent(), &"hit", from, -10.0, 0.5)
	if from.distance_to(to) < NEAR:
		_swap(h, from, to)
		await get_tree().physics_frame # la caméra du joueur se place derrière le nouveau héros
		await get_tree().physics_frame
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_cam, "global_transform", p.rig.camera.global_transform, 0.7)
		await tw.finished
	else:
		for height: float in STEPS:
			await _hover(from, height, 1.12)
		_swap(h, from, to)
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_cam, "global_position", to + Vector3.UP * STEPS[-1] * 1.12, clampf(from.distance_to(to) / 3000.0, 0.7, 1.6))
		await tw.finished
		for i: int in range(STEPS.size() - 1, -1, -1):
			await _hover(to, STEPS[i] * 1.12, 1.0 / 1.12)
	p.rig.camera.make_current()
	hud.world.preview = Vector3.INF
	p.frozen = false
	busy = false
	hud.toast("%s — %s" % [Heroes.LIST[h]["full"], hud.world.zone_name(p.global_position)], 3.0)
	if line != "":
		hud.say(Heroes.LIST[h]["name"], line, 2.0 + line.length() * 0.05)


## Vue à la verticale de `at`, avec une légère dérive en altitude.
func _hover(at: Vector3, height: float, drift: float) -> void:
	_cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at + Vector3.UP * height)
	var tw := create_tween()
	tw.tween_property(_cam, "global_position:y", at.y + height * drift, 0.4)
	await tw.finished


func _swap(h: int, from: Vector3, to: Vector3) -> void:
	var p := hud.player
	var old := p.hero
	_left_at[old] = _clock
	_cars[old] = p.vehicle
	if p.vehicle != null:
		p.vehicle.linear_velocity = Vector3.ZERO
		p.exit_vehicle()
		from = p.global_position
	if is_instance_valid(others[h]):
		others[h].queue_free()
	others[h] = null
	hud.world.load_now(to)
	p.become(h)
	place(old, from)
	p.global_position = to
	var car := _cars[h] if is_instance_valid(_cars[h]) else null
	if car != null and car.driver == null and car.ai == null and car.engine_health > 0.0 and car.global_position.distance_to(to) < 60.0:
		p.enter_vehicle(car) # il est remonté dans sa voiture
	else:
		p.rig.set_target(p)


# --- Roue ----------------------------------------------------------------------------------------

func _show_wheel() -> void:
	_open = true
	_pull = Vector2.ZERO
	_wheel.visible = true
	hud.player.rig.frozen = true
	Engine.time_scale = SLOW
	for v: SubViewport in _views:
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
	_choose(hud.player.hero)


func _close() -> void:
	_open = false
	_wheel.visible = false
	hud.player.rig.frozen = false
	Engine.time_scale = 1.0


func _choose(h: int) -> void:
	_choice = h
	_name.text = "%s\n%s" % [Heroes.LIST[h]["full"], Heroes.LIST[h]["from"]]
	for i: int in 3:
		_frames[i].border_color = Heroes.LIST[i]["color"] if i == h else Color(0.0, 0.0, 0.0, 0.6)
		_frames[i].bg_color = (Heroes.LIST[i]["color"] as Color).darkened(0.45 if i == h else 0.8)


func _build_wheel() -> void:
	_wheel = VBoxContainer.new()
	_wheel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_wheel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wheel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_wheel.add_theme_constant_override(&"separation", 16)
	add_child(_wheel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	_wheel.add_child(row)
	for i: int in 3:
		var frame := StyleBoxFlat.new()
		frame.set_border_width_all(6)
		frame.set_corner_radius_all(10)
		frame.set_content_margin_all(6.0)
		_frames.append(frame)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override(&"panel", frame)
		row.add_child(card)
		var pic := TextureRect.new()
		pic.custom_minimum_size = CARD
		pic.texture = _portrait(Heroes.LIST[i]).get_texture()
		card.add_child(pic)
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override(&"font_size", 26)
	_name.add_theme_constant_override(&"outline_size", 6)
	_name.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_wheel.add_child(_name)
	_wheel.visible = false


## Buste rendu une fois à chaque ouverture de la roue, dans son propre petit monde.
func _portrait(hero: Dictionary) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(CARD * 1.5)
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	_views.append(v)
	v.add_child(HumanBody.create(hero["look"]))
	var env := Environment.new() # fond opaque : la peau (diffusion sous-cutanée) perd son alpha sur fond transparent
	env.background_mode = Environment.BG_COLOR
	env.background_color = (hero["color"] as Color).darkened(0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var holder := WorldEnvironment.new()
	holder.environment = env
	v.add_child(holder)
	for l: Array in [[Vector3(-0.5, 2.5, 0.0), 1.1, Color(1.0, 0.95, 0.88)], [Vector3(-0.2, -2.2, 0.0), 0.35, Color(0.7, 0.82, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		v.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24.0
	v.add_child(cam)
	cam.look_at_from_position(Vector3(0.45, 1.66, -1.55), Vector3(0.0, 1.58, 0.0))
	return v
