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

	# Gunshots, reload, knife, Mystery Box and perk vend/drink sounds are NZ:P recordings in
	# assets/audio/nzp/ (see its README), not generated here.

	_save("zombie_groan_1", _groan(1.0, 85.0, 0.8, 4.0, 0.25))
	_save("zombie_groan_2", _groan(1.25, 100.0, 0.7, 5.0, 0.35))
	_save("zombie_groan_3", _groan(0.9, 70.0, 0.85, 6.0, 0.2))
	_save("zombie_death", _groan(0.7, 120.0, 0.3, 7.0, 0.5))

	_save("purchase", _purchase())
	_save("powerup_pickup", _powerup())
	_save("round_start", _round_jingle())
	_save("game_over", _game_over())
	_save("music_loop", _music())
	# Perk machine jingles: original tunes, one per perk (not NZ:P's, which cover another game's).
	_save("perk_jingle_tough_nut", _perk_jingle(PERK_TOUGH_NUT, 96.0, 2, 0.55))
	_save("perk_jingle_fast_hands", _perk_jingle(PERK_FAST_HANDS, 168.0, 1, 0.35))
	_save("perk_jingle_rapid_fire", _perk_jingle(PERK_RAPID_FIRE, 144.0, 2, 0.4))
	_save("perk_jingle_second_chance", _perk_jingle(PERK_SECOND_CHANCE, 112.0, 0, 0.5))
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


## One short mechanical click: a noise burst plus a tone with a fast decay.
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


## Perk jingle tunes: [semitones from A4, start beat, beats long]; a bass note every bar follows
## the lowest note of that bar an octave and a fifth down.
## Tough Nut Cola: a slow, heavy minor march.
const PERK_TOUGH_NUT := [[-12, 0, 1], [-12, 1, 0.5], [-9, 1.5, 0.5], [-5, 2, 1], [-7, 3, 1],
	[-9, 4, 0.5], [-7, 4.5, 0.5], [-5, 5, 1], [0, 6, 1.5], [-12, 8, 2]]
## Fast Hands Fizz: a quick, bouncy major run up and back down.
const PERK_FAST_HANDS := [[0, 0, 0.5], [4, 0.5, 0.5], [7, 1, 0.5], [12, 1.5, 0.5], [7, 2, 0.5],
	[4, 2.5, 0.5], [9, 3, 0.5], [7, 3.5, 0.5], [4, 4, 0.5], [2, 4.5, 0.5], [4, 5, 0.5],
	[0, 5.5, 0.5], [7, 6, 0.5], [12, 6.5, 1.5]]
## Rapid Fire Root Beer: a driving, repeated-note riff.
const PERK_RAPID_FIRE := [[-5, 0, 0.5], [-5, 0.5, 0.5], [-5, 1, 0.5], [-2, 1.5, 0.5], [0, 2, 1],
	[-5, 3, 0.5], [-5, 3.5, 0.5], [-5, 4, 0.5], [-2, 4.5, 0.5], [3, 5, 1], [2, 6, 0.5],
	[0, 6.5, 0.5], [-2, 7, 0.5], [0, 7.5, 1.5]]
## Second Chance Soda: a gentle, hopeful lullaby.
const PERK_SECOND_CHANCE := [[4, 0, 1], [7, 1, 1], [9, 2, 2], [7, 4, 1], [4, 5, 1], [2, 6, 2],
	[4, 8, 1], [9, 9, 1], [7, 10, 2]]


## Plays a perk tune over a bass line, with a fizz of bubbles at the end. wave: 0 sine, 1 square,
## 2 saw; gate is how much of each note sounds (staccato below 1).
func _perk_jingle(tune: Array, bpm: float, wave: int, gate: float) -> PackedFloat32Array:
	var beat := 60.0 / bpm
	var out := PackedFloat32Array()
	var end := 0.0
	var bars := {}
	for n in tune:
		var f := 440.0 * pow(2.0, float(n[0]) / 12.0)
		var at: float = n[1] * beat
		var d: float = maxf(n[2] * beat * gate, 0.08)
		out = _place(out, _tone(f, d, wave, 0.005, d * 0.6), at, 0.5)
		out = _place(out, _tone(f * 2.0, d, 0, 0.005, d * 0.6), at, 0.12)
		var bar := int(n[1] / 4.0)
		bars[bar] = minf(bars.get(bar, 99.0), float(n[0]))
		end = maxf(end, at + n[2] * beat)
	for bar in bars:
		var root := 440.0 * pow(2.0, (bars[bar] - 19.0) / 12.0)
		var bar_len := minf(4.0 * beat, end - bar * 4.0 * beat)
		out = _place(out, _tone(root, bar_len, 1, 0.01, bar_len * 0.5), bar * 4.0 * beat, 0.3)
	# Bubbles: short rising blips with a random pitch.
	for i in 10:
		var f := _rng.randf_range(900.0, 2200.0)
		out = _place(out, _bubble(f), end + i * 0.045, 0.12)
	return out


func _bubble(freq: float) -> PackedFloat32Array:
	var n := int(0.05 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * freq * (1.0 + k) / RATE
		out[i] = sin(phase) * (1.0 - k)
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
