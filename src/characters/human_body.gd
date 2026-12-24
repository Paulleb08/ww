class_name HumanBody
extends Node3D
## Corps humain skinné : habillage (tête, coiffure, haut, bas, chaussures), pose calculée os par os
## (marche, course, visée, accroupi, panique) et ragdoll qui pilote le même squelette.
## Avant = -Z, droite = +X ; les os suivent les noms de tools/people.py.

const DIR := "res://assets/people/"
const HAIR: Array[Color] = [Color(0.045, 0.035, 0.03), Color(0.09, 0.06, 0.045), Color(0.22, 0.14, 0.08), Color(0.36, 0.25, 0.14), Color(0.58, 0.45, 0.28), Color(0.55, 0.54, 0.52)]
const CIVILIANS: Array[String] = ["h_costume", "h_polo", "h_pull", "h_ouvrier", "h_capuche", "h_bonnet", "h_chemise", "h_veste",
	"f_pull", "f_tailleur", "f_mariniere", "f_capuche", "f_agee", "f_costume", "f_chemisier", "f_col_roule", "f_debardeur"]
## Teintes possibles des vêtements portés par les passants.
const DYES: Dictionary = {
	"elvs_hooded_sweat_jacket1": [Color(0.3, 0.31, 0.33), Color(0.12, 0.16, 0.28), Color(0.35, 0.07, 0.08), Color(0.13, 0.25, 0.18)],
	"namuhekam_male_polo_shirt": [Color(0.5, 0.5, 0.48), Color(0.1, 0.15, 0.32), Color(0.45, 0.08, 0.1), Color(0.2, 0.42, 0.36)],
	"mindfront_knitted_sweater_01": [Color(0.7, 0.62, 0.48), Color(0.22, 0.3, 0.42), Color(0.5, 0.24, 0.2), Color(0.62, 0.62, 0.6)],
	"mindfront_knitted_sweater_02": [Color(0.4, 0.12, 0.13), Color(0.16, 0.2, 0.3), Color(0.5, 0.42, 0.2), Color(0.18, 0.28, 0.22)],
	"toigo_fisherman_sweater": [Color(0.16, 0.2, 0.32), Color(0.45, 0.4, 0.32), Color(0.2, 0.27, 0.2)],
	"elvs_male_shirt_untucked_bd1": [Color(0.48, 0.5, 0.54), Color(0.35, 0.46, 0.62), Color(0.3, 0.12, 0.12)],
	"punkduck_male_classic_jeans": [Color(0.16, 0.22, 0.34), Color(0.09, 0.11, 0.16), Color(0.32, 0.4, 0.5)],
	"cortu_cargo_pants": [Color(0.36, 0.31, 0.23), Color(0.16, 0.18, 0.15), Color(0.1, 0.1, 0.11)],
	"toigo_female_double-breasted_suit": [Color(0.12, 0.13, 0.17), Color(0.4, 0.36, 0.3), Color(0.28, 0.1, 0.14)],
	"toigo_female_suit": [Color(0.12, 0.12, 0.14), Color(0.2, 0.25, 0.36), Color(0.45, 0.42, 0.38)],
	"dressupdoc_balletflat1": [Color(0.02, 0.02, 0.022), Color(0.12, 0.03, 0.03), Color(0.25, 0.18, 0.12)],
	"dressupdoc_domsjeans1": [Color(0.02, 0.02, 0.022), Color(0.15, 0.08, 0.04)],
	"toigo_long_full_skirt": [Color(0.05, 0.06, 0.1), Color(0.16, 0.05, 0.06), Color(0.13, 0.13, 0.09)],
	"janexx_old_female_sweater": [Color(0.42, 0.22, 0.3), Color(0.3, 0.36, 0.44), Color(0.5, 0.46, 0.38)],
}
## Corps rigides du ragdoll : [os, os parent, os d'extrémité, demi-largeur, masse, débattement °].
const RAGDOLL: Array = [
	["hanches", "", "ventre", 0.15, 14.0, 0.0], ["buste", "hanches", "cou", 0.16, 22.0, 30.0], ["tete", "buste", "", 0.1, 5.0, 40.0],
	["brasG", "buste", "avant_brasG", 0.05, 2.5, 85.0], ["brasD", "buste", "avant_brasD", 0.05, 2.5, 85.0],
	["avant_brasG", "brasG", "mainG", 0.045, 2.0, 60.0], ["avant_brasD", "brasD", "mainD", 0.045, 2.0, 60.0],
	["cuisseG", "hanches", "tibiaG", 0.075, 8.0, 60.0], ["cuisseD", "hanches", "tibiaD", 0.075, 8.0, 60.0],
	["tibiaG", "cuisseG", "piedG", 0.055, 5.0, 50.0], ["tibiaD", "cuisseD", "piedD", 0.055, 5.0, 50.0],
]

