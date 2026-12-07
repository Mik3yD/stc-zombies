extends Node
## Talking to the other players: the gamer tag, text chat and open voice chat (lobby and in game).
## A child of the Game autoload ("Game.comms", node "Comms"), so its RPCs are at the same path on
## every device. Tuning: data/comms_tuning.json.
##
## Gamer tag: chosen in the menu, saved in user://settings.cfg ([player] tag). The host keeps
## everyone's tag in Game.net.roster; a joiner sends its own tag when it gets into the lobby.
##
## Chat: send_chat() goes to everyone in the room (Wi-Fi or online). Who said it is worked out from
## the network sender and the host's roster, never from the message, so nobody can speak as
## somebody else.
##
## Voice: an open mic. While online and the mic is on, this device's microphone is read through a
## muted "Mic" bus (AudioEffectCapture), cut down to voice_rate samples a second, and sent in small
## packets of 8-bit mu-law (about 8 KB/s) whenever it is louder than vad_threshold, so silence
## costs nothing. Each other player who talks gets an AudioStreamGenerator that plays what arrives.
## Phones: Android asks the player for the microphone the first time (RECORD_AUDIO).

const CONFIG := "res://data/comms_tuning.json"
const DEFAULTS := {"tag_max": 16, "chat_max": 120, "chat_keep": 50, "chat_fade_seconds": 10.0,
	"voice_rate": 8000, "packet_ms": 40, "vad_threshold": 0.015, "vad_hold_seconds": 0.4,
	"prebuffer_ms": 120, "voice_volume_db": 2.0}
const SETTINGS_FILE := "user://settings.cfg"
const MIC_BUS := "Mic"
## A talker counts as talking (for the on-screen marker) this long after their last packet.
const TALKING_MS := 350

## The chat log changed (a message arrived, or the log was cleared).
signal chat_changed
## The mic was turned on or off (or the phone refused it).
signal mic_changed

var cfg: Dictionary = {}
## This device's gamer tag ("" until the player picks one).
var gamer_tag := ""
## Open mic on (saved). Voice is only ever sent while online.
var mic_on := true
## The phone refused the microphone: the mic stays off and the button says why.
var mic_denied := false
## True while the in-game chat line is open: the player's controls are ignored.
var typing := false
## Chat log, oldest first: {"name", "slot" (-1 for notices), "text", "time" (msec)}.
var chat_log: Array = []
## Voice packets received per peer id (tests read it).
var voice_received := {}

var _mu_table := PackedFloat32Array()
var _capture: AudioEffectCapture = null
var _mic_player: AudioStreamPlayer = null
var _mic_running := false
var _phase := 0.0
var _acc := 0.0
var _acc_n := 0
var _pending := PackedFloat32Array()  ## downsampled mic samples not yet sent
var _vad_left := 0.0  ## seconds the gate stays open
var _seq := 0
var _speakers := {}  ## peer id -> {"player", "playback", "capacity", "heard" (msec), "seq"}
var _was_online := false
var _names_seen := {}  ## peer id -> name, to post "X joined / left" in the lobby
var _permission_asked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = load_config()
	_mu_table.resize(256)
	for i in 256:
		_mu_table[i] = mulaw_decode(i)
	var s := ConfigFile.new()
	s.load(SETTINGS_FILE)
	gamer_tag = clean_tag(str(s.get_value("player", "tag", "")))
	mic_on = bool(s.get_value("voice", "mic_on", true))
	get_tree().on_request_permissions_result.connect(_on_permission)


static func load_config() -> Dictionary:
	var out := DEFAULTS.duplicate(true)
	if FileAccess.file_exists(CONFIG):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			out.merge(parsed, true)
		else:
			push_warning("Comms: %s is not valid JSON, using defaults" % CONFIG)
	return out


# ---------------------------------------------------------------- gamer tag
## A gamer tag as it may be shown: one line, no control characters, at most tag_max characters.
static func clean_tag(t: String, max_len := 16) -> String:
	var out := ""
	for c in t.strip_edges():
		if c.unicode_at(0) >= 32 and c != "\u007f":
			out += c
	return out.strip_edges().left(max_len)


## Picks (and saves) this device's gamer tag. Returns the tag as kept ("" if it was blank).
func set_gamer_tag(t: String) -> String:
	gamer_tag = clean_tag(t, int(cfg["tag_max"]))
	_save("player", "tag", gamer_tag)
	return gamer_tag


func _save(section: String, key: String, value: Variant) -> void:
	var s := ConfigFile.new()
	s.load(SETTINGS_FILE)
	s.set_value(section, key, value)
	s.save(SETTINGS_FILE)


