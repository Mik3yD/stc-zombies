extends Node
## Plays every sound effect and the music. Created and owned by the Game autoload (Game.audio).
## Implements: production/epics/stc-zombies/story-001-sounds-and-music.md
## Sound names, files, volumes, pool sizes and groan timing all come from data/audio.json.
##
## Performance: no zombie owns a player. Effects use small fixed pools of players (a sound is
## dropped when its pool is full), and groans are driven by ONE timer here that picks one
## nearby living zombie at a time, so cost does not grow with the zombie count.

const CONFIG_PATH := "res://data/audio.json"
const AUDIO_DIR := "res://assets/audio/"

var _streams := {}
var _volumes := {}
var _weapon_sounds := {}
var _groan_sounds: Array = []
var _groan_min := 1.0
var _groan_max := 2.0
var _max_distance := 30.0
var _unit_size := 6.0
var _perk_jingle := {}
var _pitch_variation := 0.0
var _music_name := ""
var _groan_timer := 0.0

var _sfx_players: Array[AudioStreamPlayer] = []
## Gunshots get their own voices; when all are busy the oldest is cut, so automatic fire
## never drops a shot and never starves the other effects.
var _gun_players: Array[AudioStreamPlayer] = []
var _gun_next := 0
var _gun_pitch_variation := 0.0
var _groan_players: Array[AudioStreamPlayer3D] = []
## groan player -> the zombie whose moan it is playing (the moan follows it, and stops when it dies).
var _groan_owner := {}
var _groan_cfg: Dictionary = {}
var _death_players: Array[AudioStreamPlayer3D] = []
var _music: AudioStreamPlayer
## Zombie attack snarls (data/audio.json "attack").
var _attack_cfg: Dictionary = {}
var _attack_players: Array[AudioStreamPlayer3D] = []
var _board_sounds: Array = []
var _downed_loop := ""
## Downed player -> the feeding loop playing at them.
var _downed_players := {}
var _ambience_name := ""
var _ambience: AudioStreamPlayer


func _ready() -> void:
	var cfg := _load_config()
	if cfg.is_empty():
		return
	_weapon_sounds = cfg["weapons"]
	_groan_sounds = cfg["groan"]["sounds"]
	_groan_min = cfg["groan"]["interval_min"]
	_groan_max = cfg["groan"]["interval_max"]
	_groan_cfg = cfg["groan"]
	_max_distance = cfg["spatial"]["max_distance"]
	_unit_size = cfg["spatial"]["unit_size"]
	_perk_jingle = cfg.get("perk_jingle", {})
	_pitch_variation = cfg["spatial"]["pitch_variation"]
	_music_name = cfg["music"]
	_attack_cfg = cfg.get("attack", {})
	_board_sounds = cfg.get("board_sounds", [])
	_downed_loop = str(cfg.get("downed_loop", ""))
	_ambience_name = str(cfg.get("ambience", ""))
	_gun_pitch_variation = float(cfg.get("gun_pitch_variation", 0.0))

	for sound_name in cfg["sounds"]:
		var entry: Dictionary = cfg["sounds"][sound_name]
		var path: String = AUDIO_DIR + String(entry["file"])
		if not ResourceLoader.exists(path):
			push_warning("Audio: missing sound file %s (sound '%s')" % [path, sound_name])
			continue
		_streams[sound_name] = load(path)
		_volumes[sound_name] = float(entry["volume_db"])

	# The imported files carry no loop points, so the loops repeat the whole clip (the cutting
	# tool crossfades their ends into their starts).
	for loop_name in [_music_name, _ambience_name, _downed_loop]:
		var ls := _streams.get(loop_name) as AudioStreamWAV
		if ls:
			ls.loop_mode = AudioStreamWAV.LOOP_FORWARD
			ls.loop_begin = 0
			ls.loop_end = int(ls.get_length() * ls.mix_rate)

	for i in int(cfg["sfx_pool_size"]):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	for i in int(cfg.get("gun_voices", 4)):
		var g := AudioStreamPlayer.new()
		add_child(g)
		_gun_players.append(g)
	_groan_players = _make_pool_3d(int(cfg["groan"]["max_voices"]), cfg["spatial"]["unit_size"], _max_distance)
	_death_players = _make_pool_3d(int(cfg["death_voices"]), cfg["spatial"]["unit_size"], _max_distance)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	add_child(_ambience)
	_attack_players = _make_pool_3d(int(_attack_cfg.get("voices", 3)), cfg["spatial"]["unit_size"], _max_distance)


