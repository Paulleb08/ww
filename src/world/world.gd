class_name World
extends Node3D
## Monde ouvert de 23 × 23 km : les cinq villes et leurs banlieues à l'échelle réelle, rapprochées les unes des autres ;
## entre elles la campagne, la Méditerranée et les autoroutes. Cycle jour/nuit, synchronisation des feux tricolores.

enum Light { GREEN, AMBER, RED }

const EXTENT: float = 11500.0
const SEA := Rect2(500.0, 5800.0, 11000.0, 5700.0) # au large de Marseille ; les villes et TERRE en sont exclues
const COAST := Rect2(9400.0, 5800.0, 2100.0, 4600.0) # arrière-pays marseillais
const SEA_LEVEL: float = -1.2
const SIGNAL_CYCLE: float = 30.0
## [fichier, emprise dans le monde, aspect] ; échelle au sol 0,6 et 0,35 : à taille réelle, la brume les effacerait.
const RELIEFS: Array = [
	["calanques", Rect2(3200.0, 11405.0, 7200.0, 6000.0), {"rise": 0.8, "rock": Color(0.60, 0.57, 0.51), "wood": Color(0.24, 0.28, 0.15)}],
	["belledonne", Rect2(11300.0, -4900.0, 8400.0, 8400.0), {"rise": 0.62, "snow": 950.0, "rock": Color(0.50, 0.49, 0.48), "wood": Color(0.17, 0.25, 0.13)}],
]
const HIGHWAY_WIDTH: float = 18.0
const PLOT := Vector2(190.0, 130.0) # parcelles, comme dans countryside.gdshader
const ROAD_SIGNS: Array[String] = ["PÉAGE\nPréparez un rein", "Aire du Crachin\nWC fermés depuis 1998", "Limitation à 130\npuis 110, puis 80, puis 130", "Travaux\nMerci de votre patience (1987)",
	"Contrôle radar\nSouriez, c'est 135 €", "Bouchon 4 km\nVenez comme vous êtes", "Prochaine sortie\nC'était celle d'avant", "Aire des Trois Platanes\nSandwich triangle : 14 €", "Bison Fuité\ndéconseille la France", "Voie du milieu\nn'est pas une résidence"]
const SHOP_LIGHTS: int = 24 # idem pour les vitrines
const LAMP_LIGHTS: int = 36 # lumières de lampadaires actives, réparties autour de la caméra
const TEST_AREA: Vector3 = Vector3(-10500.0, 0.0, -10000.0) # campagne déserte (auto-test)
const SIGNAL_COLORS: Array[Color] = [Color(0.1, 1.0, 0.35), Color(1.0, 0.6, 0.05), Color(1.0, 0.08, 0.05)]
## [nom, ville de départ, entrée (locale, au bord), ville d'arrivée, entrée] : prolonge les vraies voies coupées par le cadre.
const HIGHWAYS: Array = [
	["A11", CityData.NANTES, Vector2(2800.0, 1502.0), CityData.PARIS, Vector2(0.0, 3932.0)],
	["A83", CityData.NANTES, Vector2(2675.0, 2800.0), CityData.BORDEAUX, Vector2(840.0, 0.0)],
	["A10", CityData.PARIS, Vector2(2102.0, 5500.0), CityData.BORDEAUX, Vector2(2900.0, 284.0)],
	["A6", CityData.PARIS, Vector2(5444.0, 5500.0), CityData.LYON, Vector2(0.0, 2807.0)],
	["A7", CityData.LYON, Vector2(635.0, 4700.0), CityData.MARSEILLE_NORD, Vector2(1680.0, 0.0)],
	["A9", CityData.BORDEAUX, Vector2(2900.0, 3052.0), CityData.MARSEILLE_NORD, Vector2(0.0, 1279.0)],
	["Route de Rennes", CityData.NANTES_NORD, Vector2(1215.0, 2200.0), CityData.NANTES, Vector2(1732.0, 0.0)],
	["Route de Saint-Joseph", CityData.NANTES_NORD, Vector2(4770.0, 2200.0), CityData.NANTES, Vector2(2735.0, 0.0)],
	["N1", CityData.PARIS, Vector2(4607.0, 0.0), CityData.SAINT_DENIS, Vector2(493.0, 2700.0)],
	["Avenue de Verdun", CityData.MERIGNAC, Vector2(2200.0, 1017.0), CityData.BORDEAUX, Vector2(0.0, 1087.0)],
	["Cours Émile-Zola", CityData.LYON, Vector2(3100.0, 1806.0), CityData.LYON_EST, Vector2(0.0, 1078.0)],
	["Avenue de Saint-Louis", CityData.MARSEILLE_NORD, Vector2(3108.0, 2600.0), CityData.MARSEILLE, Vector2(1620.0, 0.0)],
]

