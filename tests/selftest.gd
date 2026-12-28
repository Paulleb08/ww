extends Node
## Auto-test headless  :
##   godot --headless --path . res://tests/selftest.tscn
## Logique pure (direction, boîte, couple, feux, jour/nuit, paliers de recherche), génération des villes
## (rues réelles, fleuves, ponts), audio (stations de radio, bruitages), puis simulation :
## conduite, choc, tir, franchissement, couverture, trottoir, pluie, voiture PNJ au feu rouge,
## ragdoll, piéton renversé, interpellation, tirs de la police, car-jacking, avis de recherche semé ;
## missions (positions sur la chaussée, déroulé complet, truands, fuyard, échec au chrono, sauvegarde),
## téléphone, menu pause ; décor destructible, explosions, grenade, chemins à pied.
## PART=monde, missions ou decor n'exécute qu'une partie (à lancer en parallèle).
## Code de sortie 1 en cas d'échec.

var _failures: int = 0
var _frame: int = 0
var _main: Node3D
var _world: World
var _player: Player
var _block: Vector3
var _post: CityGenerator.Piece
var _woken: Vehicle
var _craters: int = 0
var _car: Vehicle
var _peak_speed: float = 0.0
var _police: Police
var _traffic: Traffic
var _ai_car: Vehicle
var _red_leg: int = -1
var _victim: Pedestrian
var _cop: Pedestrian
var _busted: bool = false
var _missions: Missions
var _switcher: Switcher
var _part: String = OS.get_environment("PART")


func _ready() -> void:
	seed(7) # tirs de la police reproductibles
	_check(Police.level_for_heat(0.0) == 0 and Police.level_for_heat(1.0) == 1 and Police.level_for_heat(6.0) == 2 and Police.level_for_heat(500.0) == 5, "recherche : paliers de chaleur → étoiles")
	var tiers: Array[String] = []
	for t: Dictionary in Police.TIERS:
		tiers.append(t["name"])
	_check(tiers == ["Police municipale", "Police nationale", "BAC", "BRI", "GIGN"], "recherche : unités par étoile")
	_check(Sfx.stream(&"siren").loop_mode == AudioStreamWAV.LOOP_FORWARD and Sfx.stream(&"shot").data.size() > 1000, "bruitages synthétisés (sirène en boucle)")
	_check(is_equal_approx(GameInput.shape_steer(1.0), 1.0), "direction : pleine déflexion = 1")
	_check(GameInput.shape_steer(0.5) < 0.5 and GameInput.shape_steer(-0.5) < -0.3, "direction : courbe douce et symétrique")
	_check(Vehicle.pick_gear(1, 6500.0) == 2 and Vehicle.pick_gear(3, 2000.0) == 2 and Vehicle.pick_gear(5, 7000.0) == 5, "boîte : montée/descente/plafond")
	_check(Vehicle.engine_torque(4200.0) == Vehicle.PEAK_TORQUE and Vehicle.engine_torque(900.0) > 0.0, "moteur : courbe de couple")
	_check(World.signal_state(0, 5.0) == World.Light.GREEN and World.signal_state(1, 5.0) == World.Light.RED, "feux : un axe vert, l'autre rouge")
	_check(World.signal_state(0, 13.0) == World.Light.AMBER and World.signal_state(1, 20.0) == World.Light.GREEN, "feux : orange puis alternance")
	_check(Hud._thousands(12500) == "12 500" and Hud._thousands(300) == "300", "HUD : argent formaté")
	_check(MissionData.story().size() >= 25, "histoire : %d missions" % MissionData.story().size())
	_check(DayNight.night_factor(0.0) > 0.99 and DayNight.night_factor(12.0) < 0.01, "jour/nuit : minuit noir, midi clair")
	_main = (load("res://src/core/main.tscn") as PackedScene).instantiate()
	_main.set("show_title", false)
	add_child(_main)


