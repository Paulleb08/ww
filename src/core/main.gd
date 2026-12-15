extends Node3D
## Point d'entrée : monde ouvert, Loïc sur l'Île de Nantes, trois voitures garées, circulation,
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
	player.died.connect(_on_player_down.bind("HOSPITALISÉ"))
	police.busted.connect(_on_player_down.bind("INTERPELLÉ"))
	var spawn := world.cities[0].spawn_point()
	player.global_position = spawn
	_safe_position = spawn
	rig.set_target(player)
	var paints: Array[Color] = [Color(0.42, 0.44, 0.47), Color(0.3, 0.06, 0.08), Color(0.08, 0.1, 0.18)]
	for i: int in paints.size():
		var car := Vehicle.new()
		car.paint = paints[i]
		add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), spawn + Vector3(10.0 + i * 7.0, 0.6, 3.0)) # voie de droite, vers l'est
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


func teleport(pos: Vector3) -> void:
	var v := player.vehicle
	if v != null:
		v.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), pos + Vector3.UP * 0.6)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
	else:
		player.global_position = pos
		player.velocity = Vector3.ZERO
	_safe_position = pos


## Partie chargée : Loïc reprend dans la ville de sa prochaine mission.
func _continue_game() -> void:
	missions.load_game()
	teleport(world.cities[missions.resume_city()].spawn_point())


## Tombé dans un fleuve ou la mer : retour au dernier point sûr.
## Mort ou arrestation : mission échouée, avis levé, 10 % de l'argent perdu (frais d'hôpital ou
## caution), Loïc repart à pied du point d'apparition de la ville.
func _on_player_down(message: String) -> void:
	var failed := not missions.active.is_empty()
	missions.fail("")
	police.clear()
	var fee := int(missions.money * 0.1)
	missions.money -= fee
	hud.banner(message, 4.0, ("Mission échouée   " if failed else "") + ("-%d €" % fee if fee > 0 else ""))
	var i := world.city_index_at(player.global_position)
	player.revive(world.cities[maxi(i, 0)].spawn_point())
	_safe_position = player.global_position


func _physics_process(_delta: float) -> void:
	var body: Node3D = player.vehicle if player.vehicle != null else player
	var y := body.global_position.y
	if y > -0.5 and (player.vehicle != null or player.is_on_floor()):
		_safe_position = body.global_position
	elif y < -2.0:
		if player.vehicle != null:
			player.exit_vehicle()
		player.global_position = _safe_position + Vector3.UP * 0.5
		player.velocity = Vector3.ZERO