var cities: Array[CityGenerator] = []
var day_night: DayNight
var signal_time: float = 0.0
var highways: Array[Array] = [] # [nom, PackedVector2Array]
var preview := Vector3.INF

static var _current: World

var _signal_mats: Array[Material] = []
var _signal_state: PackedInt32Array = PackedInt32Array([-1, -1])
var _body: StaticBody3D
var _unit_box: BoxMesh = ProcMesh.box(Vector3.ONE)
var _street_lights: Array[Light3D] = []
var _shop_lights: Array[Light3D] = []
var _lamp_timer: float = 0.0
var _craters: Array[Vector4] = [] # voir crater.gdshaderinc


## Axe 0 = rues est-ouest, axe 1 = rues nord-sud ; jamais vert en même temps.
static func signal_state(axis: int, t: float) -> int:
	var phase := fmod(t + axis * SIGNAL_CYCLE * 0.5, SIGNAL_CYCLE)
	if phase < 12.0:
		return Light.GREEN
	if phase < 15.0:
		return Light.AMBER
	return Light.RED


func _ready() -> void:
	_current = self
	Blast.warm()
	for i: int in 6:
		var m := StandardMaterial3D.new()
		m.albedo_color = SIGNAL_COLORS[i % 3] * 0.2
		m.emission_enabled = true
		m.emission = SIGNAL_COLORS[i % 3]
		_signal_mats.append(m)
	CityGenerator.prepare(_signal_mats)
	_body = StaticBody3D.new()
	add_child(_body)
	for p: Dictionary in CityData.profiles():
		var city := CityGenerator.new()
		city.profile = p
		add_child(city)
		cities.append(city)
	_build_countryside()
	_build_reliefs()
	_build_highways()
	for i: int in LAMP_LIGHTS:
		var l := SpotLight3D.new()
		l.rotation.x = -PI * 0.5
		l.light_color = Color(1.0, 0.70, 0.40)
		l.light_energy = 20.0
		l.spot_range = 24.0
		l.spot_angle = 68.0
		l.spot_angle_attenuation = 0.7
		l.light_specular = 0.07 # la lanterne elle-même se reflète déjà
		l.light_volumetric_fog_energy = 1.6
		l.visible = false
		add_child(l)
		_street_lights.append(l)
	for i: int in SHOP_LIGHTS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.80, 0.55) if i % 3 > 0 else Color(0.78, 0.88, 1.0)
		l.light_energy = 2.0
		l.light_specular = 0.2 # le reflet vient déjà de la vitrine elle-même
		l.omni_range = 9.0
		l.omni_attenuation = 1.3
		l.visible = false
		add_child(l)
		_shop_lights.append(l)
	day_night = DayNight.new()
	add_child(day_night)
	_update_signals()


func _process(delta: float) -> void:
	signal_time += delta
	_update_signals()
	_lamp_timer -= delta
	if _lamp_timer <= 0.0:
		_lamp_timer = 0.4
		_place_lights(_street_lights, false)
		_place_lights(_shop_lights, true)


