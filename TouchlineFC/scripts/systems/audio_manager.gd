extends Node

## Autoload singleton: Procedural 16-bit retro SFX & adaptive stadium audio manager.
## Synthesizes crisp AudioStreamWAV tones, pitch foley, and seamless crowd ambience at startup.
## 100% WebGL 2 & Android safe with pooled polyphony and randomized pitch/volume variation.

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 5

var is_muted: bool = false
var _sfx_gain_db: float = 0.0
var _crowd_gain_db: float = 0.0
var _sfx_muted_by_vol: bool = false
var _crowd_muted_by_vol: bool = false

var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0

var _crowd_loop_player: AudioStreamPlayer
var _crowd_swell_player: AudioStreamPlayer
var _crowd_target_db: float = -80.0
var _crowd_current_db: float = -80.0
var _crowd_swell_fade_timer: float = 0.0
var _crowd_swell_fade_dur: float = 0.0
var _crowd_swell_start_db: float = -10.0
var _crowd_active: bool = false

var _vary_rng := RandomNumberGenerator.new()

var _sfx_click: AudioStreamWAV
var _sfx_pack_rip: AudioStreamWAV
var _sfx_flip_common: AudioStreamWAV
var _sfx_flip_rare: AudioStreamWAV
var _sfx_flip_epic: AudioStreamWAV
var _sfx_flip_legendary: AudioStreamWAV

var _sfx_goal: AudioStreamWAV
var _sfx_whistle: AudioStreamWAV
var _sfx_pass_kick: AudioStreamWAV
var _sfx_long_kick: AudioStreamWAV
var _sfx_shot_kick: AudioStreamWAV
var _sfx_post_clang: AudioStreamWAV
var _sfx_gk_save: AudioStreamWAV
var _sfx_tackle: AudioStreamWAV
var _sfx_crowd_loop: AudioStreamWAV
var _sfx_crowd_roar: AudioStreamWAV
var _sfx_crowd_ooh: AudioStreamWAV


func _ready() -> void:
	_vary_rng.seed = 2026

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_sfx_pool.append(p)

	_crowd_loop_player = AudioStreamPlayer.new()
	_crowd_loop_player.volume_db = -80.0
	add_child(_crowd_loop_player)

	_crowd_swell_player = AudioStreamPlayer.new()
	_crowd_swell_player.volume_db = -10.0
	add_child(_crowd_swell_player)

	_sfx_click = _build_tone_sequence([[520.0, 0.035, 0.25]], true)
	_sfx_pack_rip = _build_noise_sweep(0.16, 0.35)
	_sfx_flip_common = _build_tone_sequence([[392.0, 0.06, 0.28]], false)
	_sfx_flip_rare = _build_tone_sequence([[523.25, 0.06, 0.30], [659.25, 0.11, 0.32]], false)
	_sfx_flip_epic = _build_tone_sequence([[523.25, 0.06, 0.30], [659.25, 0.06, 0.32], [783.99, 0.16, 0.36]], false)
	_sfx_flip_legendary = _build_tone_sequence([
		[523.25, 0.06, 0.32],
		[659.25, 0.06, 0.34],
		[783.99, 0.07, 0.36],
		[1046.50, 0.26, 0.42],
	], false)

	_sfx_goal = _build_tone_sequence([
		[440.0, 0.08, 0.34],
		[554.37, 0.08, 0.34],
		[659.25, 0.10, 0.36],
		[880.0, 0.28, 0.38],
	], true)
	_sfx_whistle = _build_ref_whistle(0.24, 0.26)
	_sfx_pass_kick = _build_ball_kick(0.07, 185.0, 72.0, 0.38, 0.18)
	_sfx_long_kick = _build_ball_kick(0.115, 145.0, 52.0, 0.44, 0.28)
	_sfx_shot_kick = _build_ball_kick(0.105, 225.0, 58.0, 0.50, 0.36)
	_sfx_post_clang = _build_post_clang(0.36, 0.42)
	_sfx_gk_save = _build_gk_save(0.12, 0.40)
	_sfx_tackle = _build_tackle_scuff(0.085, 0.30)

	_sfx_crowd_loop = _build_stadium_crowd_loop(4.0, 0.40)
	_sfx_crowd_roar = _build_crowd_swell(1.65, 0.52, true)
	_sfx_crowd_ooh = _build_crowd_swell(0.75, 0.38, false)

	_crowd_loop_player.stream = _sfx_crowd_loop


