class_name Sfx
## Bruitages synthétisés au premier usage (AudioStreamWAV en mémoire, aucun fichier) :
## coups de feu, explosion, choc de carrosserie, impact sur un corps et sirène deux tons (en boucle).

const RATE: int = 22050

static var _cache: Dictionary = {}


static func stream(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _synth(id)
	return _cache[id]


## Son ponctuel 3D, libéré à la fin de la lecture.
static func play(parent: Node, id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(id)
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.unit_size = 12.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


static func _synth(id: StringName) -> AudioStreamWAV:
	var length := 1.2 if id == &"siren" else (0.6 if id == &"crash" else (2.6 if id == &"blast" else 0.4))
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	for i: int in n:
		var t := float(i) / RATE
		var noise := randf_range(-1.0, 1.0)
		var v := 0.0
		match id:
			&"shot": # claquement sec + souffle grave
				low += (noise - low) * 0.35
				v = noise * exp(-t * 60.0) * 0.8 + low * exp(-t * 14.0) * 0.9 + sin(TAU * 70.0 * t) * exp(-t * 20.0) * 0.6
			&"crash": # tôle froissée : bruit filtré + résonances métalliques
				low += (noise - low) * 0.12
				v = low * exp(-t * 7.0) * 1.6 + (sin(TAU * 523.0 * t) + sin(TAU * 787.0 * t) * 0.7) * exp(-t * 9.0) * 0.25
			&"blast": # claquement, puis grondement qui descend et roule entre les façades
				low += (noise - low) * lerpf(0.22, 0.015, minf(t * 1.4, 1.0))
				v = noise * exp(-t * 45.0) * 0.7 + low * exp(-t * 1.7) * 3.4 + sin(TAU * (34.0 * t + 6.0 * (1.0 - exp(-t * 7.0)))) * exp(-t * 2.6) * 0.9
			&"hit":
				low += (noise - low) * 0.08
				v = low * exp(-t * 18.0) * 2.0 + sin(TAU * 95.0 * t) * exp(-t * 25.0) * 0.5
			&"siren": # deux tons français : la (435 Hz) / ré (580 Hz), 0,6 s chacun
				var ph := TAU * (435.0 if t < 0.6 else 580.0) * t
				v = (sin(ph) + sin(ph * 3.0) / 3.0 + sin(ph * 5.0) / 5.0) * 0.45
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if id == &"siren":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
