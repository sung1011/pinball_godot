class_name SoundSynth
extends Node

## Zero-dependency procedural WAV synthesizer for medieval jousting combat audio.
## Generates compact 16-bit PCM AudioStreamWAV assets at startup and plays them via a voice pool.

const SAMPLE_RATE: int = 22050
const VOICE_POOL_SIZE: int = 12

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in range(VOICE_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_bake_all_streams()


func _exit_tree() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_streams.clear()


func play(sfx_name: String, volume_db: float = -6.0, pitch_jitter: float = 0.06) -> void:
	if muted or DisplayServer.get_name() == "headless" or not _streams.has(sfx_name) or _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


func _bake_all_streams() -> void:
	_streams["lance_hit"] = _make_wav(0.18, func(t: float, dur: float) -> float:
		var env := exp(-t * 22.0)
		var metal := sin(TAU * 920.0 * t) * 0.45 + sin(TAU * 1480.0 * t) * 0.30
		var thud := sin(TAU * lerpf(190.0, 65.0, t / dur) * t) * 0.65
		return (metal + thud) * env * 0.6
	)
	_streams["joust_win"] = _make_wav(0.36, func(t: float, _dur: float) -> float:
		var env := exp(-t * 9.0)
		var ring := sin(TAU * 587.3 * t) * 0.40 + sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 1318.5 * t) * 0.25
		return ring * env * 0.65
	)
	_streams["wall_hit"] = _make_wav(0.12, func(t: float, dur: float) -> float:
		var env := exp(-t * 32.0)
		var f := lerpf(150.0, 52.0, t / dur)
		return sin(TAU * f * t) * env * 0.55
	)
	_streams["hook_latch"] = _make_wav(0.24, func(t: float, _dur: float) -> float:
		var env := exp(-t * 14.0)
		var clink := sin(TAU * 1650.0 * t) * 0.45 + sin(TAU * 2340.0 * t) * 0.35
		var rattle := sin(TAU * 420.0 * t) * 0.25 * (0.5 + 0.5 * sin(TAU * 36.0 * t))
		return (clink + rattle) * env * 0.55
	)
	_streams["stab"] = _make_wav(0.11, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := sin(PI * u) * exp(-t * 12.0)
		var sweep := sin(TAU * lerpf(740.0, 320.0, u) * t)
		return sweep * env * 0.45
	)
	_streams["shove_slam"] = _make_wav(0.26, func(t: float, dur: float) -> float:
		var env := exp(-t * 13.0)
		var boom := sin(TAU * lerpf(160.0, 48.0, t / dur) * t) * 0.75
		var clang := sin(TAU * 520.0 * t) * 0.25 * exp(-t * 20.0)
		return (boom + clang) * env * 0.7
	)
	_streams["brake_launch"] = _make_wav(0.24, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := (1.0 - u) * exp(-t * 6.0)
		var f := lerpf(240.0, 780.0, u)
		return (sin(TAU * f * t) * 0.6 + sin(TAU * f * 1.5 * t) * 0.3) * env * 0.55
	)
	_streams["ult_stomp"] = _make_wav(0.32, func(t: float, dur: float) -> float:
		var env := exp(-t * 8.5)
		var bass := sin(TAU * lerpf(135.0, 42.0, t / dur) * t) * 0.75
		var horn := (sin(TAU * 220.0 * t) + 0.5 * sin(TAU * 330.0 * t)) * 0.25
		return (bass + horn) * env * 0.65
	)
	_streams["bell_gong"] = _make_wav(0.65, func(t: float, _dur: float) -> float:
		var env := exp(-t * 4.5)
		var s := sin(TAU * 261.6 * t) * 0.40 + sin(TAU * 523.2 * t) * 0.30 + sin(TAU * 784.0 * t) * 0.20 + sin(TAU * 1046.5 * t) * 0.12
		return s * env * 0.65
	)
	_streams["potion"] = _make_wav(0.30, func(t: float, dur: float) -> float:
		var u := t / dur
		var freq := 523.25 if u < 0.33 else (659.25 if u < 0.66 else 783.99)
		var env := exp(-t * 7.0)
		return sin(TAU * freq * t) * env * 0.50
	)
	_streams["knockout"] = _make_wav(0.45, func(t: float, dur: float) -> float:
		var u := t / dur
		var f := 392.0 if u < 0.45 else 523.25
		var env := exp(-t * 5.2)
		return (sin(TAU * f * t) * 0.55 + sin(TAU * f * 1.5 * t) * 0.30) * env * 0.60
	)
	_streams["gates_open"] = _make_wav(0.48, func(t: float, dur: float) -> float:
		var u := t / dur
		var f := 330.0 if u < 0.32 else (440.0 if u < 0.64 else 587.33)
		var env := exp(-t * 4.2)
		return (sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.0 * t) * 0.25) * env * 0.55
	)


func _make_wav(duration_sec: float, sample_fn: Callable) -> AudioStreamWAV:
	var count := maxi(1, int(duration_sec * SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var v: float = clampf(float(sample_fn.call(t, duration_sec)), -1.0, 1.0)
		var s16 := int(round(v * 32767.0))
		data.encode_s16(i * 2, s16)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
