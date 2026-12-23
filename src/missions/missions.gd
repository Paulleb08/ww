class_name Missions
extends Node3D
## Déroulement des missions : marqueur de la prochaine mission du héros courant, étapes, chrono,
## échec (mort, arrestation, voiture détruite, cible enfuie, temps écoulé), récompense, SMS,
## boulots annexes lancés depuis le téléphone, sauvegarde automatique (user://).

signal message(text: String) # SMS reçu (téléphone)

const START_RADIUS: float = 4.0
const GOAL_RADIUS: float = 7.0
const CHECKPOINT_RADIUS: float = 12.0
const ESCAPE_RANGE: float = 250.0 # au-delà de la distance de départ
const ENGAGE_RANGE: float = 45.0

var world: World
var player: Player
var police: Police
var traffic: Traffic
var hud: Hud
var save_path: String = "user://hexagone_save.json"

var story: Array[Dictionary] = MissionData.story()
var done := PackedStringArray() # titres des missions de l'histoire réussies
var wallets := PackedInt32Array([0, 0, 0]) # un portefeuille par héros
var money: int: # celui du héros courant
	get:
		return wallets[player.hero]
	set(v):
		wallets[player.hero] = v
var jobs_done: int = 0
var sms: PackedStringArray = PackedStringArray()

var active: Dictionary = {} # mission en cours ({} = aucune)
var step: Dictionary = {}
var objective: String = ""
var time_left: float = -1.0 # < 0 : pas de chrono
var goal: Vector3 = Vector3.INF # point visé (radar, balise)
var targets: Array[Node3D] = [] # truands, fuyard (radar)
var mission_car: Vehicle

var _step_index: int = 0
var _city: CityGenerator
var _talk_time: float = 0.0
var _checkpoint: int = 0
var _escape: float = 0.0
var _cooldown: float = 0.0
var _spawned: Array[Node] = []
var _start_marker: MeshInstance3D
var _goal_marker: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"missions")
	_rng.randomize()
	_start_marker = _beacon(Color(1.0, 0.78, 0.1))
	_goal_marker = _beacon(Color(1.0, 0.85, 0.2))


# --- API ---------------------------------------------------------------------------------------

func story_done() -> bool:
	return done.size() >= story.size()


## Première mission à faire de l'acte en cours pour le héros `h` ({} s'il n'a plus rien dans cet acte).
func next_mission(h: int) -> Dictionary:
	var act := -1
	for m: Dictionary in story:
		if done.has(m["title"]):
			continue
		if act < 0:
			act = m["act"] # les actes se suivent dans la liste
		if int(m["act"]) == act and int(m["hero"]) in [h, MissionData.TRIO]:
			return m
	return {}


## Position monde du départ de la prochaine mission du héros `h` (INF s'il n'en a pas).
func next_start(h: int) -> Vector3:
	var m := next_mission(h)
	return Vector3.INF if m.is_empty() else resolve(m["city"], m["start"])


func resolve(city_index: int, local: Vector2) -> Vector3:
	return world.cities[city_index].street_point(local)


func start_story() -> void:
	var m := next_mission(player.hero)
	_start(m, world.cities[m["city"]])


## Boulot annexe (téléphone) : seulement en ville et hors mission.
func start_side_job(kind: int) -> bool:
	var ci := world.city_index_at(player.global_position)
	if not active.is_empty() or ci < 0:
		return false
	var c := world.cities[ci]
	var l := c.to_local(player.global_position)
	_start(MissionData.side_job(kind, c, Vector2(l.x, l.z), _rng), c)
	return true


func fail(reason: String) -> void:
	if active.is_empty():
		return
	hud.banner("MISSION ÉCHOUÉE", 4.0, reason)
	_end()


func save_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"v": 2, "done": Array(done), "wallets": Array(wallets), "hero": player.hero, "jobs": jobs_done, "sms": Array(sms)}))
	return true


static func has_save(path: String) -> bool:
	return FileAccess.file_exists(path)


func load_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		return false # sauvegarde corrompue : on garde une partie neuve
	var d := data as Dictionary
	jobs_done = maxi(int(d.get("jobs", 0)), 0)
	if not d.has("v"): # partie d'avant les trois héros : l'argent de Loïc est gardé, l'histoire recommence
		wallets = PackedInt32Array([0, 0, maxi(int(d.get("money", 0)), 0)])
		return true
	done.clear()
	for m: Dictionary in story:
		if m["title"] in (d.get("done", []) as Array):
			done.append(m["title"])
	var saved := d.get("wallets", []) as Array
	for i: int in mini(saved.size(), 3):
		wallets[i] = maxi(int(saved[i]), 0)
	sms = PackedStringArray(d.get("sms", []) as Array)
	var h := clampi(int(d.get("hero", 0)), 0, 2)
	if h != player.hero:
		player.become(h)
	return true


