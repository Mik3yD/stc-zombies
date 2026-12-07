extends Node
## Wi-Fi co-op (production/multiplayer-plan.md): one device hosts, up to three join it.
## A child of the Game autoload ("Game.net"), so every message goes through this one node, at the
## same path on every device.
##
## Who decides what:
##   - the host runs the zombies, rounds, spawning, points, doors, the box, power-ups and game over;
##   - each device runs its own player (movement, aim, shots, ammo, perks, health, going down) and
##     tells the host where it is 20 times a second;
##   - a shot that hits a zombie on a joiner's screen is sent to the host, which deals the damage
##     and pays the shooter; a zombie hitting a joiner's player is sent to that joiner.
## Teammates and zombies on screen are "puppets": they show what the network says, smoothed.
##
## Finding games: the host announces itself on the Wi-Fi (a small UDP broadcast, BEACON_PORT, once
## a second); the menu lists what it hears.
## Online (room codes): host_online() / join_online(code) swap the Wi-Fi connection for
## scripts/relay_peer.gd, which goes through the relay server (tools/relay/, data/coop_tuning.json
## relay_url). Only the connection changes; everything below stays the same.
##
## Objects are known by number: interactables in the order the level builds them (the same on
## every device), zombies and power-ups by the number the host gives them, players by join slot.

const RelayPeerScript := preload("res://scripts/relay_peer.gd")
const PORT := 24680
const BEACON_PORT := 24681
## A joiner running a different version of these messages can't join.
const PROTOCOL := 2
const SNAPSHOT_HZ := 20.0
## How often the host checks the interactables for changes to send.
const OBJECT_HZ := 6.0
## Player methods the host may run on a joiner's own player (through its puppet on the host).
const OWNER_CALLS := ["give_weapon", "refill_ammo", "refill_all_ammo", "upgrade_current", "add_perk",
	"take_hit", "respawn", "net_revive_hold"]

## Games heard on the Wi-Fi: Array of {"name", "ip", "port", "players"}.
signal games_found(games: Array)
## Someone joined or left the lobby (roster changed).
signal lobby_changed
## Joining failed or the host went away: reason for the player.
signal connection_lost(reason: String)

enum Mode { OFFLINE, HOST, CLIENT }

var mode: Mode = Mode.OFFLINE
## This device's join slot (0 = the host).
var my_slot := 0
## peer id -> {"slot": int, "name": String}. Everyone in the game, the host (peer 1) included.
var roster := {}
## True from the host starting the game until leaving it.
var in_session := false
## Interactables, in build order (InteractArea registers them).
var objects: Array = []
## The host's game name, shown in joiners' lists.
var game_name := "STC Zombies"

var zombies := {}  ## net id -> zombie
var powerups := {}  ## net id -> power-up
var _next_id := 1
var _obj_sent := {}  ## object index -> the state last sent
var _snap_timer := 0.0
var _obj_timer := 0.0
var _ready_peers := {}  ## peers whose world is built (host)
var _beacon: PacketPeerUDP = null
var _beacon_timer := 0.0
var _listener: PacketPeerUDP = null
var _found := {}  ## "ip:port" -> [info, msec last heard]
## A joiner's held interact, sent ten times a second rather than every frame.
var _hold_target := -1
var _hold_acc := 0.0
var _hold_timer := 0.0
var _room_shown := ""  ## the room code the lobby last showed (online host)
var _tag_sent := false  ## joiner: our gamer tag has gone to the host


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _lost(_relay_reason("Couldn't reach the host")))
	multiplayer.server_disconnected.connect(func(): _lost(_relay_reason("The host left the game")))


# ---------------------------------------------------------------- state
func is_online() -> bool:
	return mode != Mode.OFFLINE


func is_host() -> bool:
	return mode == Mode.HOST


func is_client() -> bool:
	return mode == Mode.CLIENT


## The player in join slot s (null if there isn't one).
func player_by_slot(s: int) -> Node3D:
	for p: Node3D in Game.players:
		if is_instance_valid(p) and p.slot == s:
			return p
	return null


