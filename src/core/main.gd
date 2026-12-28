extends Node3D
## Point d'entrée : monde ouvert, trois héros chez eux avec leur voiture, circulation,
## passants, police, autoradio, missions, HUD (radar, téléphone) et menus titre/pause.
## Debug clavier : F6 pluie, F7 +1 h, F8 ville suivante.

var world: World
var player: Player
var traffic: Traffic
var police: Police
var radio: Radio
var missions: Missions
var hud: Hud
var menu: GameMenu
var show_title: bool = true # l'auto-test démarre directement en jeu
var _safe_position: Vector3
var _city_index: int = 0


func _ready() -> void:
	world = World.new()
	add_child(world)
	var rig := CameraRig.new()
	add_child(rig)
	player = Player.new()
	player.rig = rig
	radio = Radio.new()
	add_child(radio)
	player.radio = radio
	add_child(player)
	traffic = Traffic.new()
	traffic.world = world
	traffic.player = player
	police = Police.new()
	police.world = world
	police.traffic = traffic
	police.player = player
	traffic.police = police
	add_child(traffic)
	add_child(police)
	var nav := Nav.new()
	nav.world = world
	nav.player = player
	add_child(nav)
	player.died.connect(_on_player_down.bind("HOSPITALISÉ"))
	police.busted.connect(_on_player_down.bind("INTERPELLÉ"))
	var spawn := _home(player.hero)
	player.global_position = spawn
	world.load_now(spawn, true)
	_safe_position = spawn
	rig.set_target(player)
	for i: int in Heroes.LIST.size():
		var car := Vehicle.new()
		car.paint = Heroes.LIST[i]["car"]["paint"]
		car.kind = Heroes.LIST[i]["car"]["kind"]
		add_child(car)
		car.global_transform = _pose(i).translated_local(Vector3(-1.8, 0.6, 9.0)) # voie de droite, un peu plus loin
	missions = Missions.new()
	missions.world = world
	missions.player = player
	missions.police = police
	missions.traffic = traffic
	hud = Hud.new()
	hud.world = world
	hud.player = player
	hud.police = police
	hud.radio = radio
	hud.missions = missions
	missions.hud = hud
	add_child(missions)
	add_child(hud)
	for i: int in Heroes.LIST.size():
		hud.switcher.place(i, _home(i))
	menu = GameMenu.new()
	menu.missions = missions
	add_child(menu)
	menu.continue_game.connect(_continue_game)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if show_title:
		menu.show_page("title")


func _unhandled_input(event: InputEvent) -> void:
	# Échap / Start : menu pause (GameMenu), qui libère la souris.
	if event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"debug_weather"):
		world.day_night.set_raining(not world.day_night.raining)
	elif event.is_action_pressed(&"debug_time"):
		world.day_night.hour = fmod(world.day_night.hour + 1.0, 24.0)
	elif event.is_action_pressed(&"debug_teleport"):
		_city_index = (_city_index + 1) % world.cities.size()
		teleport(world.cities[_city_index].spawn_point())


func _pose(h: int) -> Transform3D:
	var home: Array = Heroes.LIST[h]["home"]
	return world.cities[home[0]].street_pose(home[1])


func _home(h: int) -> Vector3:
	return _pose(h).origin


func teleport(pos: Vector3) -> void:
	world.load_now(pos, true)
	var v := player.vehicle
	if v != null:
		v.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), pos + Vector3.UP * 0.6)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
	else:
		player.global_position = pos
		player.velocity = Vector3.ZERO
	_safe_position = pos


## Partie chargée : chacun reprend dans la ville de sa prochaine mission.
func _continue_game() -> void:
	missions.load_game()
	teleport(missions.resume_point(player.hero))
	for i: int in Heroes.LIST.size():
		hud.switcher.place(i, missions.resume_point(i))


## Tombé dans un fleuve ou la mer : retour au dernier point sûr.
## Mort ou arrestation : mission échouée, avis levé, 10 % de l'argent perdu (frais d'hôpital ou
## caution), le héros repart à pied du point d'apparition de la ville.
func _on_player_down(message: String) -> void:
	var failed := not missions.active.is_empty()
	missions.fail("")
	police.clear()
	var fee := int(missions.money * 0.1)
	missions.money -= fee
	hud.banner(message, 4.0, ("Mission échouée   " if failed else "") + ("-%d €" % fee if fee > 0 else ""))
	var i := world.city_index_at(player.global_position)
	var bed := world.cities[maxi(i, 0)].spawn_point()
	world.load_now(bed, true)
	player.revive(bed)
	_safe_position = player.global_position


func _physics_process(_delta: float) -> void:
	var body: Node3D = player.vehicle if player.vehicle != null else player
	if not World.solid(body.global_position): # plus vite que le chargement
		world.load_now(body.global_position)
	var y := body.global_position.y
	if y > -0.5 and (player.vehicle != null or player.is_on_floor()):
		_safe_position = body.global_position
	elif y < -2.0:
		if player.vehicle != null:
			player.exit_vehicle()
		player.global_position = _safe_position + Vector3.UP * 0.5
		player.velocity = Vector3.ZERO
