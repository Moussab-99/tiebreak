extends Node
## Small synthesised sounds, so the project needs no audio files.

const RATE := 44100

var _voices := {}


func _ready() -> void:
	_add("hit", 0.11, [[310.0, 0.55, 38.0], [820.0, 0.30, 60.0]], 0.55, 110.0)
	_add("bounce", 0.09, [[150.0, 0.60, 45.0], [390.0, 0.18, 70.0]], 0.25, 130.0)
	_add("net", 0.16, [[95.0, 0.45, 26.0]], 0.35, 40.0)
	_add("target", 0.40, [[880.0, 0.25, 9.0], [1320.0, 0.20, 8.0]], 0.0, 1.0)
	_applause("applause", 2.6, 900)
	_applause("clap", 1.3, 160)


## `tones` is a list of [frequency, loudness, decay].
func _add(id: String, length: float, tones: Array, noise: float, noise_decay: float) -> void:
	var data := PackedByteArray()
	data.resize(int(length * RATE) * 2)
	for i in int(length * RATE):
		var t := float(i) / RATE
		var v := randf_range(-1.0, 1.0) * noise * exp(-t * noise_decay)
		for tone in tones:
			v += sin(TAU * tone[0] * t) * tone[1] * exp(-t * tone[2])
		data.encode_s16(i * 2, int(clampf(v * minf(t * 2000.0, 1.0), -1.0, 1.0) * 30000.0))
	_store(id, data)


## Many short claps at random moments, swelling and dying away.
func _applause(id: String, length: float, claps: int) -> void:
	var count := int(length * RATE)
	var mix := PackedFloat32Array()
	mix.resize(count)
	for c in claps:
		var at := length * pow(randf(), 1.4) * 0.92
		var loud := randf_range(0.02, 0.09) * minf(at * 6.0, 1.0) * (1.0 - at / length)
		var start := int(at * RATE)
		var low := 0.0
		var tone := randf_range(0.25, 0.6)
		for i in 420:
			if start + i >= count:
				break
			low += (randf_range(-1.0, 1.0) - low) * tone
			mix[start + i] += low * loud * exp(-i * 0.011) * 2.4
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(mix[i], -1.0, 1.0) * 30000.0))
	_store(id, data)


func _store(id: String, data: PackedByteArray) -> void:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = data
	var voice := AudioStreamPlayer.new()
	voice.stream = wave
	add_child(voice)
	_voices[id] = voice


func play(id: String, loudness := 1.0) -> void:
	var voice: AudioStreamPlayer = _voices[id]
	voice.volume_db = linear_to_db(clampf(loudness, 0.05, 1.0))
	voice.pitch_scale = randf_range(0.95, 1.05)
	voice.play()
