class_name Landmarks
## Monuments des villes, posés à leur vraie place par tools/cities_landmarks.py : modèles de tools/monuments.py,
## plus ce qui dépend du jeu (anneaux lumineux, miroir d'eau, bateaux).

const LATTICE := "res://src/world/shaders/lattice.gdshader"


static func build(city: CityGenerator, lm: Dictionary) -> void:
	var m := Monument.create(city, lm)
	var at := Vector3.ZERO
	if ResourceLoader.exists("res://assets/monuments/%s.glb" % lm["type"]):
		m.add_model("monuments/" + lm["type"])
		if lm["type"] in ["sacre_coeur", "fourviere"]:
			_hill_trees(m, "monuments/" + lm["type"])
			m.flush()
		return
	match lm["type"]:
		"anneaux": _anneaux(m, at)
		"miroir": _miroir(m, at)
		"bateaux": _bateaux(m, at)
		_:
			push_warning("Monument inconnu : %s" % lm["type"])
	m.flush()


static func lattice(color: Color, cell: float, glow: float = 0.0, bar: float = 0.12) -> ShaderMaterial:
	return ProcMesh.shader_material(LATTICE, {"color": color, "cell": cell, "glow": glow, "bar": bar})


## Arbres sur les pentes herbeuses des collines, sauf devant l'escalier et sous la terrasse.
static func _hill_trees(m: Monument, file: String) -> void:
	var mesh := Assets.mesh(file, "modele")
	for s: int in mesh.get_surface_count():
		if mesh.surface_get_material(s) != Assets.mat("herbe"):
			continue
		var top := mesh.get_aabb().position.y
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for p: Vector3 in v:
			top = maxf(top, p.y)
		for k: int in range(0, idx.size(), 3):
			var a := v[idx[k]]
			var b := v[idx[k + 1]] - a
			var c := v[idx[k + 2]] - a
			var n := b.cross(c)
			if absf(n.normalized().y) > 0.97: # terrasse plate
				continue
			var count := n.length() * 0.5 / 45.0 # un arbre pour 45 m²
			for _t: int in floori(count + m._rng.randf()):
				var u := m._rng.randf()
				var w := m._rng.randf() * (1.0 - u)
				var at := a + b * u + c * w
				if at.y > top * 0.72 or (absf(at.x) < 20.0 and at.z > 0.0):
					continue
				var id: String = "arbre_a" if m._rng.randf() < 0.5 else "arbre_b"
				var xf := Transform3D(Basis(Vector3.UP, m._rng.randf() * TAU).scaled(Vector3.ONE * m._rng.randf_range(0.7, 1.05)), at - Vector3.UP * 0.3)
				for part: String in ["_loin_bois", "_loin_feuilles"]:
					m.batch(id + part, Assets.mesh("props/props", id + part), null, xf)


## Anneaux de Buren le long du quai des Antilles, illuminés la nuit.
static func _anneaux(city: Monument, at: Vector3) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 1.8
	ring.outer_radius = 2.1
	var colors: Array[Color] = [Color(1.0, 0.15, 0.1), Color(0.1, 1.0, 0.3), Color(0.2, 0.4, 1.0)]
	for k: int in 18:
		city.add_part(ring, ProcMesh.shader_material(CityGenerator.LAMP, {"color": colors[k % 3], "energy": 4.0}), at + Vector3(0.0, 2.3, -120.0 + k * 14.0), Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5))


static func _miroir(city: Monument, at: Vector3) -> void:
	var mirror := PlaneMesh.new()
	mirror.size = Vector2(42.0, 112.0)
	city.add_part(mirror, city.water_material(0.04), at + Vector3(0.0, 0.02, 0.0))


## Forêt de mâts du Vieux-Port : voiliers et pointus de part et d'autre des pontons, chenal libre au milieu.
static func _bateaux(city: Monument, at: Vector3) -> void:
	var wood := Assets.mat("bois")
	var level := -1.2 - CityGenerator.SIDEWALK_H # eau du port
	for row: int in 10:
		var x := at.x - 190.0 + row * 42.0
		for bank: float in [-1.0, 1.0]:
			var z := at.z + bank * 66.0
			city.batch_box("ponton", Vector3(2.0, 0.25, 74.0), Vector3(x, level + 0.4, z), wood, true)
			for k: int in 15:
				for side: float in [-1.0, 1.0]:
					if city._rng.randf() < 0.12:
						continue
					var id := "pointu" if city._rng.randf() < 0.45 else "voilier"
					city.batch(id, Assets.mesh("props/props", id), null, Transform3D(Basis(Vector3.UP, side * PI * 0.5).scaled(Vector3.ONE * city._rng.randf_range(0.85, 1.15)),
						Vector3(x + side * (4.2 if id == "pointu" else 6.0), level - 0.05, z - 34.0 + k * 4.9)))