## Où retrouver le héros `h` en chargeant une partie : la ville de sa prochaine mission, sinon chez lui.
func resume_point(h: int) -> Vector3:
	var m := next_mission(h)
	return resolve(Heroes.LIST[h]["home"][0], Heroes.LIST[h]["home"][1]) if m.is_empty() else world.cities[m["city"]].spawn_point()


# --- Boucle ------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_cooldown -= delta
	var start := next_start(player.hero)
	_start_marker.visible = active.is_empty() and not player.frozen and start != Vector3.INF and _cooldown <= 0.0
	if _start_marker.visible:
		_start_marker.global_position = start
		if _flat_distance(player.global_position, start) < START_RADIUS and not player.dead:
			start_story()
	if active.is_empty() or player.dead or player.frozen: # changement de héros : tout attend
		_goal_marker.visible = false
		return
	if time_left >= 0.0:
		time_left -= delta
		if time_left < 0.0:
			if step["do"] == "survive":
				_next_step()
			else:
				fail("Temps écoulé.")
			return
	if mission_car != null and (not is_instance_valid(mission_car) or mission_car.engine_health <= 0.0 or mission_car.global_position.y < -2.0):
		fail("Le véhicule est détruit.")
		return
	_update_step(delta)
	_goal_marker.visible = goal != Vector3.INF
	if _goal_marker.visible:
		_goal_marker.global_position = goal


func _update_step(delta: float) -> void:
	var p := player.global_position
	match String(step["do"]):
		"talk":
			_talk_time -= delta
			if _talk_time <= 0.0:
				_next_step()
		"car":
			goal = mission_car.global_position
			if player.vehicle == mission_car:
				_next_step()
		"goto":
			if _flat_distance(p, goal) < GOAL_RADIUS:
				_next_step()
		"deliver":
			var ok := player.vehicle != null and (mission_car == null or player.vehicle == mission_car)
			objective = String(step["text"]) if ok or mission_car == null else "Remonte dans le véhicule."
			if ok and _flat_distance(p, goal) < GOAL_RADIUS and absf(player.vehicle.forward_speed()) < 8.0:
				_next_step()
		"race":
			if player.vehicle != null and _flat_distance(p, goal) < CHECKPOINT_RADIUS:
				_checkpoint += 1
				Sfx.play(self, &"hit", p, -8.0, 2.0)
				var pts: Array = step["points"]
				if _checkpoint >= pts.size():
					_next_step()
				else:
					goal = resolve_step(pts[_checkpoint])
			if not active.is_empty() and step["do"] == "race":
				objective = "%s  %d / %d" % [step["text"], _checkpoint, (step["points"] as Array).size()]
		"kill":
			for i: int in range(targets.size() - 1, -1, -1):
				if not is_instance_valid(targets[i]):
					targets.remove_at(i) # mort : la ragdoll remplace le corps
					continue
				var ped := targets[i] as Pedestrian
				if ped.state != Pedestrian.State.CHASE and ped.global_position.distance_to(p) < ENGAGE_RANGE:
					ped.chase(player)
			objective = "%s  (%d restant%s)" % [step["text"], targets.size(), "s" if targets.size() > 1 else ""]
			if targets.is_empty():
				_next_step()
		"destroy":
			var car: Vehicle = null
			if not targets.is_empty() and is_instance_valid(targets[0]):
				car = targets[0] as Vehicle
			if car == null or car.engine_health <= 0.0 or car.body_health <= 0.0 or car.global_basis.y.y < 0.3 or car.global_position.y < -2.0 or car.driver == player:
				if car != null and car.ai != null:
					car.ai.mode = AIDriver.Mode.STOP
				targets.clear()
				_next_step()
			elif car.global_position.distance_to(p) > _escape:
				fail("La cible s'est échappée.")
		"switch":
			_next_step() # `frozen` a retenu l'étape jusqu'à la fin du changement
		"lose":
			if police.level == 0:
				_next_step()


func _start(m: Dictionary, c: CityGenerator) -> void:
	active = m
	_city = c
	_step_index = -1
	hud.banner(String(m["title"]).to_upper(), 3.0, "Mission" if m.has("contact") else "Boulot")
	for i: int in Player.WEAPONS.size(): # munitions refaites
		player.reserve[i] = maxi(player.reserve[i], int(Player.WEAPONS[i]["reserve"]))
	_next_step()


