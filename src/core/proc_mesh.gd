class_name ProcMesh
## Primitives procédurales partagées : aucun asset externe n'est chargé par le projet.


static func material(color: Color, roughness: float, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	c.radial_segments = 12
	c.rings = 4
	return c


## Buste : épaules larges, taille plus fine (demi-largeurs x, z en haut et en bas).
static func torso(height: float, shoulders: Vector2, waist: Vector2) -> ArrayMesh:
	return frustum(Vector3(0.0, -height * 0.5, 0.0), waist, Vector3(0.0, height * 0.5, 0.0), shoulders)


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func shader_material(path: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


## Un seul draw call pour des milliers d'instances. customs : Color par instance (INSTANCE_CUSTOM).
static func multimesh(parent: Node3D, mesh: Mesh, mat: Material, transforms: Array, customs: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not customs.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, customs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi


## Tronc de pyramide à faces plates entre deux rectangles horizontaux (centres libres : pieds inclinés).
## h1.y ≈ 0 donne un toit à deux pans (faîtage selon x).
static func frustum(c0: Vector3, h0: Vector2, c1: Vector3, h1: Vector2) -> ArrayMesh:
	var b: Array[Vector3] = [c0 + Vector3(-h0.x, 0, -h0.y), c0 + Vector3(h0.x, 0, -h0.y), c0 + Vector3(h0.x, 0, h0.y), c0 + Vector3(-h0.x, 0, h0.y)]
	var t: Array[Vector3] = [c1 + Vector3(-h1.x, 0, -h1.y), c1 + Vector3(h1.x, 0, -h1.y), c1 + Vector3(h1.x, 0, h1.y), c1 + Vector3(-h1.x, 0, h1.y)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # arêtes vives : la texture des toits suit la normale de chaque pan
	for i: int in 4:
		_quad(st, b[i], b[(i + 1) % 4], t[(i + 1) % 4], t[i])
	_quad(st, t[0], t[1], t[2], t[3])
	_quad(st, b[0], b[3], b[2], b[1])
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]: # sens horaire = face avant dans Godot
		st.add_vertex(v)


static func cylinder(top: float, bottom: float, height: float, segments: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segments
	return c


static func sphere(radius: float, y_scale: float = 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0 * y_scale
	return s


static func box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


## Ajoute une forme à un corps sans créer de nœud (des milliers de bâtiments par ville).
static func add_shape(body: CollisionObject3D, shape: Shape3D, xf: Transform3D) -> void:
	var id := body.create_shape_owner(body)
	body.shape_owner_add_shape(id, shape)
	body.shape_owner_set_transform(id, xf)