## Place les lumières sur les lanternes ou les vitrines les plus proches de la caméra : une par lampadaire serait trop cher.
func _place_lights(pool: Array[Light3D], shops: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var i := city_index_at(cam.global_position) if cam != null else -1
	var near: Array[Vector4] = []
	if DayNight.lights_on and i >= 0:
		var at := cam.global_position - cam.global_basis.z * 25.0
		for p: Vector3 in cities[i].lamps(shops):
			var d := p.distance_squared_to(at)
			if d < 10000.0:
				near.append(Vector4(p.x, p.y, p.z, d))
		near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	for k: int in pool.size():
		pool[k].visible = k < near.size()
		if k < near.size():
			pool[k].global_position = Vector3(near[k].x, near[k].y, near[k].z)


func city_index_at(pos: Vector3) -> int:
	for i: int in cities.size():
		if cities[i].bounds().has_point(Vector2(pos.x, pos.z)):
			return i
	return -1


## « Rue Crébillon, Graslin » dans une ville, l'autoroute ou la campagne ailleurs.
func zone_name(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	var i := city_index_at(pos)
	if i >= 0:
		var l := p - Vector2(cities[i].position.x, cities[i].position.z)
		var area := cities[i].district(l)
		var street := cities[i].street_name(l)
		return ("%s, " % street if street != "" else "") + ("%s, " % area if area != "" else "") + String(cities[i].profile["name"])
	for h: Array in highways:
		var pts: PackedVector2Array = h[1]
		for k: int in pts.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1]).distance_to(p) < HIGHWAY_WIDTH:
				return "Autoroute " + String(h[0])
	return "Méditerranée" if SEA.has_point(p) and not COAST.has_point(p) else "Campagne"


## Points de vue autour desquels le décor est affiché : la caméra, et la destination d'un changement de héros.
func eyes() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		out.append(cam.global_position)
	if preview != Vector3.INF:
		out.append(preview)
	return out


## Charge tout de suite le sol et les murs autour d'un point : téléportation, tests, début de partie.
func load_now(at: Vector3, view: bool = false) -> void:
	var i := city_index_at(at)
	if i >= 0:
		cities[i].load_now(at, view)


## Faux au-dessus d'un quartier dont les collisions ne sont pas chargées : ce qui s'y trouve attend sur place.
static func solid(at: Vector3) -> bool:
	if _current == null:
		return true
	var i := _current.city_index_at(at)
	return i < 0 or _current.cities[i].is_solid(at)


# --- Destruction ---------------------------------------------------------------------------------

## Une voiture lancée arrache ce qu'elle va toucher : décidé juste avant le contact, sinon elle buterait comme sur un mur.
static func ram(car: Vehicle) -> void:
	var i := _current.city_index_at(car.global_position) if _current != null else -1
	if i < 0:
		return
	var half: Vector3 = (Vehicle.KINDS[car.kind]["size"] as Vector3) * 0.5
	var next := Transform3D(car.global_basis, car.global_position + car.linear_velocity * 0.06).affine_inverse()
	for p: CityGenerator.Piece in _current.cities[i].pieces_near(car.global_position, 6.5):
		if not CityGenerator.LOOSE.has(p.kind):
			continue
		var l := next * p.xf # boîte de la pièce vue de la voiture
		var reach := Vector2(half.x + absf(l.basis.x.x) * p.size.x * 0.5 + absf(l.basis.z.x) * p.size.z * 0.5, half.z + absf(l.basis.x.z) * p.size.x * 0.5 + absf(l.basis.z.z) * p.size.z * 0.5)
		if absf(l.origin.x) > reach.x or absf(l.origin.z) > reach.y:
			continue
		if p.kind == "voiture": # le choc lui-même est l'affaire du moteur physique
			_current.cities[i].smash(p, Vector3.ZERO)
			continue
		var push := car.linear_velocity
		car.linear_velocity *= car.mass / (car.mass + float(CityGenerator.LOOSE[p.kind]))
		car.body_health = maxf(car.body_health - float(CityGenerator.LOOSE[p.kind]) * 0.02, 1.0)
		_current.cities[i].smash(p, push * 1.05 + Vector3.UP * (1.0 + push.length() * 0.08))
		Sfx.play(_current, &"crash", p.xf.origin, -4.0, 1.4)
		if car.driver != null:
			GameInput.rumble(0.5, 0.6, 0.15)


