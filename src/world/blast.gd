class_name Blast
extends Node3D
## Explosion : éclair, boule de feu, panache de fumée, poussière rasante, étincelles et gravats. Se libère seule.

const LIFE: float = 9.0

static var _flame: ShaderMaterial
static var _spark: StandardMaterial3D
static var _rubble: StandardMaterial3D

var _light: OmniLight3D


## Matières et son calculés au chargement : la première explosion ne fige pas l'image.
static func warm() -> void:
	Sfx.stream(&"blast")
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	var fast := FastNoiseLite.new()
	fast.noise_type = FastNoiseLite.TYPE_PERLIN
	fast.frequency = 0.022
	fast.fractal_octaves = 5
	noise.noise = fast
	_flame = ProcMesh.shader_material("res://src/world/shaders/flame.gdshader", {"turbulence": noise})
	_spark = ProcMesh.material(Color(1.0, 0.55, 0.15), 1.0)
	_spark.emission_enabled = true
	_spark.emission = Color(1.0, 0.45, 0.1)
	_spark.emission_energy_multiplier = 9.0
	_rubble = ProcMesh.material(Color(0.16, 0.15, 0.14), 1.0)


func _ready() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.3)
	_light.omni_range = 34.0
	_light.light_energy = 28.0
	_light.position.y = 1.5
	add_child(_light)
	create_tween().tween_property(_light, "light_energy", 0.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var ball := flames(self, Vector3.UP, 30, 1.25, 3.6) # boule de feu
	_shoot(ball, 180.0, 4.0, 13.0, 1.0)
	ball.damping_min = 7.0
	ball.damping_max = 9.0
	var plume := flames(self, Vector3.UP * 1.5, 34, 6.5, 3.4, 0.45) # panache
	_shoot(plume, 28.0, 1.0, 6.0, 0.7)
	plume.damping_min = 0.8
	plume.damping_max = 1.4
	var dust := flames(self, Vector3.UP * 0.4, 26, 3.2, 2.2, 0.0) # souffle au ras du sol
	_shoot(dust, 180.0, 7.0, 13.0, 1.0)
	dust.flatness = 0.93
	dust.damping_min = 5.0
	dust.damping_max = 7.0
	_bits(_spark, 46, Vector3(0.025, 0.3, 0.025), 9.0, 24.0)
	_bits(_rubble, 40, Vector3(0.16, 0.12, 0.2), 5.0, 15.0)
	Sfx.play(get_parent(), &"blast", global_position, 14.0)
	get_tree().create_timer(LIFE).timeout.connect(queue_free)


## Bouffées de feu ou de fumée (heat = 0 : fumée seule). En continu par défaut : sert aussi aux voitures qui brûlent.
static func flames(parent: Node3D, at: Vector3, amount: int, life: float, size: float, heat: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.22
	p.direction = Vector3.UP
	p.spread = 16.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0.4, 0.9, 0.0) # chaleur et un peu de vent
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(0.25, 1.0))
	grow.add_point(Vector2(1.0, 1.7))
	p.scale_amount_curve = grow
	var ramp := Gradient.new() # rouge = chaleur, alpha = opacité (flame.gdshader)
	ramp.set_color(0, Color(heat, 0.0, 0.0, 0.95))
	ramp.add_point(0.45, Color(heat * 0.45, 0.0, 0.0, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.0, 0.0, 0.0, 0.0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _flame
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _shoot(p: CPUParticles3D, spread: float, slow: float, fast: float, burst: float) -> void:
	p.one_shot = true
	p.explosiveness = burst
	p.spread = spread
	p.initial_velocity_min = slow
	p.initial_velocity_max = fast


func _bits(mat: Material, amount: int, size: Vector3, slow: float, fast: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = slow
	p.initial_velocity_max = fast
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.6
	var box := ProcMesh.box(size) as BoxMesh
	box.material = mat
	p.mesh = box
	add_child(p)
