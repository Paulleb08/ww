class_name Radar
extends Control
## Radar circulaire orienté comme la caméra : vraie carte de la ville, autoroutes, itinéraire GPS, balises (mission en jaune, autres héros à leur couleur, cibles en rouge, police en bleu/rouge) ramenées au bord
## quand elles sont hors de portée. Anneau santé (gauche, vert) / gilet (droite, bleu).

const RADIUS: float = 110.0
const MARGIN: float = 36.0

var hud: Hud

var _yaw: float = 0.0
var _circle := PackedVector2Array()
var _scale: float = 1.5 # m par pixel
var _gps := PackedVector2Array() # coordonnées monde (x, z)
var _gps_time: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = MARGIN
	offset_right = MARGIN + RADIUS * 2.0
	offset_top = -MARGIN - RADIUS * 2.0
	offset_bottom = -MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in 32:
		_circle.append(Vector2.ONE * RADIUS + Vector2.from_angle(TAU * i / 32.0) * RADIUS)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_yaw = cam.global_rotation.y
	_scale = lerpf(_scale, 2.6 if hud.player.vehicle != null else 1.4, 2.0 * delta) # dézoome en voiture
	_gps_time -= delta
	if _gps_time <= 0.0:
		_gps_time = 2.0
		_find_route()
	queue_redraw()


## Monde → radar (pixels depuis le centre), haut = direction de la caméra.
func to_radar(p: Vector3) -> Vector2:
	var rel := Vector2(p.x - hud.player.global_position.x, p.z - hud.player.global_position.z)
	return rel.rotated(-_yaw) / _scale


func _draw() -> void:
	var c := Vector2.ONE * RADIUS
	draw_circle(c, RADIUS, Color(0.05, 0.07, 0.06, 0.78))
	var world := hud.world
	var reach := RADIUS * _scale * 1.5
	var focus := hud.player.global_position
	for city: CityGenerator in world.cities:
		var b := city.bounds()
		if not b.grow(reach).has_point(Vector2(focus.x, focus.z)):
			continue
		var origin := c + to_radar(city.position)
		var pts := PackedVector2Array()
		for corner: Vector2 in [Vector2.ZERO, Vector2(b.size.x, 0.0), b.size, Vector2(0.0, b.size.y)]:
			pts.append(origin + corner.rotated(-_yaw) / _scale)
		for clipped: PackedVector2Array in Geometry2D.intersect_polygons(pts, _circle):
			var uv := PackedVector2Array()
			for p: Vector2 in clipped:
				uv.append((p - origin).rotated(_yaw) * _scale / b.size)
			draw_polygon(clipped, PackedColorArray([Color(1.0, 1.0, 1.0, 0.92)]), uv, city.chart)
	for h: Array in world.highways:
		_polyline(c, h[1], Color(0.75, 0.7, 0.55), maxf(World.HIGHWAY_WIDTH / _scale, 2.0))
	_polyline(c, _gps, Color(1.0, 0.8, 0.15, 0.9), 4.0)
	# Balises
	var m := hud.missions
	var hero := hud.player.hero
	for i: int in Heroes.LIST.size():
		if i != hero and is_instance_valid(hud.switcher.others[i]):
			_blip(c, hud.switcher.others[i].global_position, Heroes.LIST[i]["color"], 4.5, false)
	if m.active.is_empty() and m.next_start(hero) != Vector3.INF:
		_blip(c, m.next_start(hero), Color(1.0, 0.78, 0.1), 7.0)
	if m.goal != Vector3.INF:
		_blip(c, m.goal, Color(1.0, 0.85, 0.2), 7.0)
	for t: Node3D in m.targets:
		if is_instance_valid(t):
			_blip(c, t.global_position, Color(0.9, 0.15, 0.1), 5.0)
	var flash := fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
	for cop: Node in get_tree().get_nodes_in_group(&"cops"):
		_blip(c, (cop as Node3D).global_position, Color(0.2, 0.4, 1.0), 3.5, false)
	for car: Vehicle in hud.police.unit_cars():
		_blip(c, car.global_position, Color(0.2, 0.4, 1.0) if flash else Color(1.0, 0.15, 0.1), 5.0)
	# Joueur : flèche dans le sens du corps
	var body: Node3D = hud.player.vehicle if hud.player.vehicle != null else hud.player
	var fwd := body.global_basis.z if hud.player.vehicle != null else -body.global_basis.z
	var dir := Vector2(fwd.x, fwd.z).rotated(-_yaw).normalized()
	var side := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([c + dir * 9.0, c - dir * 6.0 + side * 6.0, c - dir * 3.0, c - dir * 6.0 - side * 6.0]), Color.WHITE)
	# Anneau santé / gilet
	var hp := hud.player.health / 100.0
	draw_arc(c, RADIUS + 5.0, PI * 0.5, PI * 0.5 + PI * hp, 32, Color(0.25, 0.8, 0.3), 6.0)
	if hud.player.armor > 0.0:
		draw_arc(c, RADIUS + 5.0, PI * 0.5, PI * 0.5 - PI * hud.player.armor / 100.0, 32, Color(0.3, 0.55, 1.0), 6.0)
	draw_arc(c, RADIUS, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.9), 2.0)


