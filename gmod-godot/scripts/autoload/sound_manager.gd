extends Node

## Procedural Source-inspired sound synthesizer using AudioStreamWAV.

const SAMPLE_RATE := 22050
const MAX_CONCURRENT_3D := 14

var _streams: Dictionary = {}
var _ui_player: AudioStreamPlayer
var _hum_player: AudioStreamPlayer
var _thruster_player: AudioStreamPlayer
var _active_3d: int = 0


func _ready() -> void:
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = "Master"
	add_child(_ui_player)

	_hum_player = AudioStreamPlayer.new()
	_hum_player.volume_db = -16.0
	add_child(_hum_player)

	_thruster_player = AudioStreamPlayer.new()
	_thruster_player.volume_db = -14.0
	add_child(_thruster_player)

	_prebuild_sounds()


func _prebuild_sounds() -> void:
	_streams["ui_click"] = _gen_tone(660.0, 440.0, 0.045, 0.25, "sine")
	_streams["ui_spawn"] = _gen_tone(320.0, 580.0, 0.08, 0.28, "triangle")
	_streams["ui_undo"] = _gen_tone(520.0, 290.0, 0.09, 0.3, "sine")
	_streams["flashlight"] = _gen_click(0.03, 0.45)
	_streams["physgun_grab"] = _gen_tone(240.0, 420.0, 0.14, 0.32, "saw")
	_streams["physgun_drop"] = _gen_tone(360.0, 170.0, 0.12, 0.28, "sine")
	_streams["physgun_freeze"] = _gen_chime(620.0, 930.0, 0.18, 0.32)
	_streams["physgun_hum"] = _gen_hum(115.0, 0.6, true)
	_streams["gravgun_pull"] = _gen_tone(180.0, 340.0, 0.18, 0.3, "triangle")
	_streams["gravgun_punt"] = _gen_punt()
	_streams["toolgun_fire"] = _gen_toolgun()
	_streams["crowbar_swing"] = _gen_whoosh(0.14, 0.3)
	_streams["crowbar_hit"] = _gen_impact(180.0, 0.14, 0.5)
	_streams["smg_fire"] = _gen_gunshot()
	_streams["ar2_fire"] = _gen_tone(170.0, 62.0, 0.13, 0.62, "saw")
	_streams["crossbow_fire"] = _gen_tone(520.0, 190.0, 0.18, 0.38, "triangle")
	_streams["explosion"] = _gen_explosion()
	_streams["balloon_pop"] = _gen_pop()
	_streams["boing"] = _gen_boing()
	_streams["prop_impact"] = _gen_impact(120.0, 0.11, 0.35)
	_streams["step_concrete"] = _gen_step(160.0, 0.06, 0.22)
	_streams["step_grass"] = _gen_step(95.0, 0.08, 0.16)
	_streams["step_water"] = _gen_splash(0.16, 0.28)
	_streams["thruster_loop"] = _gen_thruster_loop()


func play_ui(sound_name: String, pitch: float = 1.0, volume_db: float = -4.0) -> void:
	if not _streams.has(sound_name):
		return
	_ui_player.stream = _streams[sound_name]
	_ui_player.pitch_scale = pitch
	_ui_player.volume_db = volume_db
	_ui_player.play()


func play_3d(sound_name: String, pos: Vector3, pitch: float = 1.0, volume_db: float = 0.0, max_dist: float = 48.0) -> void:
	if not _streams.has(sound_name) or _active_3d >= MAX_CONCURRENT_3D:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[sound_name]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.unit_size = 5.0
	add_child(p)
	p.global_position = pos
	_active_3d += 1
	p.finished.connect(func():
		_active_3d = maxi(0, _active_3d - 1)
		p.queue_free()
	)
	p.play()


func set_physgun_hum(active: bool) -> void:
	if active:
		if not _hum_player.playing:
			_hum_player.stream = _streams["physgun_hum"]
			_hum_player.play()
	else:
		if _hum_player.playing:
			_hum_player.stop()


func set_thruster_loop(active: bool) -> void:
	if active:
		if not _thruster_player.playing:
			_thruster_player.stream = _streams["thruster_loop"]
			_thruster_player.play()
	else:
		if _thruster_player.playing:
			_thruster_player.stop()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _gen_tone(f0: float, f1: float, dur: float, amp: float, shape: String) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		phase += TAU * f / SAMPLE_RATE
		var env := sin(PI * clampf(t * 8.0, 0.0, 1.0)) * pow(1.0 - t, 1.4)
		var s := 0.0
		match shape:
			"sine":
				s = sin(phase)
			"triangle":
				s = 2.0 * absf(2.0 * fmod(phase / TAU, 1.0) - 1.0) - 1.0
			"saw":
				s = 2.0 * fmod(phase / TAU, 1.0) - 1.0
		buf[i] = s * env * amp
	return _make_wav(buf)