## La voiture garée à cet endroit (balle, vol) devient une vraie voiture ; `otherwise` s'il n'y en a pas.
static func wake(at: Vector3, otherwise: Object, reach: float = 0.0) -> Object:
	var i := _current.city_index_at(at) if _current != null else -1
	var best: CityGenerator.Piece = null
	if i >= 0:
		for p: CityGenerator.Piece in _current.cities[i].pieces_near(at, 6.0):
			var l := p.xf.affine_inverse() * at
			var inside := absf(l.x) < p.size.x * 0.5 + 0.1 and absf(l.z) < p.size.z * 0.5 + 0.1
			if p.kind == "voiture" and (inside or p.xf.origin.distance_to(at) < reach) and (best == null or p.xf.origin.distance_squared_to(at) < best.xf.origin.distance_squared_to(at)):
				best = p
	return _current.cities[i].smash(best, Vector3.ZERO) if best != null else otherwise


## Explosion : souffle sur le mobilier, les voitures, les passants, le joueur et les débris ; brèche dans les façades proches.
static func explode(at: Vector3, by_player: bool) -> void:
	if _current != null:
		_current._explode(at, by_player)


func _explode(at: Vector3, by_player: bool) -> void:
	var blast := Blast.new()
	blast.position = at
	add_child(blast)
	_craters.append(Vector4(at.x, at.y, at.z, 2.9))
	if _craters.size() > 8:
		_craters.pop_front()
	for k: int in 2:
		var m := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
		for c: int in range(k * 4, mini(k * 4 + 4, _craters.size())):
			m[c - k * 4] = _craters[c]
		RenderingServer.global_shader_parameter_set([&"crater_a", &"crater_b"][k], m)
	var i := city_index_at(at)
	if i >= 0:
		for p: CityGenerator.Piece in cities[i].pieces_near(at, 7.0):
			if CityGenerator.LOOSE.has(p.kind):
				cities[i].smash(p, Vector3.ZERO if p.kind == "voiture" else _gust(at, p.xf.origin, 16.0))
	for n: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var car := n as Vehicle
		var k := _force(at, car.global_position, 10.0)
		if k > 0.0:
			car.apply_central_impulse(_gust(at, car.global_position, 9.0) * car.mass)
			car.apply_torque_impulse(Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)) * car.mass * 2.5 * k)
			car.apply_damage(260.0 * k, car.to_global(Vector3(0.0, 0.5, 1.5)), by_player)
		if car.ai != null and car.global_position.distance_to(at) < 60.0:
			car.ai.flee()
	for n: Node in get_tree().get_nodes_in_group(&"pedestrians"):
		var ped := n as Pedestrian
		var k := _force(at, ped.global_position, 9.0) * _shield(at, ped)
		if k > 0.0:
			ped.apply_damage(260.0 * k, ped.global_position + Vector3.UP, by_player, _gust(at, ped.global_position, 11.0))
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var hurt := _force(at, player.global_position, 9.0) * _shield(at, player)
	if hurt > 0.0:
		player.velocity += _gust(at, player.global_position, 8.0)
		player.apply_damage(170.0 * hurt * (0.4 if player.vehicle != null else 1.0))
	player.rig.shake = maxf(player.rig.shake, clampf(1.6 - player.global_position.distance_to(at) / 45.0, 0.0, 1.0))
	GameInput.rumble(player.rig.shake, player.rig.shake, 0.5)
	var ball := SphereShape3D.new()
	ball.radius = 9.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = 8 # débris et corps
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 96):
		var rb := hit["collider"] as RigidBody3D
		if rb != null:
			rb.apply_central_impulse(_gust(at, rb.global_position, 10.0) * rb.mass)
	get_tree().call_group(&"pedestrians", &"hear_shot", at)
	if by_player:
		get_tree().call_group(&"police", &"report", Police.Crime.EXPLOSION)