func _polyline(c: Vector2, pts: PackedVector2Array, color: Color, width: float) -> void:
	for k: int in pts.size() - 1:
		_line(c, to_radar(Vector3(pts[k].x, 0.0, pts[k].y)), to_radar(Vector3(pts[k + 1].x, 0.0, pts[k + 1].y)), color, width)


## Itinéraire vers l'objectif (ou la prochaine mission), dans la ville du joueur ; recalculé toutes les deux secondes.
func _find_route() -> void:
	_gps.clear()
	var m := hud.missions
	var goal := m.goal if not m.active.is_empty() else m.next_start(hud.player.hero)
	var i := hud.world.city_index_at(hud.player.global_position)
	if i < 0 or goal == Vector3.INF or i != hud.world.city_index_at(goal):
		return
	var city := hud.world.cities[i]
	var from := city.to_local(hud.player.global_position)
	var to := city.to_local(goal)
	var body: Node3D = hud.player.vehicle if hud.player.vehicle != null else null
	var fwd := Vector2(body.global_basis.z.x, body.global_basis.z.z) if body != null else Vector2.ZERO
	for p: Vector2 in city.route(Vector2(from.x, from.z), Vector2(to.x, to.z), fwd):
		_gps.append(p + city.bounds().position)


## Segment (coordonnées radar) coupé au bord du cercle.
func _line(c: Vector2, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var a_in := a.length() <= RADIUS
	var b_in := b.length() <= RADIUS
	if not a_in and not b_in:
		var t := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b)
		if t.length() > RADIUS:
			return
		var ta := Geometry2D.segment_intersects_circle(t, a, Vector2.ZERO, RADIUS)
		var tb := Geometry2D.segment_intersects_circle(t, b, Vector2.ZERO, RADIUS)
		a = t.lerp(a, ta) if ta >= 0.0 else t
		b = t.lerp(b, tb) if tb >= 0.0 else t
	elif not a_in:
		a = b.lerp(a, Geometry2D.segment_intersects_circle(b, a, Vector2.ZERO, RADIUS))
	elif not b_in:
		b = a.lerp(b, Geometry2D.segment_intersects_circle(a, b, Vector2.ZERO, RADIUS))
	draw_line(c + a, c + b, color, width)


func _blip(c: Vector2, p: Vector3, color: Color, r: float, pin: bool = true) -> void:
	var v := to_radar(p)
	if v.length() > RADIUS - r:
		if not pin:
			return
		v = v.normalized() * (RADIUS - r) # hors de portée : au bord, dans la bonne direction
	draw_circle(c + v, r, color)
	draw_arc(c + v, r, 0.0, TAU, 12, Color.BLACK, 1.5)
