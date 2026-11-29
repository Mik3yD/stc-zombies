extends SceneTree
## Generates PLACEHOLDER sound effects and music into res://assets/audio/ as 16-bit mono WAV files.
## Run: <godot> --headless --path . -s res://tools/generate_sounds.gd
## Files are named by role so real recordings can replace them 1:1 (same file name).
## Every file is peak-normalised; loudness is set in data/audio.json, not here.
## Implements: production/epics/stc-zombies/story-001-sounds-and-music.md

const RATE := 22050
const OUT_DIR := "res://assets/audio/"

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 20261128  # fixed so regenerated files are identical
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# Guns: name = (duration, start Hz, end Hz, noise gain, noise brightness 0..1)
	_save("gun_pistol", _gunshot(0.14, 260.0, 90.0, 0.8, 0.7))
	_save("gun_rifle", _gunshot(0.18, 200.0, 60.0, 1.0, 0.6))
	_save("gun_smg", _gunshot(0.09, 300.0, 120.0, 0.8, 0.8))
	_save("gun_shotgun", _gunshot(0.34, 150.0, 45.0, 1.4, 0.35))
	_save("gun_revolver", _gunshot(0.26, 170.0, 50.0, 1.0, 0.5))
	_save("gun_mg", _gunshot(0.13, 140.0, 55.0, 1.0, 0.45))
	_save("gun_sniper", _gunshot(0.6, 120.0, 30.0, 1.2, 0.3))
	_save("gun_plasma", _plasma_shot())

	_save("reload_pistol", _clicks([0.0, 0.3, 0.55], [900.0, 1400.0, 600.0], 0.05))
	_save("reload_rifle", _clicks([0.0, 0.45, 0.8, 1.05], [800.0, 1200.0, 500.0, 1500.0], 0.06))
	_save("reload_shotgun", _clicks([0.1, 0.4, 0.7, 1.05], [1100.0, 1100.0, 1100.0, 350.0], 0.07))
	_save("reload_mg", _clicks([0.0, 0.5, 1.0, 1.5, 2.0], [500.0, 900.0, 700.0, 450.0, 1300.0], 0.09))
	_save("reload_plasma", _plasma_reload())

	_save("zombie_groan_1", _groan(1.0, 85.0, 0.8, 4.0, 0.25))
	_save("zombie_groan_2", _groan(1.25, 100.0, 0.7, 5.0, 0.35))
	_save("zombie_groan_3", _groan(0.9, 70.0, 0.85, 6.0, 0.2))
	_save("zombie_death", _groan(0.7, 120.0, 0.3, 7.0, 0.5))

	_save("knife_swing", _whoosh(0.25))
	_save("purchase", _purchase())
	_save("powerup_pickup", _powerup())
	_save("round_start", _round_jingle())
	_save("game_over", _game_over())
	_save("music_loop", _music())
	print("Sounds written to ", OUT_DIR)
	quit()


