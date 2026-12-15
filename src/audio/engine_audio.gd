class_name EngineAudio
extends AudioStreamPlayer3D
## Bruit moteur synthétisé (AudioStreamGenerator) de la voiture conduite par le joueur :
## 4 cylindres = 2 explosions par tour, harmoniques en dents de scie, souffle à l'accélération.

const RATE: float = 11025.0

var car: Vehicle
var throttle: float = 0.0

var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0
var _lp: float = 0.0


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	stream = gen
	unit_size = 8.0
	volume_db = -4.0
	play()
	_playback = get_stream_playback()


func _process(_delta: float) -> void:
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var buf := PackedVector2Array()
	buf.resize(frames)
	var f := car.rpm / 60.0 * 2.0
	var load_mix := 0.35 + 0.65 * throttle
	for i: int in frames:
		_phase = fmod(_phase + f / RATE, 1.0)
		var saw := _phase * 2.0 - 1.0
		var raw := saw + 0.5 * (fmod(_phase * 2.0, 1.0) * 2.0 - 1.0) + randf_range(-0.4, 0.4) * throttle
		_lp += (raw - _lp) * 0.25
		var s := _lp * load_mix * 0.5
		buf[i] = Vector2(s, s)
	_playback.push_buffer(buf)