var skeleton: Skeleton3D
var hand: BoneAttachment3D # main droite

var _phase: float = 0.0
var _crouch: float = 0.0
var _aim: float = 0.0
var _rest: Dictionary = {} # os -> base globale au repos
var _bodies: Array[RigidBody3D] = []
var _offsets: Array[Transform3D] = []

static var _info: Dictionary = {}
static var _materials: Dictionary = {} # partagées entre personnages habillés pareil


## look : {model, tint {vêtement: couleur}, hair_color, beard, shaved} ; modèles et vêtements : voir tools/people.py.
static func create(look: Dictionary) -> HumanBody:
	var body := HumanBody.new()
	body._dress(look)
	return body


## Passant au hasard : un modèle, des cheveux et un ou deux vêtements reteints.
static func random_look() -> Dictionary:
	var model: String = CIVILIANS.pick_random()
	var tint := {}
	for cloth: String in DYES:
		if randf() < 0.85:
			tint[cloth] = (DYES[cloth] as Array).pick_random()
	var old := model in ["h_pull", "f_agee"]
	var dark := model in ["h_polo", "h_bonnet", "h_chemise", "f_capuche", "f_costume", "f_chemisier", "f_debardeur"]
	return {"model": model, "tint": tint, "hair_color": HAIR[randi() % 2] if dark else HAIR[-1] if old else HAIR.pick_random(),
		"beard": 0.0 if model.begins_with("f_") else randf_range(0.0, 0.9), "shaved": randf_range(0.4, 0.95)}


func _dress(look: Dictionary) -> void:
	var model := (load("res://assets/people/%s.glb" % look["model"]) as PackedScene).instantiate() as Node3D
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = 220.0
		for s: int in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _material(mi.mesh.surface_get_material(s).resource_name, look))
	for i: int in skeleton.get_bone_count():
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).basis.orthonormalized()
	hand = BoneAttachment3D.new()
	hand.bone_name = "mainD"
	skeleton.add_child(hand)
	_phase = randf() * TAU
	pose(0.0, 0.0)


## Matière d'une pièce, d'après son nom (« peau__… », « tissu__… », « cheveux__… », « poil__… », « oeil__… »).
static func _material(id: String, look: Dictionary) -> ShaderMaterial:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "materials.json"))
	var info: Dictionary = _info[id]
	var kind := id.get_slice("__", 0)
	var cloth := id.get_slice("__", 1)
	var tint: Dictionary = look.get("tint", {})
	var hair: Color = look.get("hair_color", HAIR[0])
	var key := "%s|%s|%s|%.1f|%.1f" % [id, tint.get(cloth, ""), hair if kind != "tissu" else Color.BLACK, look.get("beard", 0.0), look.get("shaved", 0.6)]
	if _materials.has(key):
		return _materials[key]
	var mean: Array = info["mean"]
	var p := {"tex_c": load(DIR + "tex/" + cloth + "_c.png"), "mean": Vector3(mean[0], mean[1], mean[2])}
	var shader := "cloth"
	match kind:
		"peau":
			shader = "skin"
			p.erase("mean")
			p.merge({"hair": hair, "beard": look.get("beard", 0.0), "shaved": look.get("shaved", 0.6)})
		"cheveux", "poil":
			shader = "hair"
			p.merge({"tint": hair, "cut": 0.35 if kind == "cheveux" else 0.12})
		"oeil":
			p["gloss"] = 1.0
		_:
			if tint.has(cloth):
				p.merge({"tint": tint[cloth], "dye": 1.0})
	if info["normal"]:
		p["tex_n"] = load(DIR + "tex/" + cloth + "_n.png")
	var m := ProcMesh.shader_material("res://src/characters/%s.gdshader" % shader, p)
	_materials[key] = m
	return m