func _peer_of_slot(s: int) -> int:
	for id: int in roster:
		if int(roster[id]["slot"]) == s:
			return id
	return 0


func _slot_of_peer(id: int) -> int:
	return int(roster[id]["slot"]) if roster.has(id) else -1


## The gamer tag of the player on peer id ("" if there's no such player).
func name_of_peer(id: int) -> String:
	if not roster.has(id):
		return ""
	var n := str(roster[id].get("name", ""))
	return n if n != "" else "P%d" % (int(roster[id]["slot"]) + 1)


## The gamer tag of the player in join slot s ("" if nobody has that slot).
func name_of_slot(s: int) -> String:
	return name_of_peer(_peer_of_slot(s))


## This device's gamer tag, or P1 if none was picked.
static func _my_tag() -> String:
	return Game.comms.gamer_tag if Game.comms and Game.comms.gamer_tag != "" else "P1"


# ---------------------------------------------------------------- lobby
## Starts hosting on the Wi-Fi and announcing the game. OK, or the error.
func host_game(player_name := "") -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, int(Game.coop_value("max_players")) - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	my_slot = 0
	roster = {1: {"slot": 0, "name": player_name if player_name != "" else _my_tag()}}
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", BEACON_PORT)
	lobby_changed.emit()
	return OK


## Starts an online game: asks the relay server for a room. lobby_changed fires when the room code
## (room_code()) is ready; connection_lost if the server can't be reached. OK, or the error.
func host_online(player_name := "") -> Error:
	leave()
	var peer = RelayPeerScript.new()
	var err: Error = peer.create_room(relay_url(), int(Game.coop_value("max_players")))
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	my_slot = 0
	roster = {1: {"slot": 0, "name": player_name if player_name != "" else _my_tag()}}
	_room_shown = ""
	lobby_changed.emit()
	return OK


## Joins the online game with this room code. Joined once lobby_changed fires with this device in
## the roster; connection_lost (with the reason, e.g. no such code) if not.
func join_online(code: String) -> Error:
	leave()
	var peer = RelayPeerScript.new()
	var err: Error = peer.join_room(relay_url(), code)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	return OK


## True while the game goes through the relay server (room codes) rather than the Wi-Fi.
func is_relay() -> bool:
	return multiplayer.multiplayer_peer is RelayPeerScript


## The online room's code ("" on the Wi-Fi, or until the relay has made the room).
func room_code() -> String:
	return multiplayer.multiplayer_peer.room_code if is_relay() else ""


## The relay server's address: --relay=<url> on the command line, else data/coop_tuning.json.
static func relay_url() -> String:
	for a: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--relay="):
			return a.trim_prefix("--relay=")
	return str(Game.coop_value("relay_url"))


func _relay_reason(fallback: String) -> String:
	if is_relay() and multiplayer.multiplayer_peer.error != "":
		return multiplayer.multiplayer_peer.error
	return fallback


## Host online: show the room code once it arrives, and notice the relay connection dropping (the
## Wi-Fi host has no such connection to lose, so Godot has no signal for it).
func _poll_relay() -> void:
	if not is_host() or not is_relay():
		return
	var peer = multiplayer.multiplayer_peer
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_lost(peer.error if peer.error != "" else "Lost the connection to the game server")
	elif peer.room_code != _room_shown:
		_room_shown = peer.room_code
		lobby_changed.emit()


## This device's address on the local network (e.g. 192.168.1.20), for joiners to type in when
## the Wi-Fi blocks the game announcement; "" if none is found.
static func lan_address() -> String:
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		if a.begins_with("172."):
			var second := int(a.split(".")[1])
			if second >= 16 and second <= 31:
				return a
	return ""