# ---------------------------------------------------------------- text chat
## Sends a chat message to everyone in the room (and shows it here). False if there was nothing to
## send or nobody to send it to.
func send_chat(text: String) -> bool:
	var t := _clean_text(text)
	if t == "" or not Game.net.is_online():
		return false
	_chat.rpc(t)
	return true


func _clean_text(text: String) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32 and c != "\u007f":
			out += c
	return out.strip_edges().left(int(cfg["chat_max"]))


@rpc("any_peer", "call_local", "reliable")
func _chat(text: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == 0:
		from = multiplayer.get_unique_id()
	if not Game.net.roster.has(from):
		return
	_add(Game.net.name_of_peer(from), int(Game.net.roster[from]["slot"]), _clean_text(text))


## Adds a line from the game itself (someone joined or left), shown greyed out.
func notice(text: String) -> void:
	_add("", -1, text)


func _add(who: String, slot: int, text: String) -> void:
	if text == "":
		return
	chat_log.append({"name": who, "slot": slot, "text": text, "time": Time.get_ticks_msec()})
	while chat_log.size() > int(cfg["chat_keep"]):
		chat_log.pop_front()
	chat_changed.emit()


func _on_lobby_changed() -> void:
	var now := {}
	for id: int in Game.net.roster:
		now[id] = Game.net.name_of_peer(id)
	if not _names_seen.is_empty():
		for id: int in now:
			if not _names_seen.has(id) and id != multiplayer.get_unique_id():
				notice("%s joined" % now[id])
		for id: int in _names_seen:
			if not now.has(id):
				notice("%s left" % _names_seen[id])
				_drop_speaker(id)
	_names_seen = now


# ---------------------------------------------------------------- voice: settings
## Turns the open mic on or off (saved). On a phone the first turn-on asks for the microphone.
func set_mic(on: bool) -> void:
	mic_on = on
	if on:
		mic_denied = false
	_save("voice", "mic_on", on)
	mic_changed.emit()


## True while this device's mic is sending (someone would hear us right now).
func is_talking_self() -> bool:
	return _mic_running and _vad_left > 0.0


## True if the player on peer id spoke in the last moment.
func is_talking(id: int) -> bool:
	if id == multiplayer.get_unique_id():
		return is_talking_self()
	return _speakers.has(id) and Time.get_ticks_msec() - int(_speakers[id]["heard"]) < TALKING_MS


## Names of everyone talking right now (us included).
func talking_names() -> Array:
	var out: Array = []
	for id: int in Game.net.roster:
		if is_talking(id):
			out.append(Game.net.name_of_peer(id))
	return out


# ---------------------------------------------------------------- voice: the mic
func _process(delta: float) -> void:
	var online: bool = Game.net.is_online() and Game.net.roster.has(multiplayer.get_unique_id())
	if online and not _was_online:
		_names_seen = {}
		if not Game.net.lobby_changed.is_connected(_on_lobby_changed):
			Game.net.lobby_changed.connect(_on_lobby_changed)
		_on_lobby_changed()
	elif not online and _was_online:
		chat_log.clear()
		_names_seen = {}
		typing = false
		for id: int in _speakers.keys():
			_drop_speaker(id)
		chat_changed.emit()
	_was_online = online
	var want_mic := online and mic_on and not mic_denied
	if want_mic and not _mic_running:
		_start_mic()
	elif not want_mic and _mic_running:
		_stop_mic()
	if _mic_running:
		_read_mic(delta)


func _start_mic() -> void:
	if OS.get_name() == "Android" and not _has_mic_permission():
		if not _permission_asked:
			_permission_asked = true
			OS.request_permission("android.permission.RECORD_AUDIO")
		return  # _on_permission starts it once the player says yes
	if _capture == null:
		var idx := AudioServer.get_bus_index(MIC_BUS)
		if idx < 0:
			idx = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, MIC_BUS)
		AudioServer.set_bus_mute(idx, true)  # read, never played back here
		_capture = AudioEffectCapture.new()
		_capture.buffer_length = 0.5
		AudioServer.add_bus_effect(idx, _capture)
		_mic_player = AudioStreamPlayer.new()
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = MIC_BUS
		_mic_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM  # web: bus effects need streamed audio
		add_child(_mic_player)
	_capture.clear_buffer()
	_mic_player.play()
	_mic_running = true
	_pending.clear()
	_vad_left = 0.0


func _stop_mic() -> void:
	if _mic_player:
		_mic_player.stop()
	_mic_running = false
	_pending.clear()
	_vad_left = 0.0


static func _has_mic_permission() -> bool:
	return "android.permission.RECORD_AUDIO" in OS.get_granted_permissions()


func _on_permission(permission: String, granted: bool) -> void:
	if not permission.ends_with("RECORD_AUDIO"):
		return
	if not granted:
		mic_denied = true
		mic_changed.emit()