static func _force(at: Vector3, to: Vector3, reach: float) -> float:
	return clampf(1.0 - at.distance_to(to) / reach, 0.0, 1.0)


## Vitesse donnée par le souffle : vers l'extérieur et vers le haut.
static func _gust(at: Vector3, to: Vector3, speed: float) -> Vector3:
	var away := Vector3(to.x - at.x, 0.0, to.z - at.z).normalized()
	return (away + Vector3.UP * 0.7) * speed * (0.25 + 0.75 * _force(at, to, 10.0))


## Un mur entre l'explosion et la cible en absorbe l'essentiel.
func _shield(at: Vector3, target: CollisionObject3D) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, target.global_position + Vector3.UP, 1, [target.get_rid()])
	return 1.0 if get_world_3d().direct_space_state.intersect_ray(q).is_empty() else 0.15


func _update_signals() -> void:
	for axis: int in 2:
		var s := signal_state(axis, signal_time)
		if s == _signal_state[axis]:
			continue
		_signal_state[axis] = s
		for c: int in 3:
			(_signal_mats[axis * 3 + c] as StandardMaterial3D).emission_energy_multiplier = 5.0 if c == s else 0.0


## Le reste du monde, découpé en rectangles par les bords des villes et de la mer.
func _build_countryside() -> void:
	var xs := PackedFloat32Array([-EXTENT, EXTENT, SEA.position.x, COAST.position.x])
	var zs := PackedFloat32Array([-EXTENT, EXTENT, SEA.position.y, COAST.end.y])
	for c: CityGenerator in cities:
		var b := c.bounds()
		xs.append_array([b.position.x, b.end.x])
		zs.append_array([b.position.y, b.end.y])
	xs.sort()
	zs.sort()
	var field := ProcMesh.shader_material("res://src/world/shaders/countryside.gdshader", {"ground_c": load(Assets.TEX + "sols_c.png"), "ground_n": load(Assets.TEX + "sols_n.png")})
	var water := ProcMesh.shader_material(CityGenerator.WATER, {"open_sea": 1.0, "deep": Color(0.05, 0.17, 0.22)})
	for i: int in xs.size() - 1:
		for j: int in zs.size() - 1:
			var r := Rect2(xs[i], zs[j], xs[i + 1] - xs[i], zs[j + 1] - zs[j])
			var c := r.get_center()
			if r.size.x < 1.0 or r.size.y < 1.0 or city_index_at(Vector3(c.x, 0.0, c.y)) >= 0:
				continue
			var wet := SEA.has_point(c) and not COAST.has_point(c)
			var plane := PlaneMesh.new()
			plane.size = r.size
			ProcMesh.part(self, plane, Vector3(c.x, SEA_LEVEL if wet else 0.0, c.y), water if wet else field)
			ProcMesh.add_shape(_body, ProcMesh.box_shape(Vector3(r.size.x, 6.0, r.size.y)), Transform3D(Basis(), Vector3(c.x, -12.0 if wet else -3.0, c.y)))


