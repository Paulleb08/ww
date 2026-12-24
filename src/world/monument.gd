class_name Monument
extends Node3D
## Monument posé dans une ville : repère du modèle tourné et étiré aux dimensions réelles.
## Les collisions vont dans un corps à part, sans échelle (le moteur physique n'en veut pas).

const VIEW: float = 3000.0

var _body: StaticBody3D
var _stretch := Vector3.ONE
var _unit_box: BoxMesh = ProcMesh.box(Vector3.ONE)
var _batches: Dictionary = {}
var _rng := RandomNumberGenerator.new()


static func create(city: CityGenerator, lm: Dictionary) -> Monument:
	var m := Monument.new()
	var s: Array = lm["scale"]
	m._stretch = Vector3(s[0], s[1], s[2])
	m.position = Vector3(lm["x"], CityGenerator.SIDEWALK_H, lm["z"])
	m.rotation.y = deg_to_rad(lm["yaw"])
	m._body = StaticBody3D.new()
	m._body.transform = m.transform
	m.scale = m._stretch
	m._rng.seed = 7
	city.add_child(m)
	city.add_child(m._body)
	return m


func add_collider(shape: Shape3D, xf: Transform3D) -> void:
	if _stretch != Vector3.ONE:
		var corners := PackedVector3Array()
		if shape is BoxShape3D:
			for k: int in 8:
				corners.append((shape as BoxShape3D).size * (Vector3(k & 1, (k >> 1) & 1, k >> 2) - Vector3.ONE * 0.5))
		else:
			corners = (shape as ConvexPolygonShape3D).points
		for k: int in corners.size():
			corners[k] = (xf * corners[k]) * _stretch
		var hull := ConvexPolygonShape3D.new()
		hull.points = corners
		shape = hull
		xf = Transform3D.IDENTITY
	ProcMesh.add_shape(_body, shape, xf)


func _part(mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := ProcMesh.part(self, mesh, at, mat)
	mi.visibility_range_end = VIEW
	return mi


func add_part(mesh: Mesh, mat: Material, pos: Vector3, collider_size: Vector3 = Vector3.ZERO, turn: Basis = Basis()) -> MeshInstance3D:
	var mi := _part(mesh, pos, mat)
	mi.basis = turn
	if collider_size != Vector3.ZERO:
		add_collider(ProcMesh.box_shape(collider_size), Transform3D(Basis(), pos))
	return mi


## Maçonnerie : pierre appareillée, ou béton lissé si `joints` est nul.
func stone(color: Color, block: Vector2 = Vector2(0.9, 0.45), joints: float = 1.0) -> ShaderMaterial:
	return Assets.surface("pierre" if joints > 0.0 else "beton", block.y * 10.0 if joints > 0.0 else 5.0, color / Assets.MEAN)


func water_material(wave: float = 1.0) -> ShaderMaterial:
	return ProcMesh.shader_material(CityGenerator.WATER, {"wave": wave})


## Modèle de tools/monuments.py : maillage « modele », collisions du maillage « solide ».
func add_model(file: String) -> void:
	_part(Assets.mesh(file, "modele"), Vector3.ZERO, null)
	var faces := Assets.mesh(file, "solide").get_faces()
	for k: int in faces.size():
		faces[k] *= _stretch
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	ProcMesh.add_shape(_body, shape, Transform3D.IDENTITY)


## Pièces répétées : un seul lot par clé, posé par flush().
func batch(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	if not _batches.has(key):
		_batches[key] = [mesh, mat, []]
	(_batches[key][2] as Array).append(xf)


func batch_box(key: String, box_size: Vector3, center: Vector3, mat: Material, collide: bool) -> void:
	batch(key, _unit_box, mat, Transform3D(Basis.from_scale(box_size), center))
	if collide:
		add_collider(ProcMesh.box_shape(box_size), Transform3D(Basis(), center))


func flush() -> void:
	for key: String in _batches:
		var b: Array = _batches[key]
		ProcMesh.multimesh(self, b[0], b[1], b[2]).visibility_range_end = VIEW
	_batches.clear()
