class_name HumanBody
extends Node3D
## Corps humain skinné : habillage (tête, coiffure, haut, bas, chaussures), pose calculée os par os
## (marche, course, visée, accroupi, panique) et ragdoll qui pilote le même squelette.
## Avant = -Z, droite = +X ; les os suivent les noms de tools/people.py.

const CLOTH := "res://src/characters/cloth.gdshader"
const SKIN := "res://src/characters/skin.gdshader"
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


## look : {female, face (0-2, homme), hair, top, under, hat, belt, bare, skin, hair_color, top_color, leg_color, shoe_color, leather, beard}
static func create(look: Dictionary) -> HumanBody:
	var body := HumanBody.new()
	body._dress(look)
	return body


static func random_look() -> Dictionary:
	var female := randf() < 0.5
	var top: String = (["blouson", "manteau", "tshirt", "capuche"] as Array[String]).pick_random()
	var skin: Color = Pedestrian.SKINS.pick_random()
	var hair_color: Color = Pedestrian.HAIR[randi() % (Pedestrian.HAIR.size() if skin.r > 0.6 else 2)]
	return {
		"female": female, "top": top, "bare": top == "tshirt", "leather": top == "blouson" and randf() < 0.35,
		"hair": (["long", "carre", "chignon"] if female else ["court", "court", "ras", "degrade", "boucle"]).pick_random(),
		"face": randi() % 3,
		"hat": "casquette" if not female and randf() < 0.12 else "",
		"skin": skin, "hair_color": hair_color,
		"top_color": Pedestrian.CLOTHES.pick_random(), "leg_color": Pedestrian.TROUSERS.pick_random(),
		"beard": randf_range(0.0, 0.8),
	}


func _dress(look: Dictionary) -> void:
	var female: bool = look.get("female", false)
	var model := (load("res://assets/people/%s.glb" % ("femme" if female else "homme")) as PackedScene).instantiate() as Node3D
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var face: int = 0 if female else int(look.get("face", 0))
	var keep := {
		"visage" if face == 0 else "visage%d" % (face + 1): null, "cheveux_" + String(look.get("hair", "court")): _tinted(SKIN, look.get("hair_color", Color(0.05, 0.035, 0.025)), {"mode": 1}),
		"haut_" + String(look.get("top", "blouson")): _cloth(look.get("top_color", Color(0.05, 0.045, 0.04)), look.get("leather", false)),
		"bas_pantalon": _cloth(look.get("leg_color", Color(0.06, 0.09, 0.15)), false),
		"bras_nus" if look.get("bare", false) else "mains": null,
		"chaussures": _cloth(look.get("shoe_color", Color(0.035, 0.028, 0.022)), true),
	}
	if look.has("under"): # tee-shirt visible dans l'encolure du blouson
		keep["haut_tshirt"] = _cloth(look["under"], false)
	var hat: String = look.get("hat", "")
	if hat != "":
		keep.erase("cheveux_" + String(look.get("hair", "court"))) # la coiffe traverserait les mèches
		keep["cheveux_ras"] = _tinted(SKIN, look.get("hair_color", Color(0.05, 0.035, 0.025)), {"mode": 1})
		keep["coiffe_" + hat] = _cloth(look.get("hat_color", look.get("top_color", Color(0.05, 0.05, 0.06))), false)
	if look.get("belt", false):
		keep["ceinturon"] = _cloth(Color(0.02, 0.02, 0.022), true)
	var skin := _tinted(SKIN, look.get("skin", Color(0.72, 0.55, 0.42)), {"mode": 0, "beard": 0.0 if female else float(look.get("beard", 0.4)), "hair": look.get("hair_color", Color(0.05, 0.035, 0.025))})
	for n: Node in skeleton.get_children():
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if not keep.has(String(mi.name)):
			skeleton.remove_child(mi)
			mi.free()
			continue
		mi.visibility_range_end = 220.0
		var m: Material = keep[String(mi.name)]
		if m != null:
			mi.material_override = m
			continue
		for s: int in mi.mesh.get_surface_count():
			var eye := mi.mesh.surface_get_material(s).resource_name == "oeil"
			mi.set_surface_override_material(s, _tinted(SKIN, Color(0.2, 0.14, 0.08), {"mode": 2}) if eye else skin)
	for i: int in skeleton.get_bone_count():
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).basis.orthonormalized()
	skeleton.set_bone_pose_scale(skeleton.find_bone("tete"), Vector3.ONE * 1.07)
	hand = BoneAttachment3D.new()
	hand.bone_name = "mainD"
	skeleton.add_child(hand)
	_phase = randf() * TAU
	pose(0.0, 0.0)


static func _tinted(shader: String, color: Color, params: Dictionary) -> ShaderMaterial:
	var p := {"tint": color, "tex_c": Assets.tex("peau_c"), "tex_n": Assets.tex("peau_n")}
	p.merge(params, true)
	return ProcMesh.shader_material(shader, p)


static func _cloth(color: Color, leather: bool) -> ShaderMaterial:
	var t := "cuir" if leather else "tissu"
	return ProcMesh.shader_material(CLOTH, {"tint": color, "tex_c": Assets.tex(t + "_c"), "tex_n": Assets.tex(t + "_n"), "sheen": 0.0 if leather else 0.25})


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
		var upper := Basis.from_euler(Vector3(arm, 0.0, -0.13 * side + 0.05 * side * run))
		var fore := _x(lerpf(0.22 + 0.18 * move, 1.45, run) + maxf(arm, 0.0) * 0.35)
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