func _process(delta: float) -> void:
	_follow_groans()
	_update_downed_loops()
	if _groan_sounds.is_empty() or not Game.running or Game.is_game_over:
		return
	_groan_timer -= delta
	if _groan_timer > 0.0:
		return
	_groan_timer = randf_range(_groan_min, _groan_max)
	var zombies := get_tree().get_nodes_in_group("zombies")
	if zombies.is_empty():
		return
	var z: Node3D = zombies.pick_random()
	if Game.player == null or z.global_position.distance_to(Game.player.global_position) > _max_distance:
		return
	_groan(z)


## The zombie's own voice: picked the first time it groans and kept for its life.
## {"sounds": its voice_sounds moans, "pitch": its pitch}.
func voice_of(z: Node3D) -> Dictionary:
	if z.has_meta("groan_voice"):
		return z.get_meta("groan_voice")
	var pool := _groan_sounds.duplicate()
	pool.shuffle()
	var v := {"sounds": pool.slice(0, maxi(1, int(_groan_cfg.get("voice_sounds", 2)))),
		"pitch": float(_groan_cfg.get("boss_pitch", 0.7)) if "boss_name" in z
			else randf_range(float(_groan_cfg.get("voice_pitch_min", 0.85)), float(_groan_cfg.get("voice_pitch_max", 1.15)))}
	z.set_meta("groan_voice", v)
	return v


## One moan from zombie z, in its own voice, from a free groan voice (dropped if none is free).
## Never two at once from the same zombie.
func _groan(z: Node3D) -> void:
	if z in _groan_owner.values():
		return
	var v := voice_of(z)
	var sound_name: String = v["sounds"].pick_random()
	var stream := _lookup(sound_name)
	if stream == null:
		return
	for p in _groan_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = _volumes[sound_name]
			p.pitch_scale = float(v["pitch"]) * (1.0 + randf_range(-0.03, 0.03))
			p.global_position = z.global_position
			p.play()
			_groan_owner[p] = z
			return


## Zombie z starts swiping at a player: a snarl in its own voice (its groan pitch), cutting off its
## moan. At most one every "attack" "cooldown" seconds per zombie; dropped if every voice is busy.
func zombie_attack(z: Node3D) -> void:
	var sounds: Array = _attack_cfg.get("sounds", [])
	if sounds.is_empty() or _streams.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(z.get_meta("attack_sound_at", -100000)) < int(float(_attack_cfg.get("cooldown", 2.5)) * 1000.0):
		return
	var sound_name: String = sounds.pick_random()
	var stream := _lookup(sound_name)
	if stream == null:
		return
	for p in _attack_players:
		if not p.playing:
			z.set_meta("attack_sound_at", now)
			for g: AudioStreamPlayer3D in _groan_owner.keys():
				if _groan_owner[g] == z:
					g.stop()
					_groan_owner.erase(g)
			p.stream = stream
			p.volume_db = _volumes[sound_name]
			p.pitch_scale = float(voice_of(z)["pitch"]) * (1.0 + randf_range(-0.03, 0.03))
			p.global_position = z.global_position
			p.play()
			return


## A board nailed back over a window at pos.
func board_hammer(pos: Vector3) -> void:
	if not _board_sounds.is_empty():
		play_at(_board_sounds.pick_random(), pos)


## Zombies feeding, looping quietly at each downed player until they're back up (or out).
func _update_downed_loops() -> void:
	var stream := _lookup(_downed_loop) if _downed_loop != "" and not _streams.is_empty() else null
	var want := {}
	if stream and Game.running and not Game.is_game_over:
		for pl: Node3D in Game.players:
			if is_instance_valid(pl) and pl.downed and not pl.dead:
				want[pl] = true
	for pl in _downed_players.keys():
		if not want.has(pl):
			_downed_players[pl].queue_free()
			_downed_players.erase(pl)
	for pl: Node3D in want:
		if not _downed_players.has(pl):
			var p := AudioStreamPlayer3D.new()
			p.unit_size = _unit_size
			p.max_distance = _max_distance
			p.stream = stream
			p.volume_db = _volumes[_downed_loop]
			add_child(p)
			p.global_position = pl.global_position
			p.play()
			_downed_players[pl] = p
		else:
			_downed_players[pl].global_position = pl.global_position


## Moans move with their zombies, and stop when the zombie dies or is gone.
func _follow_groans() -> void:
	for p: AudioStreamPlayer3D in _groan_owner.keys():
		var z = _groan_owner[p]
		if not p.playing:
			_groan_owner.erase(p)
		elif not is_instance_valid(z) or z.get("state") == z.State.DEAD:
			p.stop()
			_groan_owner.erase(p)
		else:
			p.global_position = z.global_position


