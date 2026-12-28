class_name DayNight
extends Node
## Cycle jour/nuit (soleil, lune, ciel nuageux, brume), météo pluvieuse (particules, chaussée mouillée,
## adhérence des véhicules), paramètres globaux des shaders `night` et `wetness`, et rendu réaliste :
## tonemapping ACES, bloom des sources lumineuses, occlusion ambiante, éclairage indirect (SSIL, SDFGI
## en Ultra), brume volumétrique, flou de profondeur au loin, étalonnage des couleurs selon l'heure.
## Quatre niveaux de qualité (menu pause) pour tenir 60 i/s selon la machine.

## Partagé avec les lumières créées après coup (phares des véhicules spawnés plus tard).
static var lights_on: bool = false

const DAY_TOP := Color(0.20, 0.35, 0.60)
const DAY_HORIZON := Color(0.62, 0.68, 0.74)
const DUSK_TOP := Color(0.24, 0.31, 0.55)
const DUSK_HORIZON := Color(0.88, 0.60, 0.42)
const NIGHT_TOP := Color(0.03, 0.035, 0.065)
const NIGHT_HORIZON := Color(0.10, 0.085, 0.09) # halo orangé de l'éclairage au sodium
const RAIN_SKY := Color(0.36, 0.38, 0.41)
const DAY_GRADE: Array[Color] = [Color(0.0, 0.004, 0.01), Color(0.198, 0.203, 0.21), Color(0.502, 0.5, 0.49), Color(0.81, 0.8, 0.775), Color(1.0, 0.995, 0.975)]
const DUSK_GRADE: Array[Color] = [Color(0.0, 0.01, 0.03), Color(0.19, 0.195, 0.225), Color(0.52, 0.49, 0.47), Color(0.85, 0.79, 0.72), Color(1.0, 0.975, 0.92)]
const NIGHT_GRADE: Array[Color] = [Color(0.0, 0.008, 0.026), Color(0.19, 0.207, 0.245), Color(0.52, 0.505, 0.49), Color(0.86, 0.80, 0.715), Color(1.0, 0.975, 0.92)]
const WET_GRIP: float = 0.65
const QUALITY_NAMES: Array[String] = ["Bas", "Moyen", "Élevé", "Ultra"]
const SKY_SHADER := "res://src/world/shaders/sky.gdshader"

static var quality: int = 2

@export var minutes_per_day: float = 24.0
var hour: float = 10.0
var raining: bool = false
var wetness: float = 0.0
var overcast: float = 0.0
var night: float = 0.0

var _sun: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
var _attributes: CameraAttributesPractical
var _time: float = 0.0
var _grade := Gradient.new()
var _graded := Vector2(-1.0, -1.0) # nuit et crépuscule du dernier étalonnage calculé
var _rain: GPUParticles3D
var _weather_timer: float = 300.0
var _grip_timer: float = 0.0


## 1 à midi, 0 à 6 h / 18 h, -1 à minuit.
static func sun_height(h: float) -> float:
	return sin((h - 6.0) / 12.0 * PI)


static func night_factor(h: float) -> float:
	return 1.0 - smoothstep(-0.12, 0.1, sun_height(h))



func _ready() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = load(SKY_SHADER) as Shader
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL # reflets du ciel mis à jour sur plusieurs images
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR # teinte du ciel calculée dans _apply : stable quel que soit le pilote
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.sdfgi_cascades = 4 # Ultra : rebonds de lumière entre façades et chaussée
	_env.sdfgi_min_cell_size = 0.4
	_env.sdfgi_use_occlusion = true
	_env.ssr_depth_tolerance = 0.5
	_env.ssr_fade_out = 1.5
	_env.ssao_radius = 1.4
	_env.ssao_intensity = 2.4
	_env.ssao_power = 1.6
	_env.ssil_radius = 6.0
	_env.ssil_intensity = 0.9
	_env.glow_enabled = true # halo autour des sources lumineuses seulement
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.glow_hdr_threshold = 1.0
	_env.glow_hdr_scale = 1.5
	_env.glow_bloom = 0.0
	for level: int in 7:
		_env.set_glow_level(level, [0.0, 0.7, 0.9, 1.0, 0.8, 0.5, 0.0][level])
	_env.fog_enabled = true
	_env.fog_aerial_perspective = 0.35
	_env.volumetric_fog_anisotropy = 0.6 # puits de lumière dans l'axe du soleil
	_env.volumetric_fog_length = 200.0
	_grade.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 0.78, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = _grade
	_env.adjustment_enabled = true
	_env.adjustment_color_correction = ramp
	_attributes = CameraAttributesPractical.new()
	_attributes.dof_blur_far_distance = 600.0
	_attributes.dof_blur_far_transition = 600.0
	_attributes.dof_blur_amount = 0.02
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	world_env.camera_attributes = _attributes
	add_child(world_env)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.2
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 2.6 # sans lui, l'acné d'ombre moucheté le sol
	add_child(_sun)
	set_quality(quality)
	_build_rain()
	_apply(true)


