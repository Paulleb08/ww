class_name World
extends Node3D
## Monde ouvert de 8 × 8 km : les cinq villes et leurs banlieues, la campagne, la Méditerranée et les calanques,
## les autoroutes qui les relient, le cycle jour/nuit et la synchronisation des feux tricolores.

enum Light { GREEN, AMBER, RED }

const TILE: float = 500.0
const EXTENT: float = 4000.0
const SEA_Z: float = 3000.0
const SIGNAL_CYCLE: float = 30.0
const HIGHWAY_WIDTH: float = 18.0
const LAMP_LIGHTS: int = 36 # lumières de lampadaires actives, réparties autour de la caméra
const TEST_AREA: Vector3 = Vector3(-3750.0, 0.0, -3750.0) # campagne déserte (auto-test)
const SIGNAL_COLORS: Array[Color] = [Color(0.1, 1.0, 0.35), Color(1.0, 0.6, 0.05), Color(1.0, 0.08, 0.05)]
## [nom, entrée (bord de tuile), sortie (bord de tuile)] — chaque extrémité débouche sur un périphérique.
const HIGHWAYS: Array = [
	["A11", Vector2(-2500.0, 0.0), Vector2(1000.0, -2250.0)], # Nantes → Paris
	["A83", Vector2(-3200.0, 500.0), Vector2(-2700.0, 1500.0)], # Nantes → Bordeaux
	["A10", Vector2(1300.0, -1500.0), Vector2(-2300.0, 1500.0)], # Paris → Bordeaux
	["A6", Vector2(2200.0, -1500.0), Vector2(2450.0, -500.0)], # Paris → Lyon
	["A7", Vector2(2850.0, 500.0), Vector2(2650.0, 1500.0)], # Lyon → quartiers nord de Marseille
	["A62-A9", Vector2(-2000.0, 2000.0), Vector2(2000.0, 2000.0)], # Bordeaux → Marseille
]

var cities: Array[CityGenerator] = []
var day_night: DayNight
var signal_time: float = 0.0

var _signal_mats: Array[Material] = []
var _signal_state: PackedInt32Array = PackedInt32Array([-1, -1])
var _body: StaticBody3D
var _unit_box: BoxMesh = ProcMesh.box(Vector3.ONE)
var _street_lights: Array[SpotLight3D] = []
var _lamp_timer: float = 0.0


## Axe 0 = rues est-ouest, axe 1 = rues nord-sud ; jamais vert en même temps.
static func signal_state(axis: int, t: float) -> int:
	var phase := fmod(t + axis * SIGNAL_CYCLE * 0.5, SIGNAL_CYCLE)
	if phase < 12.0:
		return Light.GREEN
	if phase < 15.0:
		return Light.AMBER
	return Light.RED


func _ready() -> void:
	for i: int in 6:
		var m := StandardMaterial3D.new()
		m.albedo_color = SIGNAL_COLORS[i % 3] * 0.2
		m.emission_enabled = true
		m.emission = SIGNAL_COLORS[i % 3]
		_signal_mats.append(m)
	_body = StaticBody3D.new()
	add_child(_body)
	for p: Dictionary in CityData.profiles():
		var city := CityGenerator.new()
		city.profile = p
		city.signal_materials = _signal_mats
		add_child(city)
		cities.append(city)
	_build_countryside()
	_build_highways()
	_build_calanques()
	for i: int in LAMP_LIGHTS:
		var l := SpotLight3D.new()
		l.rotation.x = -PI * 0.5
		l.light_color = Color(1.0, 0.70, 0.40)
		l.light_energy = 14.0
		l.spot_range = 20.0
		l.spot_angle = 68.0
		l.spot_angle_attenuation = 0.7
		l.light_volumetric_fog_energy = 0.6
		l.visible = false
		add_child(l)
		_street_lights.append(l)
	day_night = DayNight.new()
	add_child(day_night)
	_update_signals()


func _process(delta: float) -> void:
	signal_time += delta
	_update_signals()
	_lamp_timer -= delta
	if _lamp_timer <= 0.0:
		_lamp_timer = 0.4
		_update_street_lights()


## Place les lumières sur les lanternes les plus proches de la caméra : une par lampadaire serait trop cher.
func _update_street_lights() -> void:
	var cam := get_viewport().get_camera_3d()
	var i := city_index_at(cam.global_position) if cam != null else -1
	var near: Array[Vector4] = []
	if DayNight.lights_on and i >= 0:
		var at := cam.global_position - cam.global_basis.z * 25.0
		for p: Vector3 in cities[i].lamps():
			var d := p.distance_squared_to(at)
			if d < 10000.0:
				near.append(Vector4(p.x, p.y, p.z, d))
		near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	for k: int in _street_lights.size():
		_street_lights[k].visible = k < near.size()
		if k < near.size():
			_street_lights[k].global_position = Vector3(near[k].x, near[k].y, near[k].z)


func city_index_at(pos: Vector3) -> int:
	for i: int in cities.size():
		if cities[i].bounds().has_point(Vector2(pos.x, pos.z)):
			return i
	return -1