## Plays a non-positional sound by its name in data/audio.json. Dropped if all voices are busy.
func play(sound_name: String) -> void:
	var stream := _lookup(sound_name)
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = _volumes[sound_name]
			p.play()
			return


## Plays a sound on a caller's own positional player (the Mystery Box keeps one so it can
## stop its jingle). Sets it up with the shared distance falloff the first time.
func play_on(player: AudioStreamPlayer3D, sound_name: String) -> void:
	var stream := _lookup(sound_name)
	if stream == null:
		return
	player.max_distance = _max_distance
	player.unit_size = _unit_size
	player.stream = stream
	player.volume_db = _volumes[sound_name]
	player.play()


## Plays a sound positioned in the world (used for zombie deaths).
func play_at(sound_name: String, pos: Vector3) -> void:
	_play_3d(_death_players, sound_name, pos)


## Plays a weapon's fire sound (kind "fire"). Reload sounds play frame by frame, see reload_events.
func play_weapon(weapon_id: String, kind: String) -> void:
	if _streams.is_empty():
		return
	if not _weapon_sounds.has(weapon_id):
		push_warning("Audio: no sounds configured for weapon '%s'" % weapon_id)
		return
	if _gun_players.is_empty():
		play(_weapon_sounds[weapon_id][kind])
	else:
		_play_gun(_weapon_sounds[weapon_id][kind])


## Plays a weapon's sound positioned in the world (a teammate's gunfire).
func play_weapon_at(weapon_id: String, kind: String, pos: Vector3) -> void:
	if _streams.is_empty() or not _weapon_sounds.has(weapon_id):
		return
	play_at(_weapon_sounds[weapon_id][kind], pos)


## The perk machine jingle timing from data/audio.json "perk_jingle" (empty if not set).
func perk_jingle_config() -> Dictionary:
	return _perk_jingle


## A weapon's reload sounds as [NZ:P animation frame, sound name] pairs (empty if none).
func reload_events(weapon_id: String) -> Array:
	return _weapon_sounds.get(weapon_id, {}).get("reload", [])


## The [start, end] frame timeline for a weapon with no animated model (empty if not set).
func reload_timeline(weapon_id: String) -> Array:
	return _weapon_sounds.get(weapon_id, {}).get("reload_frames", [])


## Plays a gunshot on the next gun voice in turn (round-robin, so the one cut is the oldest),
## with a slight random pitch so repeated shots don't sound identical.
func _play_gun(sound_name: String) -> void:
	var stream := _lookup(sound_name)
	if stream == null:
		return
	var p := _gun_players[_gun_next]
	_gun_next = (_gun_next + 1) % _gun_players.size()
	p.stream = stream
	p.volume_db = _volumes[sound_name]
	p.pitch_scale = 1.0 + randf_range(-_gun_pitch_variation, _gun_pitch_variation)
	p.play()


## Starts the looping music bed and the ambience under it (no-op for one already playing).
func start_music() -> void:
	var stream := _lookup(_music_name)
	if stream and not _music.playing:
		_music.stream = stream
		_music.volume_db = _volumes[_music_name]
		_music.play()
	var amb := _lookup(_ambience_name) if _ambience_name != "" and not _streams.is_empty() else null
	if amb and not _ambience.playing:
		_ambience.stream = amb
		_ambience.volume_db = _volumes[_ambience_name]
		_ambience.play()


## Stops the music and the ambience (called on game over).
func stop_music() -> void:
	if _music:
		_music.stop()
	if _ambience:
		_ambience.stop()


func _lookup(sound_name: String) -> AudioStream:
	if _streams.is_empty():
		return null  # config or files failed to load; the warning was already pushed
	if not _streams.has(sound_name):
		push_warning("Audio: unknown or missing sound '%s'" % sound_name)
		return null
	return _streams[sound_name]


func _play_3d(pool: Array[AudioStreamPlayer3D], sound_name: String, pos: Vector3) -> void:
	var stream := _lookup(sound_name)
	if stream == null:
		return
	for p in pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = _volumes[sound_name]
			p.pitch_scale = 1.0 + randf_range(-_pitch_variation, _pitch_variation)
			p.global_position = pos
			p.play()
			return


# area_mask is left at its 4.7 default (0): no Area3D bus overrides are used.
func _make_pool_3d(count: int, unit_size: float, max_distance: float) -> Array[AudioStreamPlayer3D]:
	var pool: Array[AudioStreamPlayer3D] = []
	for i in count:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = unit_size
		p.max_distance = max_distance
		add_child(p)
		pool.append(p)
	return pool


func _load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("Audio: %s is missing, the game will be silent" % CONFIG_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary:
		push_warning("Audio: %s is not valid JSON, the game will be silent" % CONFIG_PATH)
		return {}
	return parsed