## Joins the game hosted at ip. Joined once lobby_changed fires with this device in the roster.
func join_game(ip: String, port := PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	return OK


## Back to playing alone: drops the connection and the announcement.
func leave() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	my_slot = 0
	roster = {}
	in_session = false
	_ready_peers = {}
	_tag_sent = false
	if _beacon:
		_beacon.close()
		_beacon = null
	_reset_world()


## Starts listening for games announced on the Wi-Fi (games_found fires as they come and go).
func listen_for_games() -> void:
	stop_listening()
	_listener = PacketPeerUDP.new()
	_listener.bind(BEACON_PORT)
	_found = {}


func stop_listening() -> void:
	if _listener:
		_listener.close()
		_listener = null


## Host: everyone in the lobby goes into the game.
func start_session() -> void:
	if not is_host():
		return
	_begin_session.rpc(roster)


@rpc("authority", "call_local", "reliable")
func _begin_session(r: Dictionary) -> void:
	roster = r
	my_slot = _slot_of_peer(multiplayer.get_unique_id())
	in_session = true
	_ready_peers = {}
	Game.restart()


func _on_peer_connected(id: int) -> void:
	if not is_host():
		return
	if in_session or roster.size() >= int(Game.coop_value("max_players")):
		_refuse.rpc_id(id, "That game is full or already playing")
		return
	var used: Array = roster.values().map(func(e): return int(e["slot"]))
	var s := 0
	while s in used:
		s += 1
	roster[id] = {"slot": s, "name": "P%d" % (s + 1)}
	_lobby.rpc(roster, PROTOCOL)
	lobby_changed.emit()


func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	var s := _slot_of_peer(id)
	roster.erase(id)
	_ready_peers.erase(id)
	if in_session:
		var p := player_by_slot(s)
		if p:
			Game.message.emit("%s left the game" % p.player_name())
			p.queue_free()
		_maybe_go()
	else:
		_lobby.rpc(roster, PROTOCOL)
	lobby_changed.emit()


func _on_connected() -> void:
	stop_listening()


@rpc("authority", "call_remote", "reliable")
func _lobby(r: Dictionary, protocol: int) -> void:
	if protocol != PROTOCOL:
		leave()
		_lost("That game is running a different version")
		return
	roster = r
	my_slot = _slot_of_peer(multiplayer.get_unique_id())
	if not _tag_sent and roster.has(multiplayer.get_unique_id()):
		_tag_sent = true
		_set_tag.rpc_id(1, _my_tag())
	lobby_changed.emit()


## A joiner tells the host its gamer tag; the host puts it in the roster everyone sees.
@rpc("any_peer", "call_remote", "reliable")
func _set_tag(t: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host() or in_session or not roster.has(id):
		return
	var tag: String = Game.comms.clean_tag(t, int(Game.comms.cfg["tag_max"]))
	roster[id]["name"] = tag if tag != "" else "P%d" % (int(roster[id]["slot"]) + 1)
	_lobby.rpc(roster, PROTOCOL)
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	leave()
	_lost(reason)


func _lost(reason: String) -> void:
	var was := in_session
	leave()
	connection_lost.emit(reason)
	if was:
		Game.message.emit(reason.to_upper())


# ---------------------------------------------------------------- loading in
## main.gd: the players for this game, one per roster slot (this device's is the local one).
func add_session_players(main: Node) -> void:
	for id: int in roster:
		var s := int(roster[id]["slot"])
		var p: Node3D = main.add_player(s, s == my_slot, s != my_slot)
		p.peer_id = id


## main.gd: this device's world is built and its navigation baked. The host starts the game once
## every device has said so.
func world_ready() -> void:
	if is_host():
		_ready_peers[1] = true
		_maybe_go()
	else:
		_peer_ready.rpc_id(1, objects.size())


@rpc("any_peer", "call_remote", "reliable")
func _peer_ready(object_count: int) -> void:
	if not is_host():
		return
	if object_count != objects.size():
		push_warning("Net: a joiner built %d interactables, the host %d" % [object_count, objects.size()])
	_ready_peers[multiplayer.get_remote_sender_id()] = true
	_maybe_go()


func _maybe_go() -> void:
	if not is_host() or Game.running:
		return
	for id: int in roster:
		if not _ready_peers.has(id):
			return
	_go.rpc()


@rpc("authority", "call_local", "reliable")
func _go() -> void:
	Game.start_game()


## Clears what belonged to the last game (a new scene is about to be built).
func _reset_world() -> void:
	objects.clear()
	zombies.clear()
	powerups.clear()
	_obj_sent.clear()
	_next_id = 1


# ---------------------------------------------------------------- interactables
## InteractArea: an interactable was built (players aren't counted).
func register_object(n: Node) -> void:
	if "slot" in n or objects.has(n):
		return
	n.set_meta("net_index", objects.size())
	objects.append(n)


## A joiner pressed interact on n: the host does it for them.
func request_interact(n: Node) -> void:
	if n.has_meta("net_index"):
		_req_interact.rpc_id(1, int(n.get_meta("net_index")))


## A joiner is holding interact on n (rebuilding a window): sent ten times a second.
func request_hold(n: Node, delta: float) -> void:
	if not n.has_meta("net_index"):
		return
	var i := int(n.get_meta("net_index"))
	if i != _hold_target:
		_hold_target = i
		_hold_acc = 0.0
	_hold_acc += delta


@rpc("any_peer", "call_remote", "reliable")
func _req_interact(index: int) -> void:
	var p := player_by_slot(_slot_of_peer(multiplayer.get_remote_sender_id()))
	if not is_host() or p == null or index < 0 or index >= objects.size() or p.downed or p.dead:
		return
	var n: Node = objects[index]
	if is_instance_valid(n) and n.has_method("interact") and n.get_prompt(p) != "":
		n.interact(p)


@rpc("any_peer", "call_remote", "reliable")
func _req_hold(index: int, delta: float) -> void:
	var p := player_by_slot(_slot_of_peer(multiplayer.get_remote_sender_id()))
	if not is_host() or p == null or index < 0 or index >= objects.size() or p.downed or p.dead:
		return
	var n: Node = objects[index]
	if is_instance_valid(n) and n.has_method("hold_interact"):
		n.hold_interact(p, minf(delta, 0.5))


## Host: sends each interactable whose state changed (boards, doors, the box, the power switch).
func _send_objects() -> void:
	for i in objects.size():
		var n: Node = objects[i]
		if not is_instance_valid(n) or not n.has_method("net_state"):
			continue
		var st: Variant = n.net_state()
		if _obj_sent.get(i) != st:
			_obj_sent[i] = st
			_obj_state.rpc(i, st)


@rpc("authority", "call_remote", "reliable")
func _obj_state(index: int, st: Variant) -> void:
	if index < objects.size() and is_instance_valid(objects[index]):
		objects[index].net_apply(st)


# ---------------------------------------------------------------- players
## Runs method on the device that owns player p (from its puppet). Host: straight there; a joiner
## (reviving a teammate) goes through the host.
func call_owner(p: Node3D, method: String, args: Array) -> void:
	if not method in OWNER_CALLS:
		return
	if is_host():
		var peer := _peer_of_slot(p.slot)
		if peer != 0:
			_owner_call.rpc_id(peer, p.slot, method, args)
	else:
		_relay_owner_call.rpc_id(1, p.slot, method, args)


@rpc("any_peer", "call_remote", "reliable")
func _relay_owner_call(s: int, method: String, args: Array) -> void:
	if not is_host() or method != "net_revive_hold":
		return  # joiners may only pass on a revive
	var p := player_by_slot(s)
	if p == null:
		return
	if p.is_local:
		p.callv(method, args)
	else:
		call_owner(p, method, args)


@rpc("authority", "call_remote", "reliable")
func _owner_call(s: int, method: String, args: Array) -> void:
	var p := player_by_slot(s)
	if p and p.is_local and method in OWNER_CALLS:
		p.callv(method, args)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _client_state(st: Dictionary) -> void:
	if not is_host():
		return
	var p := player_by_slot(_slot_of_peer(multiplayer.get_remote_sender_id()))
	if p and not p.is_local:
		p.net_apply(st)


# ---------------------------------------------------------------- zombies and power-ups
## Host: a zombie (or boss) joined the fight; tell the joiners what to show.
func zombie_spawned(z: Node3D) -> void:
	if not is_host():
		return
	var id := _next_id
	_next_id += 1
	z.net_id = id
	zombies[id] = z
	z.tree_exiting.connect(func():
		zombies.erase(id)
		if is_host():
			_z_gone.rpc(id))
	var info := {"b": Game.barriers.find(z.barrier), "p": z.global_position, "y": z.rotation.y,
		"hp": z.health, "st": z.speed_type, "v": z.variant, "m": z.model_entry, "s": z.model_size}
	if "boss_name" in z:
		info["boss"] = [{"health": z.max_health, "damage": z.attack_damage, "size": z.body_size,
			"speed_type": z.speed_type, "retreat_seconds": z.retreat_left}, z.boss_name, z.retreats]
	_z_spawn.rpc(id, info)


@rpc("authority", "call_remote", "reliable")
func _z_spawn(id: int, info: Dictionary) -> void:
	var b_i := int(info["b"])
	if Game.world == null or b_i < 0 or b_i >= Game.barriers.size():
		return
	var z: Node3D
	if info.has("boss"):
		z = Game.BossScript.new()
		z.configure(info["boss"][0], info["boss"][1], info["boss"][2])
		Game.current_boss = z
	else:
		z = Game.ZombieScript.new()
	z.puppet = true
	z.net_id = id
	z.set_meta("force_variant", info["v"])
	z.set_meta("force_model", info["m"])
	z.set_meta("force_size", info["s"])
	z.setup(Game.barriers[b_i], int(info["hp"]), String(info["st"]))
	Game.world.add_child(z)
	z.global_position = info["p"]
	z.rotation.y = info["y"]
	z.net_target = info["p"]
	z.net_yaw = info["y"]
	zombies[id] = z


@rpc("authority", "call_remote", "reliable")
func _z_gone(id: int) -> void:
	var z: Node3D = zombies.get(id)
	zombies.erase(id)
	if is_instance_valid(z) and z.state != z.State.DEAD:
		z.queue_free()


## Host: a zombie died / started crawling.
func zombie_died(z: Node3D, headshot: bool) -> void:
	if is_host() and z.net_id > 0:
		_z_die.rpc(z.net_id, headshot)


func zombie_crawls(z: Node3D) -> void:
	if is_host() and z.net_id > 0:
		_z_crawl.rpc(z.net_id)


@rpc("authority", "call_remote", "reliable")
func _z_die(id: int, headshot: bool) -> void:
	var z: Node3D = zombies.get(id)
	if is_instance_valid(z):
		z.net_die(headshot)


@rpc("authority", "call_remote", "reliable")
func _z_crawl(id: int) -> void:
	var z: Node3D = zombies.get(id)
	if is_instance_valid(z) and not z.legless:
		z.become_crawler()


## A joiner's shot hit the zombie it sees: the host deals the damage, as from that player.
## legs: damage to its legs (enough and it crawls), sent on its own after the hit.
func request_hit(z: Node3D, amount: float, headshot: bool, melee: bool, legs: float) -> void:
	if z.net_id > 0:
		_req_hit.rpc_id(1, z.net_id, amount, headshot, melee, legs)


@rpc("any_peer", "call_remote", "reliable")
func _req_hit(id: int, amount: float, headshot: bool, melee: bool, legs: float) -> void:
	if not is_host():
		return
	var z: Node3D = zombies.get(id)
	var p := player_by_slot(_slot_of_peer(multiplayer.get_remote_sender_id()))
	if not is_instance_valid(z) or p == null or z.state == z.State.DEAD:
		return
	if amount > 0.0:
		z.take_damage(clampf(amount, 0.0, 100000.0), headshot, melee, p)
	if legs > 0.0 and is_instance_valid(z) and z.state != z.State.DEAD:
		z.leg_hit(clampf(legs, 0.0, 100000.0))


## Host: a power-up dropped.
func powerup_spawned(pu: Node3D) -> void:
	if not is_host():
		return
	var id := _next_id
	_next_id += 1
	powerups[id] = pu
	pu.tree_exiting.connect(func():
		powerups.erase(id)
		if is_host():
			_pu_gone.rpc(id))
	_pu_spawn.rpc(id, pu.kind, pu.global_position)


@rpc("authority", "call_remote", "reliable")
func _pu_spawn(id: int, kind: String, pos: Vector3) -> void:
	if Game.world == null:
		return
	var pu = Game.PowerupScript.new()
	pu.kind = kind
	pu.puppet = true
	Game.world.add_child(pu)
	pu.global_position = pos
	powerups[id] = pu


@rpc("authority", "call_remote", "reliable")
func _pu_gone(id: int) -> void:
	var pu: Node3D = powerups.get(id)
	powerups.erase(id)
	if is_instance_valid(pu):
		pu.queue_free()


# ---------------------------------------------------------------- game events (host -> joiners)
## Host: forwards Game's signals to the joiners. Called by Game when a session game starts.
func hook_game_signals() -> void:
	if not is_host():
		return
	_connect_once(Game.message, func(t: String): _ev_message.rpc(t))
	_connect_once(Game.round_changed, func(r: int): _ev_round.rpc(r))
	_connect_once(Game.round_ended, func(r: int): _ev_round_end.rpc(r))
	_connect_once(Game.power_turned_on, func(): _ev_power.rpc())
	_connect_once(Game.game_over, func(r: int): _ev_game_over.rpc(r, Game.kills, Game.headshots))
	_connect_once(Game.boss_health_changed, func(n: String, h: int, m: int): _ev_boss.rpc(n, h, m))
	_connect_once(Game.boss_left, func(): _ev_boss_left.rpc())
	_connect_once(Game.main_quest_won, func(): _ev_quest.rpc())
	_connect_once(Game.player_points_changed, func(p: Node3D, pts: int): _ev_points.rpc(p.slot, pts))


func _connect_once(sig: Signal, f: Callable) -> void:
	# Lambdas differ each time, so keep one per signal in a meta and replace it.
	var key := "net_hook_" + sig.get_name()
	if has_meta(key):
		var old: Callable = get_meta(key)
		if sig.is_connected(old):
			sig.disconnect(old)
	set_meta(key, f)
	sig.connect(f)


## Host: a sound everyone should hear (a power-up being picked up).
func broadcast_sound(sound_name: String) -> void:
	if is_host():
		_ev_sound.rpc(sound_name)


@rpc("authority", "call_remote", "reliable")
func _ev_message(t: String) -> void:
	Game.message.emit(t)


@rpc("authority", "call_remote", "reliable")
func _ev_sound(sound_name: String) -> void:
	Game.audio.play(sound_name)


@rpc("authority", "call_remote", "reliable")
func _ev_round(r: int) -> void:
	Game.current_round = r
	Game.intermission = 0.0
	Game.round_changed.emit(r)


@rpc("authority", "call_remote", "reliable")
func _ev_round_end(r: int) -> void:
	Game.intermission = Game.INTERMISSION
	Game.round_ended.emit(r)


@rpc("authority", "call_remote", "reliable")
func _ev_power() -> void:
	Game.turn_power_on(false)


@rpc("authority", "call_remote", "reliable")
func _ev_game_over(_r: int, kills: int, headshots: int) -> void:
	Game.kills = kills
	Game.headshots = headshots
	Game.trigger_game_over()


@rpc("authority", "call_remote", "reliable")
func _ev_boss(n: String, h: int, m: int) -> void:
	Game.boss_health_changed.emit(n, h, m)


@rpc("authority", "call_remote", "reliable")
func _ev_boss_left() -> void:
	Game.boss_left.emit()


@rpc("authority", "call_remote", "reliable")
func _ev_quest() -> void:
	Game.main_quest_won.emit()


@rpc("authority", "call_remote", "reliable")
func _ev_points(s: int, pts: int) -> void:
	var p := player_by_slot(s)
	if p == null:
		return
	var delta: int = pts - p.points
	p.points = pts
	if p == Game.player and delta != 0:
		Game.points_changed.emit(pts, delta)


## Host, after game over: everyone plays again (the same roster).
func restart_session() -> void:
	if is_host():
		_ready_peers = {}
		_restart.rpc()


@rpc("authority", "call_local", "reliable")
func _restart() -> void:
	_ready_peers = {}
	Game.restart()


# ---------------------------------------------------------------- snapshots
func _physics_process(delta: float) -> void:
	_poll_lan(delta)
	_poll_relay()
	if not in_session or not Game.running:
		return
	if is_client() and _hold_target >= 0:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_hold_timer = 0.1
			if _hold_acc > 0.0:
				_req_hold.rpc_id(1, _hold_target, _hold_acc)
			else:
				_hold_target = -1
			_hold_acc = 0.0
	_snap_timer -= delta
	if _snap_timer <= 0.0:
		_snap_timer = 1.0 / SNAPSHOT_HZ
		if is_client():
			if Game.player and is_instance_valid(Game.player):
				_client_state.rpc_id(1, Game.player.net_state())
		elif is_host():
			_host_snapshot.rpc(_snapshot())
	if is_host():
		_obj_timer -= delta
		if _obj_timer <= 0.0:
			_obj_timer = 1.0 / OBJECT_HZ
			_send_objects()


## Host: everyone's players, every zombie's position and pose, the power-up timers.
func _snapshot() -> Dictionary:
	var ps := {}
	for p: Node3D in Game.players:
		if is_instance_valid(p):
			ps[p.slot] = p.net_state()
	var zs: Array = []
	for id: int in zombies:
		var z: Node3D = zombies[id]
		if is_instance_valid(z) and z.state != z.State.DEAD:
			zs.append([id, z.global_position, z.rotation.y, int(z.state), z.attacking,
				Vector2(z.velocity.x, z.velocity.z).length()])
	return {"p": ps, "z": zs, "ik": Game.instakill_time, "dp": Game.double_points_time,
		"alive": Game.zombies_alive, "k": Game.kills, "hs": Game.headshots}


@rpc("authority", "call_remote", "unreliable_ordered")
func _host_snapshot(snap: Dictionary) -> void:
	if not in_session:
		return
	var ps: Dictionary = snap["p"]
	for s: int in ps:
		var p := player_by_slot(s)
		if p and not p.is_local:
			p.net_apply(ps[s])
	for e: Array in snap["z"]:
		var z: Node3D = zombies.get(int(e[0]))
		if is_instance_valid(z):
			z.net_pose(e[1], e[2], int(e[3]), e[4], e[5])
	Game.instakill_time = snap["ik"]
	Game.double_points_time = snap["dp"]
	Game.zombies_alive = snap["alive"]
	Game.kills = snap["k"]
	Game.headshots = snap["hs"]


# ---------------------------------------------------------------- finding games on the Wi-Fi
func _poll_lan(delta: float) -> void:
	if _beacon and is_host() and not in_session:
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = 1.0
			var info := {"game": "stc_zombies", "v": PROTOCOL, "name": game_name, "port": PORT,
				"players": roster.size(), "max": int(Game.coop_value("max_players"))}
			_beacon.put_packet(JSON.stringify(info).to_utf8_buffer())
	if _listener == null:
		return
	var changed := false
	while _listener.get_available_packet_count() > 0:
		var pkt := _listener.get_packet()
		var ip := _listener.get_packet_ip()
		var info: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if not info is Dictionary or info.get("game") != "stc_zombies" or int(info.get("v", 0)) != PROTOCOL:
			continue
		var key := "%s:%d" % [ip, int(info.get("port", PORT))]
		changed = changed or not _found.has(key) or _found[key][0].get("players") != info.get("players")
		info["ip"] = ip
		_found[key] = [info, Time.get_ticks_msec()]
	for key: String in _found.keys():
		if Time.get_ticks_msec() - int(_found[key][1]) > 3500:
			_found.erase(key)
			changed = true
	if changed:
		games_found.emit(_found.values().map(func(e): return e[0]))