func _physics_process(_delta: float) -> void:
	_frame += 1
	match _frame:
		30:
			_player = _main.get("player")
			_world = _main.get("world")
			if _part in ["", "monde"]:
				_check_world()
			_police = _main.get("police")
			_traffic = _main.get("traffic")
			_police.busted.connect(func() -> void: _busted = true)
			_missions = _main.get("missions")
			_switcher = (_main.get("hud") as Hud).switcher
			_missions.process_mode = Node.PROCESS_MODE_DISABLED # pas de mission déclenchée par les tests J1-J3
			_missions.save_path = "user://selftest_save.json"
			for v: Node in get_tree().get_nodes_in_group(&"vehicles"):
				if (v as Vehicle).ai == null:
					_car = v
					break
			_car.global_transform = Transform3D(Basis(), World.TEST_AREA + Vector3(0.0, 0.6, 0.0))
			_player.global_position = World.TEST_AREA + Vector3(2.0, 0.0, 0.0)
			_wall(Vector3(3.0, 1.0, 0.4), World.TEST_AREA + Vector3(40.0, 0.5, -1.0)) # muret
			_wall(Vector3(6.0, 3.0, 0.5), World.TEST_AREA + Vector3(60.0, 1.5, -1.5)) # mur haut
			_wall(Vector3(6.0, 0.15, 20.0), World.TEST_AREA + Vector3(80.0, 0.075, -12.0)) # trottoir
		31:
			if _part == "missions" or _part == "decor":
				_frame = 2499 if _part == "missions" else 9999
				return
			_check(_player._try_enter_vehicle() and _player.vehicle == _car, "entrée dans le véhicule")
			Input.action_press(&"veh_accelerate")
		331: # 5 s plein gaz
			_peak_speed = _car.forward_speed()
			print("  vitesse après 5 s : %.1f km/h, rapport %d, %.0f tr/min" % [_peak_speed * 3.6, _car.gear, _car.rpm])
			_check(_peak_speed > 15.0 and _car.gear >= 2, "accélération + passage de rapports")
			Input.action_release(&"veh_accelerate")
			Input.action_press(&"veh_brake")
		391: # 1 s de freinage
			print("  vitesse après 1 s de frein : %.1f km/h" % [_car.forward_speed() * 3.6])
			_check(_car.forward_speed() < _peak_speed - 4.0, "freinage")
			Input.action_release(&"veh_brake")
			_check(_car.body_health == 100.0, "pas de dégâts sans choc")
			_wall(Vector3(10.0, 4.0, 1.0), _car.global_position + _car.global_basis.z * 8.0 + Vector3.UP * 2.0)
			_car.linear_velocity = _car.global_basis.z * 20.0
		451:
			print("  après choc frontal à 72 km/h : moteur %.0f %%, carrosserie %.0f %%" % [_car.engine_health, _car.body_health])
			_check(_car.engine_health < 100.0 and _car.body_health < 100.0, "dégâts localisés (avant = moteur)")
			_player.exit_vehicle()
			_check(_player.vehicle == null and _car.driver == null, "sortie du véhicule")
		460:
			_player._try_fire()
			_check(_player.mag[1] == 14, "tir pistolet consomme une balle")
			_player.global_position = World.TEST_AREA + Vector3(40.0, 0.0, 0.0)
			_player.rotation.y = 0.0
		470:
			_check(_player._try_vault(Vector3.FORWARD), "franchissement déclenché")
		530:
			_check(_player.global_position.z < World.TEST_AREA.z - 1.3, "muret franchi")
			_player.global_position = World.TEST_AREA + Vector3(60.0, 0.0, 0.0)
			_player.rotation.y = 0.0
		540:
			_player._toggle_cover()
			_check(_player.in_cover, "mise à couvert")
			_player.in_cover = false
			_player.global_position = World.TEST_AREA + Vector3(80.0, 0.0, 0.0)
			_player.rig.yaw = 0.0
			Input.action_press(&"move_forward")
		640:
			Input.action_release(&"move_forward")
			_check(_player.global_position.y > 0.1, "monte sur le trottoir (y = %.2f)" % _player.global_position.y)
			var dn := _world.day_night
			dn.set_raining(true)
			dn.advance(60.0)
			_check(dn.wetness > 0.99 and _car.grip < 0.7, "pluie : chaussée mouillée, adhérence %.2f" % _car.grip)
		650:
			_check_radio()
			var nantes := _world.cities[0]
			var way := nantes.route(Vector2(1857.0, 1129.0), Vector2(950.0, 2050.0))
			var wet := 0
			for p: Vector2 in way:
				wet += int(nantes.is_water(p))
			_check(way.size() > 150 and wet == 0, "itinéraire : du centre de Nantes à l'île par un pont (%d points)" % way.size())
			_player.global_position = World.TEST_AREA + Vector3(100.0, 0.0, 30.0)
			_world.signal_time = 15.0 # rouge pour les rues est-ouest pendant 15 s
			var leg := 0
			while not _waits_east_west(nantes, leg):
				leg += 2
			_ai_car = _traffic.spawn_car(nantes, leg, nantes.lane(leg).get_baked_length() - 45.0, Color.WHITE, AIDriver.Mode.CRUISE)
			_ai_car.add_to_group(&"needs_ground")
		1250:
			var local := _world.cities[0].to_local(_ai_car.global_position)
			var lane := _world.cities[0].lane(_ai_car.ai.leg)
			var left := lane.get_baked_length() - lane.get_closest_offset(Vector2(local.x, local.z))
			print("  voiture PNJ au feu rouge : à %.1f m du carrefour, %.1f km/h" % [left, _ai_car.forward_speed() * 3.6])
			_check(left > 1.5 and left < 9.0 and absf(_ai_car.forward_speed()) < 1.0 and _ai_car.global_basis.y.y > 0.9, "circulation : arrêt au feu rouge, sur sa voie")
			_red_leg = _ai_car.ai.leg
			_victim = _spawn_ped(World.TEST_AREA + Vector3(120.0, 0.0, 0.0), -1)
		1260:
			var before := _police.level
			_victim.apply_damage(100.0, _victim.global_position + Vector3.UP)
			_check(_police.level >= 2 and _police.level > before - 1, "meurtre d'un passant : 2 étoiles (%d)" % _police.level)
		1320:
			var corpse := get_tree().get_nodes_in_group(&"corpses")[0] as Node3D
			var bodies: Array[RigidBody3D] = []
			for c: Node in corpse.get_children():
				if c is RigidBody3D:
					bodies.append(c)
			var spread := bodies[0].global_position.distance_to(bodies[1].global_position) if bodies.size() == 11 else INF
			_check(bodies.size() == 11 and spread < 1.0 and bodies[0].global_position.y < 1.0, "ragdoll : 11 membres articulés au sol (tête à %.2f m du torse)" % spread)
			_victim = _spawn_ped(World.TEST_AREA + Vector3(150.0, 0.0, 0.0), -1)
			_car.global_transform = Transform3D(Basis(), World.TEST_AREA + Vector3(150.0, 0.6, -25.0))
			_car.linear_velocity = Vector3(0.0, 0.0, 15.0)
		1460:
			_check(not is_instance_valid(_victim), "piéton renversé par une voiture → ragdoll")
			_police.clear()
			_police.report(Police.Crime.SHOTS)
			_cop = _spawn_ped(_player.global_position + Vector3(3.0, 0.0, 0.0), 0)
			_cop.chase(_player)
		1700:
			_check(_busted and _police.level == 0, "1 étoile : interpellation par la Police municipale")
			if is_instance_valid(_cop): # recyclé par la circulation si le joueur s'est éloigné
				_cop.queue_free()
			_player.global_position = World.TEST_AREA + Vector3(200.0, 0.0, 0.0)
			_player.health = 100.0
			_police.report(Police.Crime.MURDER)
			_cop = _spawn_ped(_player.global_position + Vector3(7.0, 0.0, 0.0), 4)
			_cop.chase(_player)
		1850:
			_check(_ai_car.ai.leg != _red_leg and _ai_car.global_position.y > -0.5, "circulation : repart au vert et franchit le carrefour")
		1950:
			_check(_player.health < 100.0 and not _player.dead, "2 étoiles : le GIGN ouvre le feu (santé %d)" % _player.health)
			if is_instance_valid(_cop): # recyclé par la circulation si le joueur s'est éloigné
				_cop.queue_free()
			_police.clear()
			var stolen := Vehicle.new()
			_main.add_child(stolen)
			stolen.global_transform = Transform3D(Basis(), _player.global_position + Vector3(0.0, 0.6, 3.0))
			var ai := AIDriver.new()
			ai.mode = AIDriver.Mode.STOP
			stolen.add_child(ai)
		1955:
			var peds := get_tree().get_nodes_in_group(&"pedestrians").size()
			_check(_player._try_enter_vehicle() and _player.vehicle.ai == null, "car-jacking : le conducteur PNJ est éjecté")
			_check(get_tree().get_nodes_in_group(&"pedestrians").size() == peds + 1 and _police.level == 1, "car-jacking : le conducteur s'enfuit, 1 étoile")
			var radio: Radio = _main.get("radio")
			var first := radio.station
			radio.next_station()
			_check(first >= 0 and radio.station != first, "autoradio : allumé en montant, X change de station")
			_player.exit_vehicle()
			_check(radio.station == -1, "autoradio : coupé en descendant")
		1960:
			_player.global_position += Vector3(0.0, 0.0, 150.0) # hors de la zone de recherche
		2100:
			_check(_police.level == 1, "toujours recherché juste après avoir quitté la zone")
		2500 when _part == "monde":
			_check(_police.level == 0, "avis de recherche semé hors de vue")
			_finish()
		10000:
			_police.clear()
			_traffic.process_mode = Node.PROCESS_MODE_DISABLED
			if _player.vehicle != null:
				_player.exit_vehicle()
			if _player.dead:
				_player.revive(_player.global_position)
			_block = _world.cities[0].street_point(Vector2(1792.0, 1129.0))
			_world.load_now(_block, true)
			_player.global_position = _block
			_player.health = 100.0
		10010:
			_post = _nearest("lampadaire")
			_car.linear_velocity = Vector3.ZERO
			_car.global_transform = Transform3D(_post.xf.basis * Basis(Vector3.UP, PI * 0.5), _post.xf.origin * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.6 - _post.xf.basis.x * 5.0)
			_car.linear_velocity = _post.xf.basis.x * 15.0
			Nav.path(_block, _block)
		10035:
			_check(_post.broken() and _car.linear_velocity.length() > 7.0 and get_tree().get_nodes_in_group(&"debris").size() >= 1, "décor : le lampadaire est arraché, la voiture passe (%.0f km/h)" % (_car.linear_velocity.length() * 3.6))
			_post = _nearest("voiture")
			_woken = World.wake(_post.xf.origin, null) as Vehicle
			_check(_woken != null and _post.broken(), "décor : une voiture garée devient une vraie voiture")
		10160:
			_check(_woken.global_position.distance_to(_post.xf.origin) < 1.5 and _woken.global_basis.y.y > 0.95, "décor : elle reste posée sur ses roues")
			_check_paths()
			_victim = _spawn_ped(_woken.global_position + Vector3(0.0, 0.3, 0.0) + _woken.global_basis.x * 3.0, -1)
			_player.global_position = _woken.global_position + _woken.global_basis.z * 30.0
			_police.clear()
			World.explode(_woken.global_position + _woken.global_basis.x * 1.6 + Vector3.UP * 0.3, true)
		10165:
			_check(not is_instance_valid(_victim) and _police.level == 3, "explosion : passant tué, avis de recherche (%d)" % _police.level)
			_check(_woken._fuse > 0.0 and not _woken.exploded, "explosion : la voiture voisine prend feu")
		10500:
			_check(_woken.exploded and _woken.driver == null, "explosion : la voiture en feu finit par exploser")
			_player.weapon_index = 4
			_player._fire_cooldown = 0.0
			_craters = _world._craters.size()
			_player._try_fire()
			_check(_player.mag[4] == 0, "grenade lancée")
		10670:
			_check(_world._craters.size() >= mini(_craters + 1, 8), "grenade : explose après 2,6 s")
			_police.clear()
			for c: Node in get_tree().get_nodes_in_group(&"vehicles") + get_tree().get_nodes_in_group(&"pedestrians"):
				c.queue_free()
			_player.global_position = _block
			_player.health = 100.0
			_cop = _spawn_ped(_hidden_spot() + Vector3.UP * 0.2, 0)
			_cop.chase(_player)
			var nantes := _world.cities[0]
			var leg := 0
			while nantes.lane(leg).get_baked_length() < 90.0 or absf(nantes.to_global(Vector3(nantes.lane(leg).sample_baked(50.0).x, 0.0, nantes.lane(leg).sample_baked(50.0).y)).distance_to(_block) - 190.0) > 50.0: # assez loin pour ne pas renverser le policier
				leg += 2
			_red_leg = leg
			_ai_car = _traffic.spawn_car(nantes, leg, 12.0, Color.WHITE, AIDriver.Mode.CRUISE)
			var wreck := _traffic.spawn_car(nantes, leg, 40.0, Color.RED, AIDriver.Mode.STOP)
			wreck.ai.free()
		11570: # 15 s plus tard
			_check(is_instance_valid(_cop) and _cop.global_position.distance_to(_player.global_position) < 3.0, "poursuite à pied : le policier contourne l'îlot et rejoint le joueur (%.0f m)" % _cop.global_position.distance_to(_player.global_position))
			var at := _world.cities[0].to_local(_ai_car.global_position)
			_check(_ai_car.ai.leg != _red_leg or _world.cities[0].lane(_red_leg).get_closest_offset(Vector2(at.x, at.z)) > 48.0, "circulation : la voiture PNJ double l'épave")
			_finish()
		2500: # Police.evade_time(1) = 8 s hors de vue et hors zone
			_check(_police.level == 0, "avis de recherche semé hors de vue")
			_check_mission_places()
			_check_phone_and_menu()
			_missions.process_mode = Node.PROCESS_MODE_INHERIT
			if _player.vehicle != null:
				_player.exit_vehicle()
			_missions.start_story()
			_check(_missions.step["do"] == "talk" and String(_missions.active["title"]) == "Les Tilleuls", "mission 1 : lancée, dialogue")
			_missions.set("_talk_time", 0.0)
		2505:
			_check(_missions.step["do"] == "car" and is_instance_valid(_missions.mission_car), "mission 1 : camionnette posée")
			_player.enter_vehicle(_missions.mission_car)
		2510:
			_check(_missions.step["do"] == "deliver" and _missions.goal != Vector3.INF and _missions.time_left > 100.0, "mission 1 : livraison chronométrée")
			_check(_switcher.blocked() != "", "personnages : pas de changement libre en mission")
			_missions.mission_car.global_position = _missions.goal + Vector3.UP * 0.6
			_missions.mission_car.linear_velocity = Vector3.ZERO
		2530:
			_check(_missions.active.is_empty() and _missions.done.size() == 1 and _missions.money == 300, "mission 1 réussie : +300 €")
			_check(_missions.sms.size() == 1 and Missions.has_save(_missions.save_path), "SMS reçu, partie sauvegardée")
			_missions.money = 0
			_missions.done.clear()
			_check(_missions.load_game() and _missions.money == 300 and _missions.done.has("Les Tilleuls"), "sauvegarde relue")
			_player.exit_vehicle()
			_check(_missions.start_side_job(2), "boulot annexe : contrat lancé")
			_player.global_position = _missions.goal
		2540:
			_check(_missions.step["do"] == "kill" and _missions.targets.size() == 3 and (_missions.targets[0] as Pedestrian).gang, "contrat : 3 truands armés")
			for t: Node3D in _missions.targets:
				(t as Pedestrian).apply_damage(200.0, t.global_position + Vector3.UP)
		2550:
			_check(_missions.step["do"] == "lose" and _police.level >= 2, "contrat : cibles abattues, police alertée")
			_police.clear()
		2560:
			_check(_missions.active.is_empty() and _missions.jobs_done == 1 and _missions.money == 1300, "contrat réussi : +1000 €")
			_missions.start_side_job(1)
			_missions.time_left = 0.01
		2570:
			_check(_missions.active.is_empty() and _missions.jobs_done == 1, "livraison : échec au chrono")
			_finish_until("La salle de boxe") # fuyard
			_player.global_position = _missions.next_start(0)
			_missions.start_story()
			_missions.set("_talk_time", 0.0)
		2580:
			var runner: Vehicle = null
			if not _missions.targets.is_empty():
				runner = _missions.targets[0] as Vehicle
			_check(_missions.step["do"] == "destroy" and runner != null and runner.ai.reckless, "La salle de boxe : voiture des incendiaires en fuite")
			if runner != null:
				runner.engine_health = 0.0
			_police.clear()
		2600:
			_check(_missions.active.is_empty() and _missions.done.has("La salle de boxe") and _missions.money == 2500, "La salle de boxe : voiture détruite, mission réussie (+1200 €)")
			_check(_missions.next_mission(0).is_empty() or int(_missions.next_mission(0)["act"]) > 1, "histoire : Moussa a fini son premier acte")
			_check(_missions.next_mission(1)["title"] == "Les Cigales" and _missions.next_mission(2)["title"] == "Retour au pays", "histoire : Yanis et Loïc ont le leur")
			_player.mag[1] = 3
			_switcher.switch_to(1)
			_check(_switcher.busy and _player.frozen, "personnages : départ vers Yanis")
		3100:
			var z := _world.zone_name(_player.global_position)
			_check(not _switcher.busy and not _player.frozen and _player.hero == 1 and z.contains("Quartiers Nord"), "personnages : Yanis, à %s" % z)
			_check(_player.mag[1] == 15 and _missions.money == 0 and is_instance_valid(_switcher.others[0]) and _switcher.others[1] == null, "personnages : armes et argent propres à chacun, Moussa reste sur place")
			_switcher.others[0].apply_damage(500.0, Vector3.ZERO)
			_check(is_instance_valid(_switcher.others[0]) and _player.rig.camera.current and Engine.time_scale == 1.0, "personnages : héros au repos intouchable, caméra rendue")
			var cigales := _world.cities[CityData.MARSEILLE_NORD]
			var group := 0 # la circulation a pu déjà en installer un
			for spot: Transform3D in cigales.hangouts:
				if group < Traffic.HANGOUT_PEDS:
					_traffic._spawn_group(cigales, spot, _player.global_position)
					group = get_tree().get_nodes_in_group(&"pedestrians").filter(func(n: Node) -> bool: return (n as Node3D).global_position.distance_to(spot.origin) < 1.5).size()
			_check(group >= Traffic.HANGOUT_PEDS, "cité : %d pieds d'immeuble, un groupe y discute" % cigales.hangouts.size())
			_finish_until("Le Crayon") # mission commune avec changement imposé
			_player.become(2)
			_switcher.place(1, _missions.resolve(CityData.LYON, Vector2(1191.0, 1972.0)))
			_missions.start_story()
			_missions.set("_talk_time", 0.0)
		3400:
			_check(not _switcher.busy and _player.hero == 1 and _missions.step["do"] == "car", "mission commune : passage à Yanis en cours de mission")
			_missions.call("_succeed")
			_check(Array(_missions.wallets) == [6500, 4000, 4000], "mission commune : chacun sa part %s" % [_missions.wallets])
			_missions.wallets.fill(0)
			_player.become(0)
			_check(_missions.load_game() and _player.hero == 1 and _missions.money == 4000, "sauvegarde : héros et portefeuilles relus")
			var old := FileAccess.open(_missions.save_path, FileAccess.WRITE)
			old.store_string('{"story": 9, "money": 777, "jobs": 2, "sms": ["x"]}')
			old.close()
			_missions.load_game()
			_check(_missions.wallets[2] == 777 and _missions.jobs_done == 2, "ancienne sauvegarde : l'argent de Loïc est gardé")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_missions.save_path))
			_missions.process_mode = Node.PROCESS_MODE_DISABLED
			_frame = 9999
			if _part == "missions":
				_finish()


