class_name SoundSynth
extends Node

## Zero-dependency procedural WAV synthesizer for medieval jousting combat audio:
## - 14 crisp 16-bit PCM combat, UI, and rhythmic warhorse hoofbeat SFX via a 12-voice pool
## - Seamless 8-second looping medieval Dorian lute/harp & kettle-drum tournament BGM
## - Independent SFX & BGM volume controls + headless leak-free playback guard

const SAMPLE_RATE: int = 22050
const BGM_SAMPLE_RATE: int = 11025
const VOICE_POOL_SIZE: int = 12

var muted: bool = false
var bgm_enabled: bool = true
var sfx_volume: float = 0.85
var bgm_volume: float = 0.55

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_stream: AudioStreamWAV = null
var _hoof_timer: float = 0.0
var _hoof_alt: bool = false


func _ready() -> void:
	for i in range(VOICE_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	add_child(_bgm_player)
	_bake_all_streams()
	_bgm_stream = _bake_bgm_stream()
	_bgm_player.stream = _bgm_stream
	_sync_bgm_playback()


func _exit_tree() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
	_bgm_stream = null
	_streams.clear()


func apply_audio_settings(is_muted: bool, is_bgm_on: bool, sfx_vol: float, bgm_vol: float) -> void:
	muted = is_muted
	bgm_enabled = is_bgm_on
	sfx_volume = clampf(sfx_vol, 0.0, 1.0)
	bgm_volume = clampf(bgm_vol, 0.0, 1.0)
	_sync_bgm_playback()


func _sync_bgm_playback() -> void:
	if not is_instance_valid(_bgm_player):
		return
	var lin := bgm_volume * 0.42
	_bgm_player.volume_db = linear_to_db(maxf(0.0005, lin))
	var should_play := (not muted) and bgm_enabled and bgm_volume > 0.01 and DisplayServer.get_name() != "headless"
	if should_play:
		if not _bgm_player.playing and _bgm_stream != null:
			_bgm_player.stream = _bgm_stream
			_bgm_player.play()
	else:
		if _bgm_player.playing:
			_bgm_player.stop()


func ensure_bgm_playing() -> void:
	_sync_bgm_playback()


func play(sfx_name: String, volume_db: float = -6.0, pitch_jitter: float = 0.06) -> void:
	if muted or sfx_volume <= 0.01 or DisplayServer.get_name() == "headless" or not _streams.has(sfx_name) or _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db + linear_to_db(maxf(0.01, sfx_volume))
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


func tick_hoofbeats(speed: float, in_play: bool, airborne: bool, dt: float) -> void:
	if not in_play or airborne or speed < 2.4 or muted or sfx_volume <= 0.01:
		_hoof_timer = minf(_hoof_timer, 0.08)
		return
	_hoof_timer -= dt
	if _hoof_timer <= 0.0:
		_hoof_alt = not _hoof_alt
		var spd_u := clampf((speed - 2.4) / 6.5, 0.0, 1.0)
		var vol := lerpf(-22.0, -14.5, spd_u) + (0.8 if _hoof_alt else -0.8)
		play("hoof_step", vol, 0.10)
		# Gallop cadence: alternating short/long beat pairs when near top speed
		var base_int := lerpf(0.30, 0.14, spd_u)
		_hoof_timer = base_int * (0.78 if _hoof_alt else 1.22)


func get_bgm_stream() -> AudioStreamWAV:
	return _bgm_stream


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
	_streams["hoof_step"] = _make_wav(0.065, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := exp(-t * 52.0) * minf(1.0, u * 10.0)
		var thud := sin(TAU * lerpf(165.0, 62.0, u) * t) * 0.72
		var clop := sin(TAU * 430.0 * t) * 0.28 * exp(-t * 75.0)
		return (thud + clop) * env * 0.52
	)
	_streams["ui_click"] = _make_wav(0.05, func(t: float, dur: float) -> float:
		var u := t / dur
		var env := exp(-t * 68.0)
		return (sin(TAU * lerpf(860.0, 520.0, u) * t) * 0.6 + sin(TAU * 1320.0 * t) * 0.2) * env * 0.35
	)


func _bake_bgm_stream() -> AudioStreamWAV:
	# 8-second (16 half-second beats at 120 BPM) seamless D-Dorian medieval tournament loop:
	# Plucked lute melody + open-fifth warm horn/drone + soft tournament kettle drum pulse.
	const DUR: float = 8.0
	const STEP: float = 0.25 # 32 eighth-note steps
	var melody_hz: Array[float] = [
		293.66, 0.0, 349.23, 392.00, 440.00, 0.0, 392.00, 349.23,
		329.63, 0.0, 392.00, 349.23, 329.63, 293.66, 261.63, 0.0,
		293.66, 0.0, 440.00, 523.25, 493.88, 440.00, 392.00, 0.0,
		440.00, 392.00, 349.23, 329.63, 293.66, 0.0, 220.00, 0.0,
	]
	var bass_hz: Array[float] = [
		146.83, 146.83, 130.81, 130.81,
		116.54, 130.81, 146.83, 110.00,
	]
	var count := int(DUR * BGM_SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(BGM_SAMPLE_RATE)
		var step_idx := int(floor(t / STEP)) % melody_hz.size()
		var step_t := fmod(t, STEP)
		var m_freq: float = melody_hz[step_idx]
		var lute := 0.0
		if m_freq > 0.0:
			var l_env := exp(-step_t * 9.5) * minf(1.0, step_t * 140.0)
			lute = (sin(TAU * m_freq * t) * 0.65 + sin(TAU * m_freq * 2.0 * t) * 0.24 + sin(TAU * m_freq * 3.0 * t) * 0.08) * l_env

		var bar_half := int(floor(t)) % bass_hz.size()
		var b_freq: float = bass_hz[bar_half]
		var bh_t := fmod(t, 1.0)
		var drone_env := 0.55 + 0.45 * exp(-bh_t * 2.2)
		var drone := (sin(TAU * b_freq * t) * 0.55 + sin(TAU * b_freq * 1.5 * t) * 0.25) * drone_env * 0.34

		var beat_t := fmod(t, 0.5)
		var beat_num := int(floor(t * 2.0)) % 4
		var drum := 0.0
		if (beat_num == 0 or beat_num == 2) and beat_t < 0.18:
			var d_env := exp(-beat_t * 26.0)
			var df := lerpf(118.0, 54.0, minf(1.0, beat_t * 6.0))
			drum = sin(TAU * df * beat_t) * d_env * (0.42 if beat_num == 0 else 0.28)
		elif beat_num == 3 and beat_t > 0.25 and beat_t < 0.38:
			var bt2 := beat_t - 0.25
			drum = sin(TAU * 155.0 * bt2) * exp(-bt2 * 38.0) * 0.16

		# Gentle edge crossfade over 10ms so loop seam is completely click-free
		var edge := minf(1.0, minf(t / 0.01, (DUR - t) / 0.01))
		var sample := clampf((lute * 0.46 + drone + drum) * 0.58 * edge, -1.0, 1.0)
		data.encode_s16(i * 2, int(round(sample * 32767.0)))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BGM_SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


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
