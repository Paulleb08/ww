class_name Radio
extends AudioStreamPlayer
## Autoradio : quatre stations de musique générée en temps réel (AudioStreamGenerator).
## Chaque station = tempo, gamme, grille d'accords, motifs de batterie (pas de double-croche)
## et timbre du lead ; la mélodie est tirée au sort par mesure (phrases qui se répètent).
## X en voiture passe à la station suivante, puis coupe la radio.

const RATE: float = 16000.0 # son « autoradio » et coût CPU réduit
const STATIONS: Array[Dictionary] = [
	{"name": "Loire FM", "genre": "électro-pop", "bpm": 118.0, "root": 45, "scale": [0, 2, 3, 5, 7, 8, 10], "chords": [0, 5, 2, 6],
		"kick": "x...x...x...x...", "snare": "....x.......x...", "hat": "..x...x...x...x.", "bass": "x.x.x.x.x.x.x.x.", "wave": 1, "density": 0.45, "drive": 0.2},
	{"name": "Radio Seine", "genre": "jazz manouche", "bpm": 150.0, "root": 50, "scale": [0, 2, 4, 5, 7, 9, 11], "chords": [1, 4, 0, 5],
		"kick": "x.......x.......", "snare": "................", "hat": "x..x.xx..x.xx..x", "bass": "x...x...x...x...", "wave": 3, "density": 0.6, "drive": 0.0},
	{"name": "Garonne Rock", "genre": "rock", "bpm": 132.0, "root": 40, "scale": [0, 2, 4, 5, 7, 9, 10], "chords": [0, 6, 3, 4],
		"kick": "x.....x.x.......", "snare": "....x.......x...", "hat": "x.x.x.x.x.x.x.x.", "bass": "x.x.x.x.x.x.x.x.", "wave": 2, "density": 0.35, "drive": 0.8},
	{"name": "Massilia Hip-Hop", "genre": "rap", "bpm": 90.0, "root": 43, "scale": [0, 3, 5, 7, 10], "chords": [0, 0, 3, 2],
		"kick": "x.....x...x.....", "snare": "....x.......x...", "hat": "x.x.x.xxx.x.x.x.", "bass": "x.....x...x.....", "wave": 0, "density": 0.3, "drive": 0.3},
]

var station: int = -1 # -1 = éteinte

var _playback: AudioStreamGeneratorPlayback
var _st: Dictionary
var _step_len: float = 0.0
var _clock: float = 0.0 # échantillons écoulés dans le pas courant
var _step: int = 0
var _bar: int = 0
var _melody: PackedInt32Array = PackedInt32Array()
var _rng := RandomNumberGenerator.new()
# Voix : [phase, fréquence, enveloppe]
var _kick := Vector3.ZERO
var _snare := Vector3.ZERO
var _hat := Vector3.ZERO
var _bass := Vector3.ZERO
var _lead := Vector3.ZERO
var _pad_freq := PackedFloat32Array([0.0, 0.0, 0.0])
var _pad_phase := PackedFloat32Array([0.0, 0.0, 0.0])
var _prev_noise: float = 0.0
var _bass_lp: float = 0.0


static func midi_hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.15
	stream = gen
	volume_db = -6.0


## Station suivante ; après la dernière, la radio s'éteint.
func next_station() -> void:
	tune(station + 1 if station + 1 < STATIONS.size() else -1)


func tune(index: int) -> void:
	station = index
	if index < 0:
		stop()
		return
	_st = STATIONS[index]
	_step_len = RATE * 60.0 / float(_st["bpm"]) / 4.0
	_bar = randi_range(0, 7) # on prend le morceau en cours de route
	_step = 0
	_clock = 0.0
	_start_bar()
	if not playing:
		play()
	_playback = get_stream_playback()


func station_name() -> String:
	return "Radio éteinte" if station < 0 else "%s · %s" % [STATIONS[station]["name"], STATIONS[station]["genre"]]


func _process(_delta: float) -> void:
	if station >= 0 and _playback != null:
		var frames := _playback.get_frames_available()
		if frames > 0:
			_playback.push_buffer(render(frames))