func _gen_chime(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 2.0)
		var s := (sin(TAU * f0 * i / SAMPLE_RATE) + 0.7 * sin(TAU * f1 * i / SAMPLE_RATE)) * 0.55
		buf[i] = s * env * amp
	return _make_wav(buf)


func _gen_click(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 3.0)
		buf[i] = (sin(TAU * 1400.0 * t) * 0.5 + rng.randf_range(-0.5, 0.5)) * env * amp
	return _make_wav(buf)


func _gen_hum(freq: float, dur: float, loop: bool) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var s := sin(TAU * freq * t) * 0.55 + sin(TAU * freq * 2.01 * t) * 0.3 + sin(TAU * 4.0 * t) * 0.1
		buf[i] = s * 0.25
	return _make_wav(buf, loop)


func _gen_punt() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(320.0, 55.0, pow(t, 0.6))
		phase += TAU * f / SAMPLE_RATE
		var env := pow(1.0 - t, 1.8)
		var s := sin(phase) * 0.7 + rng.randf_range(-0.35, 0.35) * (1.0 - t)
		buf[i] = clampf(s * env * 0.75, -1.0, 1.0)
	return _make_wav(buf)


func _gen_toolgun() -> AudioStreamWAV:
	var dur := 0.15
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 2.2)
		var zap := sin(TAU * lerpf(1100.0, 380.0, t) * float(i) / SAMPLE_RATE)
		var snap := rng.randf_range(-0.5, 0.5) * pow(1.0 - t, 5.0)
		buf[i] = (zap * 0.55 + snap) * env * 0.45
	return _make_wav(buf)


func _gen_whoosh(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	var prev := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := sin(PI * t)
		var w := rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, w, 0.25)
		buf[i] = prev * env * amp
	return _make_wav(buf)


func _gen_impact(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 3.0)
		var clang := sin(TAU * freq * float(i) / SAMPLE_RATE) * 0.5 + sin(TAU * freq * 2.37 * float(i) / SAMPLE_RATE) * 0.3
		var thud := rng.randf_range(-0.6, 0.6) * pow(1.0 - t, 5.0)
		buf[i] = (clang + thud) * env * amp
	return _make_wav(buf)


func _gen_gunshot() -> AudioStreamWAV:
	var dur := 0.16
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 3.4)
		var punch := sin(TAU * lerpf(240.0, 55.0, t) * float(i) / SAMPLE_RATE) * 0.5
		var crack := rng.randf_range(-1.0, 1.0) * 0.75
		buf[i] = clampf((punch + crack) * env * 0.65, -1.0, 1.0)
	return _make_wav(buf)


func _gen_explosion() -> AudioStreamWAV:
	var dur := 0.95
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 1.65)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.08 + 0.15 * (1.0 - t))
		var boom := sin(TAU * lerpf(85.0, 24.0, t) * float(i) / SAMPLE_RATE) * 0.6
		buf[i] = clampf((lp * 1.4 + boom) * env * 0.9, -1.0, 1.0)
	return _make_wav(buf)


func _gen_pop() -> AudioStreamWAV:
	var dur := 0.07
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 4.0)
		buf[i] = (sin(TAU * lerpf(700.0, 180.0, t) * t) * 0.6 + rng.randf_range(-0.6, 0.6)) * env * 0.7
	return _make_wav(buf)


func _gen_boing() -> AudioStreamWAV:
	var dur := 0.26
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(260.0, 620.0, sin(t * PI * 0.7)) + sin(t * 45.0) * 35.0
		phase += TAU * f / SAMPLE_RATE
		buf[i] = sin(phase) * pow(1.0 - t, 1.5) * 0.4
	return _make_wav(buf)


func _gen_step(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 2.8)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		buf[i] = (lp * 0.7 + sin(TAU * freq * float(i) / SAMPLE_RATE) * 0.3) * env * amp
	return _make_wav(buf)


func _gen_splash(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var env := sin(PI * clampf(t * 4.0, 0.0, 1.0)) * pow(1.0 - t, 1.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22)
		buf[i] = lp * env * amp
	return _make_wav(buf)


func _gen_thruster_loop() -> AudioStreamWAV:
	var dur := 0.4
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var lp := 0.0
	for i in n:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var roar := sin(TAU * 92.0 * float(i) / SAMPLE_RATE) * 0.25
		buf[i] = clampf((lp * 0.8 + roar) * 0.4, -1.0, 1.0)
	return _make_wav(buf, true)