func _process(delta: float) -> void:
	var crowd_off: bool = is_muted or _crowd_muted_by_vol or not _crowd_active
	var desired_db: float = -80.0 if crowd_off else (_crowd_target_db + _crowd_gain_db)
	var lerp_speed: float = 3.5 if desired_db > _crowd_current_db else 1.8
	_crowd_current_db = lerpf(_crowd_current_db, desired_db, clampf(delta * lerp_speed, 0.0, 1.0))
	_crowd_loop_player.volume_db = _crowd_current_db

	if _crowd_swell_fade_timer > 0.0:
		_crowd_swell_fade_timer = maxf(0.0, _crowd_swell_fade_timer - delta)
		var t: float = 1.0 - (_crowd_swell_fade_timer / maxf(0.05, _crowd_swell_fade_dur))
		_crowd_swell_player.volume_db = lerpf(_crowd_swell_start_db, -60.0, t)
		if _crowd_swell_fade_timer <= 0.0:
			_crowd_swell_player.stop()

	if not crowd_off:
		if not _crowd_loop_player.playing:
			_crowd_loop_player.play()
	elif _crowd_current_db < -72.0 and _crowd_loop_player.playing:
		_crowd_loop_player.stop()


func apply_settings(muted: bool, sfx_vol: float, crowd_vol: float) -> void:
	is_muted = muted
	var sv: float = clampf(sfx_vol, 0.0, 1.0)
	var cv: float = clampf(crowd_vol, 0.0, 1.0)
	_sfx_muted_by_vol = sv <= 0.001
	_crowd_muted_by_vol = cv <= 0.001
	_sfx_gain_db = -80.0 if _sfx_muted_by_vol else linear_to_db(sv)
	_crowd_gain_db = -80.0 if _crowd_muted_by_vol else linear_to_db(cv)
	if is_muted or _crowd_muted_by_vol:
		_crowd_swell_player.stop()
	if is_muted or _sfx_muted_by_vol:
		for p in _sfx_pool:
			p.stop()


func toggle_mute() -> void:
	is_muted = not is_muted
	if is_muted:
		_crowd_swell_player.stop()
		for p in _sfx_pool:
			p.stop()


func set_match_crowd_ambience(active: bool, intensity01: float = 0.45) -> void:
	_crowd_active = active
	_crowd_target_db = lerpf(-28.0, -17.5, clampf(intensity01, 0.0, 1.0)) if active else -80.0


func play_click() -> void:
	_play(_sfx_click, -9.0, 0.04)


func play_pack_rip() -> void:
	_play(_sfx_pack_rip, -7.0, 0.06)


func play_goal() -> void:
	_play(_sfx_goal, -8.5, 0.0)
	_play_crowd_swell(_sfx_crowd_roar, -8.0)


func play_whistle() -> void:
	_play(_sfx_whistle, -11.5, 0.03)


func play_pass() -> void:
	_play(_sfx_pass_kick, -10.5, 0.11, 1.8)


func play_long_kick() -> void:
	_play(_sfx_long_kick, -8.5, 0.08, 1.5)


func play_shot() -> void:
	_play(_sfx_shot_kick, -6.5, 0.07, 1.2)


func play_tackle() -> void:
	_play(_sfx_tackle, -11.5, 0.12, 2.0)


func play_post_clang() -> void:
	_play(_sfx_post_clang, -6.5, 0.03)
	_play_crowd_swell(_sfx_crowd_ooh, -10.0)


func play_save(parried: bool) -> void:
	_play(_sfx_gk_save, -7.5, 0.08)
	if parried:
		_play_crowd_swell(_sfx_crowd_ooh, -12.0)


func play_crowd_ooh() -> void:
	_play_crowd_swell(_sfx_crowd_ooh, -13.0)


func play_crowd_roar() -> void:
	_play_crowd_swell(_sfx_crowd_roar, -9.5)