# ---------------------------------------------------------------- building blocks
func _gunshot(dur: float, f0: float, f1: float, noise_gain: float, brightness: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(f0, f1, k) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * brightness
		var env := minf(float(i) / (RATE * 0.002), 1.0) * pow(1.0 - k, 3.0)
		out[i] = (sin(phase) * 0.6 + lp * noise_gain) * env
	return out


func _plasma_shot() -> PackedFloat32Array:
	var n := int(0.32 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(1400.0, 180.0, k) / RATE
		var sq := 1.0 if sin(phase) >= 0.0 else -1.0
		var env := minf(float(i) / (RATE * 0.003), 1.0) * pow(1.0 - k, 2.0)
		out[i] = (sin(phase) * 0.6 + sq * 0.25) * env
	return out


func _plasma_reload() -> PackedFloat32Array:
	var n := int(0.8 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(300.0, 1300.0, k * k) / RATE
		out[i] = sin(phase) * sin(k * PI) * 0.6
	return _place(out, _click(1800.0, 0.05), 0.75)


## One short mechanical click: a noise burst plus a tone with a fast decay.
func _click(freq: float, dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var k := float(i) / n
		out[i] = (_rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * freq * i / RATE) * 0.5) * pow(1.0 - k, 5.0)
	return out


func _clicks(times: Array, freqs: Array, dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in times.size():
		out = _place(out, _click(freqs[i], dur), times[i])
	return out


## Low raspy sawtooth with vibrato and a falling pitch. rasp 0..1 mixes in noise.
func _groan(dur: float, base: float, end_ratio: float, vib_hz: float, rasp: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / RATE
		phase += base * lerpf(1.0, end_ratio, k) * (1.0 + 0.05 * sin(TAU * vib_hz * t)) / RATE
		var raw := (2.0 * fposmod(phase, 1.0) - 1.0) * (1.0 - rasp) + _rng.randf_range(-1.0, 1.0) * rasp
		lp += (raw - lp) * 0.12
		out[i] = lp * minf(k / 0.15, 1.0) * minf((1.0 - k) / 0.25, 1.0)
	return out


func _whoosh(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.5, sin(k * PI))
		out[i] = lp * sin(k * PI)
	return out


## wave: 0 sine, 1 square, 2 sawtooth. Linear attack and release avoid clicks.
func _tone(freq: float, dur: float, wave: int, attack: float, release: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var cycle := fposmod(freq * t, 1.0)
		var s := sin(TAU * cycle)
		if wave == 1:
			s = 1.0 if cycle < 0.5 else -1.0
		elif wave == 2:
			s = 2.0 * cycle - 1.0
		out[i] = s * minf(t / attack, 1.0) * minf((dur - t) / release, 1.0)
	return out


## Adds src into dst starting at at_sec, growing dst if needed.
func _place(dst: PackedFloat32Array, src: PackedFloat32Array, at_sec: float, gain: float = 1.0) -> PackedFloat32Array:
	var start := int(at_sec * RATE)
	if dst.size() < start + src.size():
		dst.resize(start + src.size())
	for i in src.size():
		dst[start + i] += src[i] * gain
	return dst


# ---------------------------------------------------------------- jingles and music
func _purchase() -> PackedFloat32Array:
	var out := _place(PackedFloat32Array(), _tone(1046.0, 0.12, 0, 0.003, 0.1), 0.0)
	return _place(out, _tone(1568.0, 0.35, 0, 0.003, 0.3), 0.09)


func _powerup() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for i in notes.size():
		var d := 0.3 if i == notes.size() - 1 else 0.09
		out = _place(out, _tone(notes[i], d, 1, 0.003, 0.05), i * 0.08, 0.5)
	return out


## Minor arpeggio rising over a low drone, ~1.6 s.
func _round_jingle() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var notes := [220.0, 261.63, 329.63, 440.0]
	for i in notes.size():
		var d := 0.9 if i == notes.size() - 1 else 0.3
		out = _place(out, _tone(notes[i], d, 0, 0.01, d * 0.8), i * 0.28)
		out = _place(out, _tone(notes[i] * 0.5, d, 1, 0.01, d * 0.8), i * 0.28, 0.25)
	return out


func _game_over() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var notes := [440.0, 349.23, 329.63, 220.0]
	for i in notes.size():
		var d := 1.2 if i == notes.size() - 1 else 0.5
		out = _place(out, _tone(notes[i], d, 2, 0.02, d * 0.7), i * 0.5, 0.5)
		out = _place(out, _tone(notes[i] * 0.5, d, 0, 0.02, d * 0.7), i * 0.5)
	return out


## 10 s loop: four minor chords, bass, a slow pulse and a sparse high ping.
## Every note fades in and out inside its own chord, so the loop point is silent.
func _music() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var chord_len := 2.5
	var chords := [
		[110.0, [220.0, 261.63, 329.63]],
		[87.31, [174.61, 220.0, 261.63]],
		[98.0, [196.0, 246.94, 293.66]],
		[82.41, [164.81, 196.0, 246.94]],
	]
	for c in chords.size():
		var at: float = c * chord_len
		var root: float = chords[c][0]
		out = _place(out, _tone(root, chord_len, 0, 0.3, 0.5), at, 0.6)
		for note in chords[c][1]:
			out = _place(out, _tone(note, chord_len, 0, 0.5, 0.6), at, 0.18)
			out = _place(out, _tone(note * 1.004, chord_len, 0, 0.5, 0.6), at, 0.18)
		for beat in 2:
			out = _place(out, _gunshot(0.25, 90.0, 40.0, 0.0, 0.2), at + 0.1 + beat * 1.25, 0.5)
		out = _place(out, _tone(chords[c][1][2] * 2.0, 0.8, 0, 0.01, 0.7), at + 1.5, 0.12)
	return out


# ---------------------------------------------------------------- output
func _save(sound_name: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var f := FileAccess.open(OUT_DIR + sound_name + ".wav", FileAccess.WRITE)
	if f == null:
		push_error("Cannot write %s%s.wav" % [OUT_DIR, sound_name])
		return
	f.store_string("RIFF")
	f.store_32(36 + data.size())
	f.store_string("WAVE")
	f.store_string("fmt ")
	f.store_32(16)
	f.store_16(1)  # PCM
	f.store_16(1)  # mono
	f.store_32(RATE)
	f.store_32(RATE * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_string("data")
	f.store_32(data.size())
	f.store_buffer(data)
	f.close()