## Vrais massifs au-delà du monde jouable (tools/relief.py) : Calanques au sud de Marseille, chaîne de Belledonne à l'est de Lyon.
## Décor seulement : personne ne peut y aller, donc sans collision.
func _build_reliefs() -> void:
	var offing := PlaneMesh.new()
	offing.size = Vector2(19000.0, 9000.0)
	ProcMesh.part(self, offing, Vector3(6000.0, SEA_LEVEL - 0.05, EXTENT + 4500.0), ProcMesh.shader_material(CityGenerator.WATER, {"open_sea": 1.0, "deep": Color(0.05, 0.17, 0.22)}))
	for r: Array in RELIEFS:
		var img := Image.create_from_data(512, 512, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes("res://assets/cities/relief_%s.bin" % r[0]))
		img.generate_mipmaps()
		var area: Rect2 = r[1]
		var look: Dictionary = r[2]
		look = look.merged({"height": ImageTexture.create_from_image(img), "span": area.size})
		var plane := PlaneMesh.new()
		plane.size = area.size
		plane.subdivide_width = 254
		plane.subdivide_depth = 254
		plane.custom_aabb = AABB(Vector3(-area.size.x * 0.5, -40.0, -area.size.y * 0.5), Vector3(area.size.x, 1600.0, area.size.y))
		var mi := ProcMesh.part(self, plane, Vector3(area.get_center().x, 0.0, area.get_center().y), ProcMesh.shader_material("res://src/world/shaders/relief.gdshader", look))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _gate(city: int, local: Vector2) -> PackedVector2Array:
	var c := cities[city]
	var out := Vector2.ZERO # sort perpendiculairement au bord
	if local.x <= 1.0 or local.x >= c.size.x - 1.0:
		out.x = -1.0 if local.x <= 1.0 else 1.0
	else:
		out.y = -1.0 if local.y <= 1.0 else 1.0
	var p := Vector2(c.position.x, c.position.z) + local
	return PackedVector2Array([p, p + out * 90.0])


func _build_highways() -> void:
	var rail := ProcMesh.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	var half := HIGHWAY_WIDTH * 0.5
	var beam: Array[Vector2] = [Vector2(half + 0.36, 0.42), Vector2(half + 0.28, 0.5), Vector2(half + 0.36, 0.58), Vector2(half + 0.28, 0.66), Vector2(half + 0.36, 0.74)]
	var verge := Assets.surface("herbe", 4.0, Color(0.32, 0.39, 0.19) / Assets.MEAN, {"gloss": 0.1})
	var curves: Array[Curve2D] = []
	for h: Array in HIGHWAYS:
		var a := _gate(h[1], h[2])
		var b := _gate(h[3], h[4])
		var bend := Curve2D.new()
		var pull := (b[1] - a[1]).length() * 0.35
		bend.add_point(a[0])
		bend.add_point(a[1], Vector2.ZERO, (a[1] - a[0]).normalized() * pull)
		bend.add_point(b[1], (b[1] - b[0]).normalized() * pull)
		bend.add_point(b[0])
		var pts := bend.tessellate(5, 3.0)
		highways.append([h[0], pts])
		curves.append(bend)
		_sweep(pts, [Vector2(-half, 0.08), Vector2(half, 0.08)], CityGenerator.road_material())
		var last := bend.get_baked_length() - 95.0
		if last < 100.0:
			continue
		var open := PackedVector2Array([bend.sample_baked(95.0)]) # accotements et glissières, arrêtés avant les villes
		for p: Vector2 in pts:
			var s := bend.get_closest_offset(p)
			if s > 100.0 and s < last - 5.0:
				open.append(p)
		open.append(bend.sample_baked(last))
		for side: float in [-1.0, 1.0]:
			_sweep(open, [Vector2(side * half, 0.07), Vector2(side * (half + 11.0), 0.07)], verge)
			var line: Array[Vector2] = []
			for p: Vector2 in beam:
				line.append(Vector2(p.x * side, p.y))
			_sweep(open, line, rail)
		_sweep(open, [Vector2(-0.3, 0.0), Vector2(-0.27, 0.12), Vector2(-0.12, 0.38), Vector2(-0.08, 0.9), Vector2(0.08, 0.9), Vector2(0.12, 0.38), Vector2(0.27, 0.12), Vector2(0.3, 0.0)], Assets.mat("beton"))
		for k: int in range(1, open.size()):
			var mid := (open[k] + open[k - 1]) * 0.5
			var d := open[k] - open[k - 1]
			var basis := Basis(Vector3.UP, atan2(d.x, d.y))
			for offset: float in [-half - 0.3, 0.0, half + 0.3]:
				ProcMesh.add_shape(_body, ProcMesh.box_shape(Vector3(0.6 if offset == 0.0 else 0.3, 0.8, d.length() + 0.3)), Transform3D(basis, Vector3(mid.x, 0.4, mid.y) + basis.x * offset))
	_dress(curves)