func play_card_flip(rarity: int) -> void:
	var sfx: AudioStreamWAV = _sfx_flip_common
	match rarity:
		CharacterEnums.PlayerRarity.RARE: sfx = _sfx_flip_rare
		CharacterEnums.PlayerRarity.EPIC: sfx = _sfx_flip_epic
		CharacterEnums.PlayerRarity.LEGENDARY: sfx = _sfx_flip_legendary
	_play(sfx, -8.0, 0.0)


func _play(stream: AudioStreamWAV, base_db: float = -8.0, pitch_var: float = 0.06, db_var: float = 1.0) -> void:
	if is_muted or _sfx_muted_by_vol or stream == null:
		return
	var target: AudioStreamPlayer = _sfx_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	var pitch_jitter: float = (_vary_rng.randf() * 2.0 - 1.0) * pitch_var if pitch_var > 0.0 else 0.0
	var db_jitter: float = (_vary_rng.randf() * 2.0 - 1.0) * db_var if db_var > 0.0 else 0.0
	target.stream = stream
	target.pitch_scale = 1.0 + pitch_jitter
	target.volume_db = base_db + _sfx_gain_db + db_jitter
	target.play()


func _play_crowd_swell(stream: AudioStreamWAV, base_db: float) -> void:
	if is_muted or _crowd_muted_by_vol or stream == null:
		return
	var eff_db: float = base_db + _crowd_gain_db
	_crowd_swell_fade_timer = 0.0
	_crowd_swell_start_db = eff_db
	_crowd_swell_player.stream = stream
	_crowd_swell_player.volume_db = eff_db
	_crowd_swell_player.pitch_scale = 0.96 + _vary_rng.randf() * 0.08
	_crowd_swell_player.play()


func fade_out_crowd_swell(duration: float = 0.85) -> void:
	if not _crowd_swell_player.playing:
		return
	_crowd_swell_start_db = _crowd_swell_player.volume_db
	_crowd_swell_fade_dur = maxf(0.15, duration)
	_crowd_swell_fade_timer = _crowd_swell_fade_dur