func _finish() -> void:
	print("selftest : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Marque comme réussies toutes les missions qui précèdent `title`, sauf celles des autres héros au même acte.
func _finish_until(title: String) -> void:
	var goal: Dictionary = {}
	for m: Dictionary in _missions.story:
		if m["title"] == title:
			goal = m
	_missions.done.clear()
	for m: Dictionary in _missions.story:
		if m == goal:
			return
		if int(m["act"]) < int(goal["act"]) or m["hero"] == goal["hero"]:
			_missions.done.append(m["title"])


## Voie assez longue qui arrive, d'ouest en est ou inversement, à un feu tricolore.
func _waits_east_west(c: CityGenerator, leg: int) -> bool:
	var pts := c.lane(leg).get_baked_points()
	var d := pts[-1] - pts[-2]
	return c.has_traffic_light(c.leg_to(leg)) and absf(d.x) > absf(d.y) and c.lane(leg).get_baked_length() > 60.0


func _check_world() -> void:
	_check(_world.cities.size() == 10, "5 villes et 5 banlieues chargées")
	for c: CityGenerator in _world.cities:
		_check(c.building_count > 1000 and c.node_points.size() > 200, "%s : %d bâtiments, %d carrefours" % [c.name, c.building_count, c.node_points.size()])
		_world.load_now(c.spawn_point())
	await get_tree().physics_frame
	var space := _world.get_world_3d().direct_space_state
	for c: CityGenerator in _world.cities:
		_check(_is_road(space, c.spawn_point()), "%s : point d'apparition sur la chaussée (%s)" % [c.name, _world.zone_name(c.spawn_point())])
	var nantes := _world.cities[0]
	_check(nantes.lamps(true).size() > 0, "vitrines éclairées : %d points de lumière" % nantes.lamps(true).size())
	for r: Array in World.RELIEFS:
		_check(FileAccess.get_file_as_bytes("res://assets/cities/relief_%s.bin" % r[0]).size() == 512 * 512 * 2, "relief : " + String(r[0]))
	_check(nantes.is_water(Vector2(1700.0, 1650.0)) and not nantes.is_water(Vector2(1792.0, 1129.0)), "Nantes : la Loire au sud du centre")


## Toutes les positions de l'histoire et des boulots tombent sur la chaussée.
func _check_mission_places() -> void:
	var bad := PackedStringArray()
	var late := PackedStringArray()
	var total := 0
	for m: Dictionary in MissionData.story():
		var last: Array = [m["city"], m["start"]]
		var places: Array = [last]
		for st: Dictionary in m["steps"]:
			var ci: int = st.get("in", m["city"])
			var points: Array = [st["at"]] if st.has("at") else st.get("points", [])
			var length := 0.0
			for p: Vector2 in points:
				if ci == int(last[0]):
					var way := _world.cities[ci].route(last[1], p)
					length += maxf(way.size() * 8.0, p.distance_to(last[1]))
				last = [ci, p]
				places.append(last)
			if st.has("time") and st["do"] != "survive" and length / float(st["time"]) > 15.0: # 54 km/h de moyenne
				late.append("%s %d m en %d s" % [m["title"], length, st["time"]])
		for pl: Array in places:
			total += 1
			var c := _world.cities[int(pl[0])]
			var at := c.to_local(c.street_point(pl[1]))
			if Vector2(at.x, at.z).distance_to(pl[1]) > 120.0 or c.is_clear(Vector2(at.x, at.z)):
				bad.append("%s %s" % [m["title"], pl[1]])
	_check(bad.is_empty(), "missions : %d/%d positions près d'une rue %s" % [total - bad.size(), total, ", ".join(bad)])
	_check(late.is_empty(), "missions : chronos tenables %s" % ", ".join(late))
	for h: Dictionary in Heroes.LIST:
		for pl: Array in [h["home"]] + (h["haunts"] as Array):
			var c := _world.cities[int(pl[0])]
			var at := c.to_local(c.street_point(pl[1]))
			_check(Vector2(at.x, at.z).distance_to(pl[1]) < 120.0, "%s : %s" % [h["name"], _world.zone_name(c.to_global(at))])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ok := true
	for c: CityGenerator in _world.cities:
		for kind: int in MissionData.SIDE_JOBS.size():
			var job := MissionData.side_job(kind, c, c.size * 0.5, rng)
			for st: Dictionary in job["steps"]:
				for p: Vector2 in ([st["at"]] if st.has("at") else []) + (st.get("points", []) as Array):
					var at := c.to_local(c.street_point(p))
					ok = ok and Vector2(at.x, at.z).distance_to(p) < 2.0
	_check(ok, "boulots annexes : points sur la chaussée (10 villes × 5 types)")


func _check_phone_and_menu() -> void:
	var hud: Hud = _main.get("hud")
	var phone := hud.phone
	phone.open()
	_check(phone.visible and _player.phone_open, "téléphone : ouvert, actions à pied suspendues")
	phone.move(1)
	phone.select()
	_check(phone.page == "messages", "téléphone : menu Messages")
	phone.back()
	phone.select()
	phone.call_contact(4)
	_check(phone.page == "contacts", "téléphone : contacts, appel")
	phone.back()
	phone.back()
	_check(not phone.is_open and not _player.phone_open, "téléphone : raccroché")
	var menu: GameMenu = _main.get("menu")
	menu.show_page("pause")
	_check(get_tree().paused and menu.visible, "menu pause : jeu en pause")
	menu.show_page("missions")
	menu.close()
	_check(not get_tree().paused and not menu.visible, "menu pause : reprise")


func _check_radio() -> void:
	var radio: Radio = _main.get("radio")
	for i: int in Radio.STATIONS.size():
		radio.tune(i)
		var buf := radio.render(int(Radio.RATE))
		var energy := 0.0
		var peak := 0.0
		for f: Vector2 in buf:
			energy += f.x * f.x
			peak = maxf(peak, absf(f.x))
		var rms := sqrt(energy / buf.size())
		_check(rms > 0.03 and peak <= 1.0 and not is_nan(rms), "radio %s : 1 s générée (RMS %.2f, crête %.2f)" % [Radio.STATIONS[i]["name"], rms, peak])
	radio.tune(-1)


func _nearest(kind: String) -> CityGenerator.Piece:
	var best: CityGenerator.Piece = null
	for p: CityGenerator.Piece in _world.cities[0].pieces_near(_block, 120.0):
		if p.kind == kind and (best == null or p.xf.origin.distance_squared_to(_block) < best.xf.origin.distance_squared_to(_block)):
			best = p
	return best


## Une rue voisine, à 30-60 m, cachée par un immeuble.
func _hidden_spot() -> Vector3:
	for k: int in 16:
		var spot := _world.cities[0].street_point(Vector2(1792.0, 1129.0) + Vector2.from_angle(TAU * k / 16.0) * 45.0)
		var q := PhysicsRayQueryParameters3D.create(_block + Vector3.UP, spot + Vector3.UP, 1)
		if spot.distance_to(_block) > 30.0 and spot.distance_to(_block) < 60.0 and not _player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return spot
	return Vector3.INF


## D'une rue à une autre, le chemin à pied contourne l'îlot : plus long que la ligne droite, sans traverser un mur.
func _check_paths() -> void:
	var space := _player.get_world_3d().direct_space_state
	var tried := 0
	var clean := 0
	for k: int in 16:
		var goal := _world.cities[0].street_point(Vector2(1792.0, 1129.0) + Vector2.from_angle(TAU * k / 16.0) * 55.0)
		var q := PhysicsRayQueryParameters3D.create(_block + Vector3.UP, goal + Vector3.UP, 1)
		if space.intersect_ray(q).is_empty() or goal.distance_to(_block) > 70.0:
			continue
		var way := Nav.path(_block, goal)
		if way.is_empty() or way[-1].distance_to(goal) > 2.0:
			continue
		tried += 1
		var free := true
		for i: int in way.size() - 1:
			q = PhysicsRayQueryParameters3D.create(way[i] + Vector3.UP, way[i + 1] + Vector3.UP, 1)
			free = free and space.intersect_ray(q).is_empty()
		clean += int(free)
	_check(tried > 0 and clean == tried, "chemins à pied : %d trajets sur %d contournent les immeubles" % [clean, tried])


func _spawn_ped(at: Vector3, tier: int) -> Pedestrian:
	var ped := Pedestrian.new()
	ped.tier = tier
	_main.add_child(ped)
	ped.global_position = at
	return ped


func _is_road(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 200.0, at + Vector3.DOWN * 10.0, 1, [_player.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty() or absf((hit["position"] as Vector3).y) >= 0.05:
		print("    sonde %s -> %s %s" % [at, hit.get("position"), hit.get("collider")])
		return false
	return true


func _wall(size: Vector3, pos: Vector3) -> void:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = ProcMesh.box_shape(size)
	wall.add_child(col)
	_main.add_child(wall)
	wall.global_position = pos


func _check(ok: bool, label: String) -> void:
	print(("  [ok]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_failures += 1