## 0 Bas (FSR 75 %, ni SSAO ni SSR ni brume volumétrique), 1 Moyen, 2 Élevé (SSIL, flou au loin,
## ombres à 250 m), 3 Ultra (illumination globale SDFGI : demande une puce Pro/Max).
func set_quality(q: int) -> void:
	quality = clampi(q, 0, QUALITY_NAMES.size() - 1)
	_env.sdfgi_enabled = quality >= 3
	_env.ssao_enabled = quality >= 1
	_env.ssr_enabled = quality >= 1
	_env.ssr_max_steps = [0, 64, 192, 320][quality] # un pas = un pixel : en dessous, les vitrines n'atteignent pas la chaussée
	_env.volumetric_fog_enabled = quality >= 1
	_env.ssil_enabled = quality >= 2
	_attributes.dof_blur_far_enabled = quality >= 2
	_sun.directional_shadow_max_distance = [100.0, 160.0, 250.0, 300.0][quality]
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality == 0 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 0.75 if quality == 0 else 1.0


func _process(delta: float) -> void:
	_time += delta
	advance(delta)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_rain.global_position = cam.global_position + Vector3.UP * 14.0


func advance(delta: float) -> void:
	hour = fmod(hour + delta * 24.0 / (minutes_per_day * 60.0), 24.0)
	_weather_timer -= delta
	if _weather_timer <= 0.0:
		set_raining(not raining and randf() < 0.45)
	overcast = move_toward(overcast, 1.0 if raining else 0.0, delta / 20.0)
	wetness = move_toward(wetness, 1.0 if raining else 0.0, delta / (45.0 if raining else 240.0))
	_grip_timer -= delta
	if _grip_timer <= 0.0:
		_grip_timer = 1.0
		get_tree().call_group(&"vehicles", &"set", &"grip", lerpf(1.0, WET_GRIP, wetness))
	_apply(false)


func set_raining(on: bool) -> void:
	raining = on
	_weather_timer = randf_range(180.0, 480.0)