## Génère n échantillons stéréo (identiques à gauche et à droite).
func render(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	var drive: float = _st["drive"]
	var wave: int = _st["wave"]
	var kick_decay := exp(-1.0 / (0.16 * RATE))
	var snare_decay := exp(-1.0 / (0.09 * RATE))
	var hat_decay := exp(-1.0 / (0.03 * RATE))
	var bass_decay := exp(-1.0 / (0.3 * RATE))
	var lead_decay := exp(-1.0 / (0.22 * RATE))
	for i: int in n:
		_clock += 1.0
		if _clock >= _step_len:
			_clock -= _step_len
			_step += 1
			if _step >= 16:
				_step = 0
				_bar += 1
				_start_bar()
			_trigger()
		var noise := randf_range(-1.0, 1.0)
		# Grosse caisse : sinus à hauteur descendante.
		_kick.y = 45.0 + 110.0 * _kick.z * _kick.z
		_kick.x = fmod(_kick.x + _kick.y / RATE, 1.0)
		var s := sin(TAU * _kick.x) * _kick.z * 0.9
		_kick.z *= kick_decay
		s += (noise * 0.6 + sin(TAU * 190.0 * _clock / RATE) * 0.3) * _snare.z * 0.5
		_snare.z *= snare_decay
		s += (noise - _prev_noise) * _hat.z * 0.12
		_prev_noise = noise
		_hat.z *= hat_decay
		_bass.x = fmod(_bass.x + _bass.y / RATE, 1.0)
		_bass_lp += ((1.0 if _bass.x < 0.5 else -1.0) - _bass_lp) * 0.12 # carré filtré
		s += _bass_lp * _bass.z * 0.32
		_bass.z = maxf(_bass.z * bass_decay, 0.0)
		_lead.x = fmod(_lead.x + _lead.y / RATE, 1.0)
		s += _osc(wave, _lead.x) * _lead.z * 0.22
		_lead.z *= lead_decay
		for v: int in 3:
			_pad_phase[v] = fmod(_pad_phase[v] + _pad_freq[v] / RATE, 1.0)
			s += sin(TAU * _pad_phase[v]) * 0.045
		if drive > 0.0:
			s *= 1.0 + drive * 3.0
		s = s / (1.0 + absf(s)) # saturation douce, jamais d'écrêtage dur
		out[i] = Vector2(s, s)
	return out


func _osc(wave: int, ph: float) -> float:
	match wave:
		1:
			return 1.0 if ph < 0.5 else -1.0
		2:
			return ph * 2.0 - 1.0
		3: # triangle (corde pincée douce)
			return 1.0 - 4.0 * absf(ph - 0.5)
	return sin(TAU * ph)


func _degree(d: int, octave: int) -> int:
	var scale: Array = _st["scale"]
	var count := scale.size()
	return int(_st["root"]) + int(scale[posmod(d, count)]) + 12 * (octave + floori(float(d) / count))


## Accord de la mesure et mélodie tirée au sort (graine = station + mesure modulo 8).
func _start_bar() -> void:
	var chords: Array = _st["chords"]
	var chord: int = chords[_bar % chords.size()]
	for v: int in 3:
		_pad_freq[v] = midi_hz(_degree(chord + v * 2, 1))
	_rng.seed = station * 1000 + _bar % 8
	_melody.resize(16)
	var density: float = _st["density"]
	for k: int in 16:
		_melody[k] = _degree(chord + _rng.randi_range(0, 6), 2) if _rng.randf() < density else -1


func _trigger() -> void:
	var k := _step
	if String(_st["kick"])[k] == "x":
		_kick = Vector3(0.0, 0.0, 1.0)
	if String(_st["snare"])[k] == "x":
		_snare.z = 1.0
	if String(_st["hat"])[k] == "x":
		_hat.z = 1.0
	if String(_st["bass"])[k] == "x":
		var chords: Array = _st["chords"]
		var walk := (k / 4) * 2 if _st["name"] == "Radio Seine" else 0 # basse marchante
		_bass.y = midi_hz(_degree(int(chords[_bar % chords.size()]) + walk, 0))
		_bass.z = 1.0
	if _melody[k] >= 0:
		_lead.y = midi_hz(_melody[k])
		_lead.z = 1.0
