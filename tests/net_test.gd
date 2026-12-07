extends SceneTree
## Wi-Fi co-op across two running copies of the game (production/multiplayer-plan.md stage 2).
## One hosts, the other joins it at 127.0.0.1; each prints PASS/FAIL lines and "DONE fails=N".
## Run both at once (tools/run_net_test.sh does):
##   godot --headless --path . --max-fps 60 -s res://tests/net_test.gd -- host
##   godot --headless --path . --max-fps 60 -s res://tests/net_test.gd -- join
## Checks: the joiner's player shows on the host and the host's zombie on the joiner; a joiner's
## hit is dealt by the host and pays the joiner; points the host gives arrive; a wall buy made by
## the joiner is charged and delivered; a zombie's hit on the joiner's player reaches the joiner;
## the joiner goes down and the host's player revives them; gamer tags show on both devices, chat
## goes both ways in the lobby, a voice packet from the joiner reaches the host; a door the host opens opens for the
## joiner; the zombie's death and a message reach the joiner; both down is game over on both.
##
## Online (room codes, stage 6): add "relay" and the relay's address, with a relay running
## (tools/run_net_test.sh relay starts one):
##   ... -s res://tests/net_test.gd -- host relay --relay=ws://127.0.0.1:8092
##   ... -s res://tests/net_test.gd -- join relay --relay=ws://127.0.0.1:8092
## The host makes a room and leaves its code in ROOM_FILE; the joiner first tries a code that
## can't exist (and must be told so), then joins with the real one. The checks are the same.

const TIMEOUT := 90.0
const ROOM_FILE := "user://net_test_room.txt"
var role := ""
var relay := false
var relay_stage := 0  ## joiner: 0 try a bad code, 1 waiting to be refused, 2 joining the real room
var refused := ""
var started_at := 0
var game
var t := 0.0
var step := 0
var step_t := 0.0
var fails := 0
var zombie: Node3D
var wall_buy: Node
var messages: Array = []
var chat_sent := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0] if args.size() > 0 else "host"
	relay = "relay" in args
	started_at = int(Time.get_unix_time_from_system())


## On the first frame (the Game autoload isn't in the tree yet in _initialize).
func _start() -> void:
	game = root.get_node("/root/Game")
	game.message.connect(func(m: String): messages.append(m))
	game.comms.gamer_tag = "HostTag" if role == "host" else "JoinTag"  # not saved: tests leave settings alone
	if relay:
		game.net.connection_lost.connect(func(r: String): refused = r)
		if role == "host":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ROOM_FILE))
			print("[host] making a room ", game.net.host_online())
	elif role == "host":
		print("[host] hosting ", game.net.host_game())
	else:
		print("[join] joining ", game.net.join_game("127.0.0.1"))