func zone_name(pos: Vector3) -> String:
	var i := city_index_at(pos)
	if i >= 0:
		var l := cities[i].to_local(pos)
		for d: Array in cities[i].profile["districts"]:
			if (d[0] as Rect2).has_point(Vector2(l.x, l.z)):
				return "%s, %s" % [d[1], cities[i].profile["name"]]
		return String(cities[i].profile["name"])
	var p := Vector2(pos.x, pos.z)
	for h: Array in HIGHWAYS:
		if Geometry2D.get_closest_point_to_segment(p, h[1], h[2]).distance_to(p) < HIGHWAY_WIDTH:
			return "Autoroute " + String(h[0])
	return "Méditerranée" if pos.z > SEA_Z else "Campagne"


func _update_signals() -> void:
	for axis: int in 2:
		var s := signal_state(axis, signal_time)
		if s == _signal_state[axis]:
			continue
		_signal_state[axis] = s
		for c: int in 3:
			(_signal_mats[axis * 3 + c] as StandardMaterial3D).emission_energy_multiplier = 5.0 if c == s else 0.0


func _build_countryside() -> void:
	var land: Array = []
	var sea: Array = []
	var n := int(EXTENT * 2.0 / TILE)
	for ix: int in n:
		for iz: int in n:
			var c := Vector2(-EXTENT + (ix + 0.5) * TILE, -EXTENT + (iz + 0.5) * TILE)
			if city_index_at(Vector3(c.x, 0.0, c.y)) >= 0:
				continue
			if c.y > SEA_Z:
				sea.append(Transform3D(Basis.from_scale(Vector3(TILE, 1.0, TILE)), Vector3(c.x, CityGenerator.WATER_LEVEL, c.y)))
				ProcMesh.add_shape(_body, ProcMesh.box_shape(Vector3(TILE, 1.0, TILE)), Transform3D(Basis(), Vector3(c.x, -12.5, c.y)))
			else:
				var xf := Transform3D(Basis.from_scale(Vector3(TILE, 6.0, TILE)), Vector3(c.x, -3.0, c.y))
				land.append(xf)
				ProcMesh.add_shape(_body, ProcMesh.box_shape(Vector3(TILE, 6.0, TILE)), Transform3D(Basis(), xf.origin))
	ProcMesh.multimesh(self, _unit_box, ProcMesh.shader_material("res://src/world/shaders/countryside.gdshader"), land)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	ProcMesh.multimesh(self, plane, ProcMesh.shader_material(CityGenerator.WATER), sea)


func _build_highways() -> void:
	var rail := ProcMesh.material(Color(0.6, 0.62, 0.64), 0.35, 0.8)
	for h: Array in HIGHWAYS:
		var a: Vector2 = h[1]
		var b: Vector2 = h[2]
		var dir := (b - a).normalized()
		var length := a.distance_to(b)
		var basis := Basis(Vector3.UP, atan2(dir.x, dir.y))
		var mid := Vector3((a.x + b.x) * 0.5, 0.05, (a.y + b.y) * 0.5)
		var strip := PlaneMesh.new()
		strip.size = Vector2(HIGHWAY_WIDTH, length)
		var road := ProcMesh.part(self, strip, Vector3.ZERO, ProcMesh.shader_material(CityGenerator.ASPHALT, {"tex_c": Assets.tex("bitume_c"), "tex_n": Assets.tex("bitume_n"), "wall_c": Assets.tex("pierre_c"), "strip_markings": true, "strip_length": length, "strip_width": HIGHWAY_WIDTH}))
		road.transform = Transform3D(basis, mid)
		# Glissières et terre-plein central, arrêtés à 30 m des villes pour rejoindre le périphérique.
		for offset: float in [-HIGHWAY_WIDTH * 0.5 - 0.3, 0.0, HIGHWAY_WIDTH * 0.5 + 0.3]:
			var s := Vector3(0.6 if offset == 0.0 else 0.3, 0.8, length - 60.0)
			var xf := Transform3D(basis, mid + basis.x * offset + Vector3.UP * 0.35)
			ProcMesh.part(self, _unit_box, Vector3.ZERO, rail).transform = xf * Transform3D(Basis.from_scale(s), Vector3.ZERO)
			ProcMesh.add_shape(_body, ProcMesh.box_shape(s), xf)


## Falaises calcaires blanches à l'est de Marseille.
func _build_calanques() -> void:
	var rock := Assets.surface("beton", 22.0, Color(1.35, 1.33, 1.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i: int in 16:
		var c := Vector3(rng.randf_range(3050.0, 3950.0), -12.0, rng.randf_range(3020.0, 3260.0))
		var base := rng.randf_range(30.0, 70.0)
		var top := base * rng.randf_range(0.2, 0.5)
		var mesh := ProcMesh.frustum(c, Vector2(base, base * rng.randf_range(0.6, 1.4)), c + Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(40.0, 110.0), rng.randf_range(-10.0, 10.0)), Vector2(top, top))
		ProcMesh.part(self, mesh, Vector3.ZERO, rock)
		ProcMesh.add_shape(_body, mesh.create_convex_shape(), Transform3D.IDENTITY)