## Reads what the mic heard since last frame, cuts it down to voice_rate, and sends it in
## packet_ms pieces while the voice gate is open.
func _read_mic(delta: float) -> void:
	var n := _capture.get_frames_available()
	if n <= 0:
		return
	feed_samples(_capture.get_buffer(n), AudioServer.get_mix_rate(), delta)


## Takes raw mic frames (stereo, at `rate`), and sends whole packets of them. Public so a test
## can stand in for a microphone.
func feed_samples(frames: PackedVector2Array, rate: float, delta: float) -> void:
	var step := rate / float(cfg["voice_rate"])
	for f in frames:
		_acc += (f.x + f.y) * 0.5
		_acc_n += 1
		_phase += 1.0
		if _phase >= step:
			_phase -= step
			_pending.append(_acc / _acc_n)
			_acc = 0.0
			_acc_n = 0
	var per := int(float(cfg["voice_rate"]) * float(cfg["packet_ms"]) / 1000.0)
	_vad_left = maxf(_vad_left - delta, 0.0)
	while _pending.size() >= per:
		var chunk := _pending.slice(0, per)
		_pending = _pending.slice(per)
		var sum := 0.0
		for v in chunk:
			sum += v * v
		if sqrt(sum / per) >= float(cfg["vad_threshold"]):
			_vad_left = float(cfg["vad_hold_seconds"])
		if _vad_left > 0.0:
			_send_voice(chunk)


func _send_voice(chunk: PackedFloat32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize(chunk.size())
	for i in chunk.size():
		bytes[i] = mulaw_encode(chunk[i])
	_seq += 1
	_voice.rpc(_seq, bytes)


# ---------------------------------------------------------------- voice: playing others
@rpc("any_peer", "call_remote", "unreliable")
func _voice(seq: int, bytes: PackedByteArray) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not Game.net.roster.has(from) or bytes.size() > 4096:
		return
	var sp: Dictionary = _speaker(from)
	if seq <= int(sp["seq"]) and int(sp["seq"]) - seq < 1000:
		return  # late or repeated: newer audio has already played
	sp["seq"] = seq
	voice_received[from] = int(voice_received.get(from, 0)) + 1
	var pb: AudioStreamGeneratorPlayback = sp["playback"]
	sp["heard"] = Time.get_ticks_msec()
	if pb == null:
		return
	var free := pb.get_frames_available()
	var buf := PackedVector2Array()
	if free >= int(sp["capacity"]) - 8:
		# Their buffer ran dry (they had stopped talking): a little silence first soaks up jitter.
		var pre := int(float(cfg["voice_rate"]) * float(cfg["prebuffer_ms"]) / 1000.0)
		buf.resize(pre)
	for b in bytes:
		var v := _mu_table[b]
		buf.append(Vector2(v, v))
	if buf.size() <= free:
		pb.push_buffer(buf)


func _speaker(id: int) -> Dictionary:
	if _speakers.has(id):
		return _speakers[id]
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = float(cfg["voice_rate"])
	gen.buffer_length = 1.0
	var p := AudioStreamPlayer.new()
	p.stream = gen
	p.volume_db = float(cfg["voice_volume_db"])
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM  # web: generated audio needs streamed playback
	add_child(p)
	p.play()
	var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
	var sp := {"player": p, "playback": pb, "capacity": pb.get_frames_available() if pb else 0,
		"heard": 0, "seq": 0}
	_speakers[id] = sp
	return sp


func _drop_speaker(id: int) -> void:
	if _speakers.has(id):
		var p: AudioStreamPlayer = _speakers[id]["player"]
		if is_instance_valid(p):
			p.queue_free()
		_speakers.erase(id)


# ---------------------------------------------------------------- mu-law (G.711)
## One sample (-1..1) as an 8-bit mu-law byte.
static func mulaw_encode(x: float) -> int:
	var s := clampi(int(x * 32767.0), -32767, 32767)
	var sign := 0
	if s < 0:
		s = -s
		sign = 0x80
	s = mini(s + 132, 32635)
	var e := 7
	var mask := 0x4000
	while e > 0 and (s & mask) == 0:
		e -= 1
		mask >>= 1
	var mant := (s >> (e + 3)) & 0x0F
	return (~(sign | (e << 4) | mant)) & 0xFF


## An 8-bit mu-law byte back to a sample (-1..1).
static func mulaw_decode(u: int) -> float:
	u = (~u) & 0xFF
	var t := (((u & 0x0F) << 3) + 132) << ((u >> 4) & 7)
	var s := (132 - t) if (u & 0x80) else (t - 132)
	return s / 32768.0