static func _make_wav(pcm: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.data = pcm
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SAMPLE_RATE
	w.stereo = false
	var sample_count: int = int(pcm.size() / 2)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	w.loop_begin = 0
	# Godot's AudioStreamPlaybackWAV mixer reads up to loop_end inclusively,
	# so setting loop_end = sample_count reads past the end of data (SIGSEGV on Android).
	w.loop_end = maxi(0, sample_count - 1) if loop else 0
	return w


static func _write_i16(pcm: PackedByteArray, sample_idx: int, value: float) -> void:
	var s: int = int(clampf(value * 32767.0, -32767.0, 32767.0))
	pcm.encode_s16(sample_idx * 2, s)


static func _build_tone_sequence(notes: Array, square: bool) -> AudioStreamWAV:
	var total: int = 0
	for n in notes:
		total += int(SAMPLE_RATE * float(n[1]))
	var pcm := PackedByteArray()
	pcm.resize(total * 2)
	var cursor: int = 0
	for n in notes:
		var freq: float = float(n[0])
		var dur: float = float(n[1])
		var amp: float = float(n[2])
		var count: int = int(SAMPLE_RATE * dur)
		for i in range(count):
			var t: float = float(i) / float(SAMPLE_RATE)
			var env: float = 1.0 - (float(i) / float(count))
			var raw: float = sin(TAU * freq * t)
			var wave: float = (1.0 if raw >= 0.0 else -1.0) * 0.65 if square else raw
			_write_i16(pcm, cursor, wave * amp * env)
			cursor += 1
	return _make_wav(pcm)


static func _build_noise_sweep(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var prev: float = 0.0
	for i in range(count):
		var env: float = sin((float(i) / float(count)) * PI)
		var white: float = rng.randf() * 2.0 - 1.0
		var smooth: float = prev * 0.55 + white * 0.45
		prev = smooth
		_write_i16(pcm, i, smooth * amp * env)
	return _make_wav(pcm)


static func _build_ref_whistle(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm: float = float(i) / float(count)
		var env: float = (norm / 0.08) if norm < 0.08 else (((1.0 - norm) / 0.15) if norm > 0.85 else 1.0)
		var trill: float = sin(TAU * 34.0 * t)
		var freq: float = 2560.0 + trill * 140.0
		phase += TAU * freq / float(SAMPLE_RATE)
		var am: float = 0.72 + 0.28 * trill
		_write_i16(pcm, i, sin(phase) * am * amp * env)
	return _make_wav(pcm)


static func _build_ball_kick(duration: float, start_hz: float, end_hz: float, amp: float, snap_amt: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start_hz * 17.0)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var norm: float = float(i) / float(count)
		var freq: float = lerpf(start_hz, end_hz, pow(norm, 0.45))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body: float = sin(phase) * exp(-norm * 6.5)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lp * 0.45 + white * 0.55
		var snap: float = lp * exp(-norm * 28.0) * snap_amt
		_write_i16(pcm, i, (body + snap) * amp)
	return _make_wav(pcm)


static func _build_post_clang(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var norm: float = float(i) / float(count)
		var env: float = exp(-norm * 6.2)
		var ring: float = sin(TAU * 815.0 * t) * 0.55 + sin(TAU * 1295.0 * t) * 0.35 + sin(TAU * 1940.0 * t) * 0.16
		var knock: float = (rng.randf() * 2.0 - 1.0) * exp(-norm * 40.0) * 0.45
		_write_i16(pcm, i, (ring * env + knock) * amp)
	return _make_wav(pcm)


static func _build_gk_save(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 444
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var norm: float = float(i) / float(count)
		var freq: float = lerpf(160.0, 65.0, norm)
		phase += TAU * freq / float(SAMPLE_RATE)
		var thump: float = sin(phase) * exp(-norm * 7.5) * 0.68
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lp * 0.62 + white * 0.38
		var slap: float = lp * exp(-norm * 14.0) * 0.62
		_write_i16(pcm, i, (thump + slap) * amp)
	return _make_wav(pcm)


static func _build_tackle_scuff(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i in range(count):
		var norm: float = float(i) / float(count)
		var env: float = sin(norm * PI) * (1.0 - norm * 0.35)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lp * 0.72 + white * 0.28
		_write_i16(pcm, i, lp * env * amp)
	return _make_wav(pcm)


static func _build_stadium_crowd_loop(duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var raw := PackedFloat32Array()
	raw.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5551
	var b0: float = 0.0
	var b1: float = 0.0
	var b2: float = 0.0
	var hp_prev: float = 0.0
	var hp_out: float = 0.0
	var lp_out: float = 0.0
	for i in range(count):
		var white: float = rng.randf() * 2.0 - 1.0
		b0 = 0.997 * b0 + white * 0.032
		b1 = 0.985 * b1 + white * 0.036
		b2 = 0.950 * b2 + white * 0.044
		var pink: float = (b0 + b1 + b2) * 2.4
		hp_out = 0.928 * (hp_out + pink - hp_prev)
		hp_prev = pink
		lp_out = lp_out * 0.78 + hp_out * 0.22
		var t: float = float(i) / float(SAMPLE_RATE)
		var wave: float = 0.80 + 0.14 * sin(TAU * t / duration) + 0.06 * sin(TAU * 3.0 * t / duration)
		raw[i] = lp_out * wave
	var fade: int = mini(int(count / 8), int(SAMPLE_RATE * 0.35))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var v: float = raw[i]
		if i < fade:
			var a: float = float(i) / float(fade)
			v = raw[i] * a + raw[count - fade + i] * (1.0 - a)
		_write_i16(pcm, i, v * amp)
	return _make_wav(pcm, true)


static func _build_crowd_swell(duration: float, amp: float, is_roar: bool) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8881 if is_roar else 3331
	var b0: float = 0.0
	var b1: float = 0.0
	var b2: float = 0.0
	for i in range(count):
		var norm: float = float(i) / float(count)
		var env: float = ((norm / 0.12) if norm < 0.12 else pow(1.0 - (norm - 0.12) / 0.88, 1.35)) if is_roar else sin(pow(norm, 0.72) * PI)
		var white: float = rng.randf() * 2.0 - 1.0
		b0 = 0.992 * b0 + white * 0.055
		b1 = 0.960 * b1 + white * 0.075
		b2 = 0.880 * b2 + white * (0.14 if is_roar else 0.09)
		var crowd: float = (b0 + b1 + b2) * (1.85 if is_roar else 1.45)
		_write_i16(pcm, i, crowd * env * amp)
	return _make_wav(pcm)