## Ruban le long d'une route : profil = [écart à l'axe (droite > 0), hauteur]. UV en mètres (travers, long), COLOR.g = 1 (autoroute).
func _sweep(pts: PackedVector2Array, profile: Array[Vector2], mat: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	var flip := profile[n - 1].x < profile[0].x # toujours vu du dessus
	var along := 0.0
	for k: int in pts.size():
		var d := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
		for p: Vector2 in profile:
			var at := pts[k] + Vector2(-d.y, d.x) * p.x
			tool.set_color(Color(0.0, 1.0, 0.0))
			tool.set_uv(Vector2(p.x, along))
			tool.add_vertex(Vector3(at.x, p.y, at.y))
		if k > 0:
			for i: int in n - 1:
				var q := k * n + i
				for j: int in ([q - n, q - n + 1, q, q, q - n + 1, q + 1] if flip else [q - n, q, q - n + 1, q - n + 1, q, q + 1]):
					tool.add_index(j)
	tool.generate_normals()
	ProcMesh.part(self, tool.commit(), Vector3.ZERO, mat)


## Paysage le long des autoroutes, par tronçons de 300 m : poteaux de glissière, haies des parcelles, bosquets, éoliennes, fermes, villages, panneaux.
func _dress(curves: Array[Curve2D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var road := {} # cases de 12 m proches d'une route
	for c: Curve2D in curves:
		for k: int in int(c.get_baked_length() / 6.0):
			var cell := Vector2i((c.sample_baked(k * 6.0) / 12.0).floor())
			for x: int in range(-1, 2):
				for z: int in range(-1, 2):
					road[cell + Vector2i(x, z)] = true
	var free := func(p: Vector2, margin: float) -> bool:
		if SEA.grow(margin).has_point(p) and not COAST.grow(-margin).has_point(p):
			return false
		for c: CityGenerator in cities:
			if c.bounds().grow(margin).has_point(p):
				return false
		for x: float in [-margin, 0.0, margin]:
			for z: float in [-margin, 0.0, margin]:
				if road.has(Vector2i(((p + Vector2(x, z)) / 12.0).floor())):
					return false
		return true
	var post := ProcMesh.box(Vector3(0.1, 0.75, 0.12))
	var steel := ProcMesh.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	var signs := 0
	for i: int in curves.size():
		var c := curves[i]
		var length := c.get_baked_length()
		for part: int in ceili(length / 300.0):
			var from := part * 300.0
			var posts: Array[Transform3D] = []
			for k: int in 75:
				var s := from + k * 4.0
				if s < 95.0 or s > length - 95.0:
					continue
				for side: float in [-1.0, 1.0]:
					posts.append(_beside(c, s, side * (HIGHWAY_WIDTH * 0.5 + 0.42)).translated(Vector3.UP * 0.37))
			if not posts.is_empty():
				ProcMesh.multimesh(self, post, steel, posts).visibility_range_end = 450.0
			var at := c.sample_baked(from + 150.0)
			var trees: Array[Transform3D] = []
			for _t: int in 5: # bosquets
				var heart := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 260.0)
				for _k: int in rng.randi_range(5, 16):
					_plant(trees, heart + Vector2(rng.randfn(), rng.randfn()) * 13.0, rng, free)
			_hedges(trees, at, rng, free)
			for id: String in ["arbre_a", "arbre_b"]:
				var some := trees.filter(func(t: Transform3D) -> bool: return (int(absf(t.origin.x)) % 2 == 0) == (id == "arbre_a"))
				for piece: String in ["_loin_bois", "_loin_feuilles"]:
					if not some.is_empty():
						ProcMesh.multimesh(self, Assets.mesh("props/props", id + piece), null, some).visibility_range_end = 1300.0
			if length < 1500.0:
				continue
			var kind := part % 7
			if kind == 2: # parc éolien
				for k: int in 5:
					_place("eolienne", at + (c.sample_baked(from + 200.0) - at).orthogonal().normalized() * 230.0 + Vector2(k * 95.0 - 190.0, rng.randf_range(-60.0, 60.0)), 0.6, free, 20.0)
			elif kind == 4 or kind == 0:
				_place("ferme", at + (c.sample_baked(from + 200.0) - at).orthogonal().normalized() * (75.0 if part % 2 == 0 else -75.0), rng.randf() * TAU, free, 26.0)
			elif kind == 6: # village autour de son clocher
				var heart := at + (c.sample_baked(from + 200.0) - at).orthogonal().normalized() * -170.0
				_place("eglise", heart, rng.randf() * TAU, free, 20.0)
				for k: int in 14:
					var turn := k * TAU / 7.0 + 0.4 * float(k / 7)
					_place("maison", heart + Vector2.from_angle(turn) * (38.0 + 32.0 * float(k / 7)), -turn + PI * 0.5 + rng.randf_range(-0.3, 0.3), free, 12.0)
			if part % 3 == 1:
				var pose := _beside(c, from + 150.0, HIGHWAY_WIDTH * 0.5 + 4.6)
				var blue := ProcMesh.material(Color(0.02, 0.1, 0.42), 0.45)
				cities[0]._board(cities[0].to_local(pose.origin), pose.basis.get_euler().y + PI, Vector2(6.4, 2.5), 3.4, ROAD_SIGNS[signs % ROAD_SIGNS.size()], ProcMesh.material(Color(0.85, 0.85, 0.85), 0.45), blue, Color(0.95, 0.95, 0.95))
				signs += 1


## Repère posé à `offset` mètres à droite de la route, z le long de la voie.
func _beside(c: Curve2D, s: float, offset: float) -> Transform3D:
	var p := c.sample_baked(s)
	var d := (c.sample_baked(s + 1.0) - c.sample_baked(s - 1.0)).normalized()
	var at := p + Vector2(-d.y, d.x) * offset
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(at.x, 0.0, at.y))


func _plant(trees: Array[Transform3D], p: Vector2, rng: RandomNumberGenerator, free: Callable) -> void:
	if free.call(p, 6.0):
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 1.15)), Vector3(p.x, -0.1, p.y)))


