class_name Radar
extends Control
## Radar circulaire orienté comme la caméra : rues de la ville (tronçons carrossables), eau,
## autoroutes, balises (mission en jaune, autres héros à leur couleur, cibles en rouge, police en bleu/rouge) ramenées au bord
## quand elles sont hors de portée. Anneau santé (gauche, vert) / gilet (droite, bleu).

const RADIUS: float = 110.0
const MARGIN: float = 36.0

var hud: Hud

var _yaw: float = 0.0
var _circle := PackedVector2Array()
var _scale: float = 1.5 # m par pixel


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
		for r: Rect2 in city.water_rects():
			var pts := PackedVector2Array()
			for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				pts.append(c + to_radar(city.to_global(Vector3(corner.x, 0.0, corner.y))))
			for clipped: PackedVector2Array in Geometry2D.intersect_polygons(pts, _circle):
				draw_colored_polygon(clipped, Color(0.12, 0.25, 0.4, 0.8))
		var near := city.nearest_node(Vector2(city.to_local(focus).x, city.to_local(focus).z))
		var span := ceili(reach / city.pitch)
		for x: int in range(near.x - span, near.x + span + 1):
			for y: int in range(near.y - span, near.y + span + 1):
				var n := Vector2i(x, y)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					if city.can_drive(n, n + d):
						_segment(c, city, n, n + d, city.street / _scale)
	for h: Array in World.HIGHWAYS:
		var a := to_radar(Vector3((h[1] as Vector2).x, 0.0, (h[1] as Vector2).y))
		var z := to_radar(Vector3((h[2] as Vector2).x, 0.0, (h[2] as Vector2).y))
		_line(c, a, z, Color(0.75, 0.7, 0.55), maxf(World.HIGHWAY_WIDTH / _scale, 2.0))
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


func _segment(c: Vector2, city: CityGenerator, a: Vector2i, b: Vector2i, width: float) -> void:
	var pa := city.node_point(a)
	var pb := city.node_point(b)
	_line(c, to_radar(city.to_global(Vector3(pa.x, 0.0, pa.y))), to_radar(city.to_global(Vector3(pb.x, 0.0, pb.y))), Color(0.5, 0.52, 0.5), maxf(width, 1.5))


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