## Pistolet tenu en main droite (canon vers l'avant une fois le bras tendu).
func add_gun() -> void:
	var steel := ProcMesh.material(Color(0.05, 0.05, 0.055), 0.35, 0.8)
	var grip := ProcMesh.material(Color(0.03, 0.028, 0.026), 0.8)
	var gun := Node3D.new()
	hand.add_child(gun)
	var hand_rest: Basis = _rest["mainD"]
	gun.transform = Transform3D(hand_rest.inverse() * Basis(Vector3.RIGHT, -PI * 0.5), hand_rest.inverse() * Vector3(0.01, -0.09, -0.02))
	ProcMesh.part(gun, ProcMesh.box(Vector3(0.026, 0.034, 0.19)), Vector3(0.0, 0.045, -0.06), steel)
	ProcMesh.part(gun, ProcMesh.box(Vector3(0.022, 0.022, 0.13)), Vector3(0.0, 0.018, -0.05), steel)
	ProcMesh.part(gun, ProcMesh.box(Vector3(0.026, 0.11, 0.045)), Vector3(0.0, -0.035, 0.012), grip).rotation.x = 0.25


## Tourne l'os `bone` de `r`, exprimée dans les axes du corps (repos = bras et jambes pendants).
func _turn(bone: String, r: Basis) -> void:
	var i := skeleton.find_bone(bone)
	var g: Basis = _rest[bone]
	skeleton.set_bone_pose_rotation(i, (skeleton.get_bone_rest(i).basis.orthonormalized() * g.inverse() * r * g).get_rotation_quaternion())


static func _x(a: float) -> Basis:
	return Basis(Vector3.RIGHT, a)


static func _y(a: float) -> Basis:
	return Basis(Vector3.UP, a)


static func _z(a: float) -> Basis:
	return Basis(Vector3.BACK, a)


## Avance l'animation. speed en m/s ; aim = tangage de visée (NAN : pas de visée).
func pose(delta: float, speed: float, aim: float = NAN, crouch: bool = false, panic: bool = false) -> void:
	var run := clampf((speed - 1.8) / 3.0, 0.0, 1.0)
	var move := clampf(speed / 1.2, 0.0, 1.0)
	_phase = fmod(_phase + delta * lerpf(5.6 * clampf(speed / 1.4, 0.5, 1.4) * move + 0.9 * (1.0 - move), 10.5, run), TAU)
	_crouch = move_toward(_crouch, 1.0 if crouch else 0.0, delta * 5.0)
	_aim = move_toward(_aim, 0.0 if is_nan(aim) else 1.0, delta * 7.0)
	var pitch := 0.0 if is_nan(aim) else aim
	var stride := lerpf(0.42, 0.78, run) * move
	var bob := absf(sin(_phase)) * lerpf(0.022, 0.05, run) * move
	var hip := skeleton.find_bone("hanches")
	var parent_scale_free := skeleton.get_bone_rest(hip).origin
	skeleton.set_bone_pose_position(hip, parent_scale_free + Vector3(0.0, bob - 0.02 * move - 0.36 * _crouch, 0.05 * _crouch))
	var sway := sin(_phase) * move
	_turn("hanches", _y(-sway * 0.10) * _z(cos(_phase) * 0.03 * move) * _x(-0.05 * run - 0.25 * _crouch))
	_turn("ventre", _x(-0.05 * run) * _y(sway * 0.08))
	_turn("buste", _x(-0.10 * run - 0.02 + sin(_phase * 0.5) * 0.008) * _y(sway * 0.12))
	_turn("cou", _x(0.10 * run + 0.12 * _crouch))
	_turn("tete", _x(0.05 * run + 0.12 * _crouch) * _y(-sway * 0.05))
	for i: int in 2:
		var s := "G" if i == 0 else "D"
		var side := -1.0 if i == 0 else 1.0
		var p := _phase + PI * i
		var swing := sin(p)
		# Le genou plie pendant le passage de la jambe vers l'avant, reste presque tendu à l'appui.
		var knee := (0.10 + maxf(cos(p), 0.0) * lerpf(0.95, 1.65, run)) * move
		_turn("cuisse" + s, _x(swing * stride + 0.12 * run + 1.25 * _crouch + maxf(cos(p), 0.0) * 0.22 * move) * _z(-0.02 * side))
		_turn("tibia" + s, _x(-knee - 1.75 * _crouch - 0.03))
		_turn("pied" + s, _x(clampf(-swing * 0.25, -0.15, 0.35) * move + 0.50 * _crouch))
		var arm := -swing * lerpf(0.42, 0.80, run) * move
		var upper := Basis.from_euler(Vector3(arm, 0.0, -0.09 * side + 0.03 * side * run))
		var fore := _x(lerpf(0.06 + 0.2 * move, 1.45, run) + maxf(arm, 0.0) * 0.35)
		if panic:
			upper = _x(2.35 + sin(_phase + i) * 0.12) * _z(-0.25 * side)
			fore = _x(0.75)
		if _aim > 0.0:
			var t := _aim * _aim * (3.0 - 2.0 * _aim)
			var aimed := _x(PI * 0.5 + pitch + 0.10 * run) * _z((-0.36 if i == 1 else 0.62) * 1.0)
			upper = Basis(upper.get_rotation_quaternion().slerp(aimed.get_rotation_quaternion(), t))
			fore = Basis(fore.get_rotation_quaternion().slerp((_x(0.06) if i == 1 else _x(0.30) * _z(0.15)).get_rotation_quaternion(), t))
		_turn("bras" + s, upper)
		_turn("avant_bras" + s, fore)