## Arbres de haie sur le bord des parcelles voisines (une limite sur deux).
func _hedges(trees: Array[Transform3D], at: Vector2, rng: RandomNumberGenerator, free: Callable) -> void:
	var q := at.rotated(-0.3)
	for r: int in range(floori(q.y / PLOT.y) - 1, floori(q.y / PLOT.y) + 3):
		if posmod(r, 2) == 0:
			for k: int in 32:
				_plant(trees, Vector2(q.x - 150.0 + k * 9.5 + rng.randf_range(-2.0, 2.0), r * PLOT.y + rng.randf_range(-1.5, 1.5)).rotated(0.3), rng, free)
		var x := (floorf((q.x + r * 71.0) / PLOT.x) + 1.0) * PLOT.x - r * 71.0
		for k: int in 12:
			_plant(trees, Vector2(x + rng.randf_range(-1.5, 1.5), r * PLOT.y + 8.0 + k * 10.0).rotated(0.3), rng, free)


## Construction de campagne (tools/monuments.py) avec ses collisions, si l'endroit est libre.
func _place(type: String, p: Vector2, yaw: float, free: Callable, margin: float) -> void:
	if not free.call(p, margin):
		return
	var file := "monuments/" + type
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0.0, p.y))
	var mi := ProcMesh.part(self, Assets.mesh(file, "modele"), Vector3.ZERO, null)
	mi.transform = xf
	mi.visibility_range_end = 3500.0 if type == "eolienne" or type == "eglise" else 1500.0
	ProcMesh.add_shape(_body, Assets.mesh(file, "solide").create_trimesh_shape(), xf)