func check(ok: bool, what: String) -> void:
	print("[%s] %s %s" % [role, "PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func next() -> void:
	step += 1
	step_t = 0.0


func finish() -> void:
	print("[%s] DONE fails=%d" % [role, fails])
	quit()


func _process(delta: float) -> bool:
	t += delta
	step_t += delta
	if game == null:
		_start()
	game.cheats_used = true
	if t > TIMEOUT:
		check(false, "timed out at step %d" % step)
		for p in game.players:
			print("[%s]   %s local=%s puppet=%s downed=%s dead=%s hp=%.0f bleed=%.1f inv=%.1f over=%s" % [role, p.player_name(),
				p.is_local, p.puppet, p.downed, p.dead, p.health, p.bleed_left, p.invulnerable, game.is_game_over])
		finish()
		return true
	if role == "host":
		_host()
	else:
		_join()
	return false


func _heard(who: String, text: String) -> bool:
	for e: Dictionary in game.comms.chat_log:
		if e["name"] == who and e["text"] == text:
			return true
	return false


func _mate() -> Node3D:
	return game.net.player_by_slot(1 if role == "host" else 0)


# ---------------------------------------------------------------- host
func _host() -> void:
	if step == 0:
		if relay and game.net.room_code() != "" and not FileAccess.file_exists(ROOM_FILE):
			var code: String = game.net.room_code()
			check(code.length() == 4 and game.net.is_relay(), "the relay made a room (%s)" % code)
			FileAccess.open(ROOM_FILE, FileAccess.WRITE).store_string(code)
		if game.net.roster.size() == 2 and game.net.name_of_slot(1) == "JoinTag" and _heard("JoinTag", "hi from join"):
			check(true, "the joiner's gamer tag and lobby chat arrived")
			var e: float = game.comms.mulaw_decode(game.comms.mulaw_encode(0.5))
			check(absf(e - 0.5) < 0.02, "mu-law keeps a sample (%.3f)" % e)
			game.comms.send_chat("hi from host")
			game.net.start_session()
			next()
		return
	if not (game.running or game.is_game_over) or game.player == null:
		return
	var me = game.player
	var p2 = _mate()
	if step < 7:
		me.invulnerable = 1.0
	game.zombies_frozen = true  # no rounds or spawns; the test zombie stands still
	match step:
		1:
			if p2 and p2._net_has_pos:
				check(game.players.size() == 2 and p2.puppet and not p2.is_local, "the joiner's player is here as a teammate")
				zombie = load("res://scripts/zombie.gd").new()
				zombie.setup(game.barriers[0], 150, "walk")
				game.world.add_child(zombie)
				zombie.global_position = Vector3(3, 0.1, 10)
				game.zombies_alive += 1
				game.net.zombie_spawned(zombie)
				next()
		2:  # the joiner shoots it (30 damage) and talks
			if is_instance_valid(zombie) and zombie.health == 120 and game.comms.voice_received.get(game.net._peer_of_slot(1), 0) > 0:
				check(true, "the joiner's voice arrived (%d packets)" % game.comms.voice_received[game.net._peer_of_slot(1)])
				check(p2.points == 510, "the joiner's hit was dealt here and paid them (%d)" % p2.points)
				game.add_points(2000, p2)
				next()
		3:  # the joiner buys the wall gun
			for n in game.net.objects:
				if "weapon_id" in n and n.weapon_id != "m1911":
					wall_buy = n
					break
			if p2.has_weapon(wall_buy.weapon_id):
				check(p2.points == 2510 - wall_buy.cost, "the joiner was charged for the wall gun (%d)" % p2.points)
				p2.take_hit(30)
				next()
		4:
			if step_t > 1.0:
				p2.take_hit(1000)
				next()
		5:  # the joiner is down: our player revives them
			if p2.downed:
				me.global_position = p2.global_position + Vector3(0.8, 0, 0)
				me.add_interactable(p2)
				me.ctl.press("interact")
				me.is_local = false  # so its controls aren't read from this device's keyboard
				next()
		6:
			if not p2.downed and step_t > 0.5:
				check(true, "our player revived the joiner (%.1f s)" % step_t)
				me.ctl.release("interact")
				me.is_local = true
				for n in game.net.objects:
					if n.has_method("force_open") and "opened" in n and not n.opened and n.locked_text == "":
						n.force_open()
						break
				next()
			elif step_t > 10.0:
				check(false, "our player revived the joiner")
				next()
		7:
			if step_t > 1.0:
				zombie.take_damage(9999, true, false, me)
				game.message.emit("HELLO JOINER")
				next()
		8:
			if step_t > 1.5:
				me.invulnerable = 0.0
				p2.take_hit(1000)
				next()
		9:
			if p2.downed and step_t > 0.5:
				me.take_hit(1000)
				next()
		10:
			if game.is_game_over:
				check(true, "both down: game over")
				next()
		11:
			if step_t > 2.0:
				finish()


# ---------------------------------------------------------------- joiner
func _join() -> void:
	if relay and relay_stage < 3:
		_join_room()
		return
	if not chat_sent and game.net.roster.has(game.multiplayer.get_unique_id()) and game.net.name_of_slot(0) == "HostTag":
		chat_sent = game.comms.send_chat("hi from join")
	if not (game.running or game.is_game_over) or game.player == null:
		return
	var me = game.player
	if step < 3:
		me.invulnerable = 1.0
	match step:
		0:
			var host_p = _mate()
			if host_p and host_p._net_has_pos and game.net.zombies.size() > 0:
				check(game.players.size() == 2 and me.slot == 1 and host_p.puppet, "joined as P2, the host's player is a teammate")
				zombie = game.net.zombies.values()[0]
				check(zombie.puppet, "the host's zombie shows here")
				check(host_p.player_name() == "HostTag" and me.player_name() == "JoinTag",
					"gamer tags: %s and %s" % [host_p.player_name(), me.player_name()])
				check(_heard("HostTag", "hi from host"), "the host's lobby chat arrived")
				# A pretend microphone: half a second of a loud tone at 48 kHz.
				var tone := PackedVector2Array()
				for k in 24000:
					var v := 0.3 * sin(TAU * 300.0 * k / 48000.0)
					tone.append(Vector2(v, v))
				game.comms.feed_samples(tone, 48000.0, 0.5)
				zombie.take_damage(30, false, false, me)
				next()
		1:
			if me.points == 510:
				check(true, "our hit paid us (510)")
				next()
		2:
			if me.points == 2510:
				check(true, "points the host gave arrived (2510)")
				for n in game.net.objects:
					if "weapon_id" in n and n.weapon_id != "m1911":
						wall_buy = n
						break
				game.net.request_interact(wall_buy)
				next()
		3:
			if me.has_weapon(wall_buy.weapon_id):
				check(true, "the wall gun we bought arrived (%s)" % wall_buy.weapon_id)
				me.invulnerable = 0.0
				next()
		4:
			if me.health < 100:
				check(absf(me.health - 70.0) < 1.0, "the host's zombie hit reached us (%.0f)" % me.health)
				next()
		5:
			if me.downed:
				check(me.bleed_left > 20.0, "we're down and bleeding out")
				next()
		6:
			if not me.downed:
				check(me.health > 0.0, "a teammate revived us")
				next()
		7:
			if is_instance_valid(zombie) and zombie.state == zombie.State.DEAD and "HELLO JOINER" in messages:
				check(true, "the zombie died here too, and the host's message arrived")
				var opened := 0
				for n in game.net.objects:
					if "opened" in n and n.opened:
						opened += 1
				check(opened >= 1, "the door the host opened is open here (%d)" % opened)
				me.invulnerable = 0.0
				next()
		8:
			if game.is_game_over:
				check(true, "game over here too")
				next()
		9:
			if step_t > 0.5:
				finish()


## Joiner, online: a made-up code is refused with a reason, then the host's code gets in.
func _join_room() -> void:
	match relay_stage:
		0:
			print("[join] trying a code that can't exist ", game.net.join_online("AAAA"))
			relay_stage = 1
		1:
			if refused != "":
				check(refused.contains("AAAA") and not game.net.is_online(), "a wrong code is refused: %s" % refused)
				relay_stage = 2
		2:
			var path := ProjectSettings.globalize_path(ROOM_FILE)
			if FileAccess.file_exists(ROOM_FILE) and FileAccess.get_modified_time(path) >= started_at - 2:
				var code := FileAccess.get_file_as_string(ROOM_FILE).strip_edges()
				print("[join] joining room %s " % code, game.net.join_online(code.to_lower()))
				relay_stage = 3