## Détache le corps en ragdoll sous `parent` : un corps rigide par segment, rotules limitées.
func ragdoll(parent: Node, velocity: Vector3, impulse: Vector3) -> Node3D:
	var corpse := Node3D.new()
	corpse.name = "Corps"
	parent.add_child(corpse)
	var xf := global_transform
	get_parent().remove_child(self)
	corpse.add_child(self)
	global_transform = xf
	var by_bone := {}
	for d: Array in RAGDOLL:
		var a := _bone_xf(d[0]).origin
		var b := a + xf.basis.y.normalized() * 0.22
		if String(d[2]) != "":
			b = _bone_xf(d[2]).origin
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 2 | 8
		rb.mass = d[4]
		rb.angular_damp = 2.5
		rb.linear_damp = 0.15
		var half: float = d[3]
		var cap := CapsuleShape3D.new()
		cap.radius = half
		cap.height = maxf(a.distance_to(b) + half, half * 2.0 + 0.01)
		var cs := CollisionShape3D.new()
		cs.shape = cap
		rb.add_child(cs)
		corpse.add_child(rb)
		var up := (b - a).normalized()
		var side := up.cross(xf.basis.z.normalized())
		side = side.normalized() if side.length() > 0.1 else up.cross(Vector3.RIGHT).normalized()
		rb.global_transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
		rb.linear_velocity = velocity + impulse * randf_range(0.85, 1.15)
		rb.angular_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		_bodies.append(rb)
		_offsets.append(rb.global_transform.affine_inverse() * _bone_xf(d[0]))
		by_bone[d[0]] = rb
		if String(d[1]) != "":
			var joint := ConeTwistJoint3D.new()
			corpse.add_child(joint)
			joint.global_position = a
			joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(d[5]))
			joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(20.0))
			joint.node_a = joint.get_path_to(by_bone[d[1]] as Node)
			joint.node_b = joint.get_path_to(rb)
			rb.add_collision_exception_with(by_bone[d[1]] as Node)
	return corpse


func _bone_xf(bone: String) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))


func _process(_delta: float) -> void:
	if _bodies.is_empty():
		return
	if _bodies[0].sleeping and _bodies[1].sleeping:
		return
	var inv := skeleton.global_transform.affine_inverse()
	for i: int in _bodies.size():
		skeleton.set_bone_global_pose(skeleton.find_bone(RAGDOLL[i][0]), inv * _bodies[i].global_transform * _offsets[i])