func _next_step() -> void:
	_step_index += 1
	var steps: Array = active["steps"]
	if _step_index >= steps.size():
		_succeed()
		return
	step = steps[_step_index]
	objective = String(step.get("text", ""))
	time_left = float(step.get("time", -1.0))
	goal = Vector3.INF
	match String(step["do"]):
		"talk":
			_talk_time = 0.0
			for line: Array in step["say"]:
				var d := 1.5 + String(line[1]).length() * 0.05
				hud.say(String(line[0]), String(line[1]), d)
				_talk_time += d
		"car":
			mission_car = Vehicle.new()
			mission_car.paint = step["paint"]
			mission_car.kind = step.get("kind", &"berline")
			get_parent().add_child(mission_car)
			mission_car.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), resolve_step(step["at"]) + Vector3.UP * 0.6)
			_spawned.append(mission_car)
		"goto", "deliver":
			goal = resolve_step(step["at"])
		"race":
			_checkpoint = 0
			goal = resolve_step((step["points"] as Array)[0])
		"kill":
			_spawn_gang(resolve_step(step["at"]), int(step["count"]))
		"destroy":
			_spawn_runner(step["at"], float(step["speed"]))
		"switch":
			mission_car = null
			if int(step["hero"]) != player.hero:
				hud.switcher.place(int(step["hero"]), resolve_step(step["at"]))
				hud.switcher.switch_to(int(step["hero"]))
		"lose", "survive":
			if int(step.get("stars", 0)) > 0:
				police.alert(int(step["stars"]))


## Position d'une étape : ville "in" si précisée, sinon celle de la mission.
func resolve_step(local: Vector2) -> Vector3:
	var c := world.cities[int(step["in"])] if step.has("in") else _city
	return c.street_point(local)


func _succeed() -> void:
	var reward := int(active["reward"])
	if int(active.get("hero", player.hero)) == MissionData.TRIO:
		for i: int in 3:
			wallets[i] += reward # chacun sa part
	else:
		money += reward
	hud.banner("MISSION RÉUSSIE", 4.0, "+%d €" % reward)
	GameInput.rumble(0.3, 0.2, 0.3)
	if active.has("contact"):
		done.append(active["title"])
		if active.has("sms"):
			receive(String(active["sms"]))
		if story_done():
			hud.banner("FIN", 8.0, "Les Tilleuls, les Cigales et les Ajoncs sont toujours debout. Merci d'avoir joué.")
		elif next_mission(player.hero).is_empty():
			var busy := PackedStringArray()
			for i: int in 3:
				if not next_mission(i).is_empty():
					busy.append(Heroes.LIST[i]["name"])
			hud.toast("On a besoin de toi ailleurs : maintiens croix bas (Tab) pour jouer %s." % " ou ".join(busy), 7.0)
	else:
		jobs_done += 1
	_end()
	save_game()


func receive(text: String) -> void:
	sms.append(text)
	message.emit(text)


func _end() -> void:
	active = {}
	step = {}
	objective = ""
	time_left = -1.0
	goal = Vector3.INF
	_cooldown = 5.0
	for t: Node3D in targets:
		if is_instance_valid(t) and t is Pedestrian:
			t.queue_free()
	targets.clear()
	for n: Node in _spawned:
		if is_instance_valid(n) and n is Pedestrian:
			n.queue_free() # les voitures restent dans le monde
	_spawned.clear()
	mission_car = null


func _spawn_gang(at: Vector3, count: int) -> void:
	for i: int in count:
		var ped := Pedestrian.new()
		ped.gang = true
		ped.city = _city
		get_parent().add_child(ped)
		var a := TAU * i / count
		ped.global_position = at + Vector3(cos(a) * 5.0, 0.3, sin(a) * 2.5) # sur la chaussée, de part et d'autre
		targets.append(ped)
		_spawned.append(ped)


func _spawn_runner(local: Vector2, speed: float) -> void:
	var c := world.cities[int(step["in"])] if step.has("in") else _city
	var n := c.nearest_node(local)
	var heading := Vector2i(1, 0)
	for d: Vector2i in CityGenerator.DIRS:
		if c.can_drive(n, n + d):
			heading = d
			break
	var car := traffic.spawn_car(c, n, heading, Color(0.55, 0.05, 0.05), AIDriver.Mode.CRUISE)
	car.ai.cruise_speed = speed
	car.ai.reckless = true
	targets.append(car)
	_escape = car.global_position.distance_to(player.global_position) + ESCAPE_RANGE


func _beacon(color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ProcMesh.cylinder(1.6, 1.6, 5.0) # à moitié enterré
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color, 0.35)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	m.top_level = true
	return m


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