func _apply(force: bool) -> void:
	var s := sun_height(hour)
	night = night_factor(hour)
	var dusk := clampf(1.0 - absf(s) / 0.3, 0.0, 1.0) * (1.0 - overcast)
	var top := DAY_TOP.lerp(DUSK_TOP, dusk).lerp(NIGHT_TOP, night)
	var horizon := DAY_HORIZON.lerp(DUSK_HORIZON, dusk).lerp(NIGHT_HORIZON, night)
	var grey := RAIN_SKY * lerpf(1.0, 0.07, night)
	top = top.lerp(grey * 0.85, overcast * 0.8)
	horizon = horizon.lerp(grey, overcast * 0.8)
	_sky.set_shader_parameter(&"top_color", top)
	_sky.set_shader_parameter(&"horizon_color", horizon)
	_sky.set_shader_parameter(&"ground_color", horizon * 0.55)
	_sky.set_shader_parameter(&"cloud_shadow", horizon.lerp(Color(0.32, 0.33, 0.36), 0.5) * lerpf(1.0, 0.6, overcast))
	_sky.set_shader_parameter(&"cloud_light", Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.70, 0.50), dusk).lerp(Color(0.86, 0.94, 1.05), overcast) * lerpf(1.0, 0.5, overcast))
	_sky.set_shader_parameter(&"coverage", lerpf(0.38, 0.95, overcast))
	_sky.set_shader_parameter(&"night", night)
	_sky.set_shader_parameter(&"time", _time)
	_sky.set_shader_parameter(&"dusk", dusk)
	_sky.set_shader_parameter(&"mist", overcast)

	var daylight := s > -0.08 # sinon la même lumière joue la lune, à l'opposé
	var elevation := asin(clampf(absf(s), 0.0, 1.0))
	_sun.rotation = Vector3(-maxf(elevation, 0.06), hour / 24.0 * TAU + (0.0 if daylight else PI), 0.0)
	_sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.60, 0.34), dusk) if daylight else Color(0.55, 0.63, 0.85)
	_sun.light_energy = (lerpf(0.3, 2.7, smoothstep(-0.08, 0.35, s)) if daylight else 0.36) * (1.0 - 0.65 * overcast)
	_env.ambient_light_color = top.lerp(horizon, 0.72).lerp(Color(0.72, 0.69, 0.63), 0.55 * (1.0 - night) * (1.0 - 0.7 * overcast)).lerp(Color(0.17, 0.19, 0.27), night * 0.75) # nuit bleue, contre l'or des lampes
	_env.ambient_light_energy = lerpf(1.9, 5.2, night) * (1.0 - 0.25 * overcast * (1.0 - night))
	_env.fog_light_color = horizon
	_env.fog_sun_scatter = 0.35 * dusk # la brume s'embrase face au soleil couchant
	RenderingServer.global_shader_parameter_set(&"haze", Color(horizon.srgb_to_linear(), lerpf(0.08, 0.9, overcast)))
	RenderingServer.global_shader_parameter_set(&"haze_sun", horizon.lerp(Color(1.0, 0.62, 0.30), dusk).srgb_to_linear())
	RenderingServer.global_shader_parameter_set(&"sun_way", _sun.global_basis.z)
	_env.fog_density = 0.0007 + 0.0045 * overcast
	_env.volumetric_fog_albedo = Color(0.9, 0.9, 0.9)
	_env.volumetric_fog_density = (0.0015 + 0.008 * overcast) * lerpf(1.0, 2.6, night * (1.0 - 0.6 * overcast)) * 0.35 # légère brume, dense sous la pluie
	_env.volumetric_fog_ambient_inject = lerpf(0.2, 0.03, night) # l'ambiance de nuit, forte, blanchirait la brume
	_env.tonemap_exposure = lerpf(0.62 + 0.3 * overcast, 0.95, night) # pupille ouverte
	_env.glow_intensity = lerpf(0.35, 0.65, night)
	_env.adjustment_saturation = lerpf(1.06, 1.12, maxf(night, dusk))
	if absf(night - _graded.x) + absf(dusk - _graded.y) > 0.02:
		_graded = Vector2(night, dusk)
		for i: int in 5: # ombres froides, lumières chaudes, contraste de pellicule
			_grade.set_color(i, DAY_GRADE[i].lerp(DUSK_GRADE[i], dusk).lerp(NIGHT_GRADE[i], night))
	RenderingServer.global_shader_parameter_set(&"night", night)
	RenderingServer.global_shader_parameter_set(&"wetness", wetness)

	var want_lights := night > 0.45
	if force or want_lights != lights_on:
		lights_on = want_lights
		get_tree().call_group(&"night_lights", &"set_visible", lights_on)
	_rain.emitting = raining and overcast > 0.25
	_rain.amount_ratio = overcast


func _build_rain() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(25.0, 0.5, 25.0)
	process.direction = Vector3(0.1, -1.0, 0.0)
	process.spread = 4.0
	process.initial_velocity_min = 22.0
	process.initial_velocity_max = 28.0
	var drop := QuadMesh.new()
	drop.size = Vector2(0.009, 0.42)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.8, 0.88, 0.22)
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # pas de goutte géante devant l'objectif
	mat.distance_fade_min_distance = 1.5
	mat.distance_fade_max_distance = 5.0
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = mat
	_rain = GPUParticles3D.new()
	_rain.process_material = process
	_rain.draw_pass_1 = drop
	_rain.amount = 5000
	_rain.lifetime = 1.0
	_rain.local_coords = false
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-30.0, -40.0, -30.0), Vector3(60.0, 50.0, 60.0))
	add_child(_rain)
