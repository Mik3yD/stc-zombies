extends MultiplayerPeerExtension
## Online co-op with room codes (production/multiplayer-plan.md, stage 6): a multiplayer peer that
## talks to tools/relay/relay_server.py over one WebSocket instead of straight to the other devices.
## The relay passes the game's packets between the members of a room, so phones on different
## networks can play together. To the rest of the game (scripts/net.gd and its RPCs) it looks like
## the Wi-Fi peer: the host is id 1, joiners get 2, 3, ...
##
## Everything goes over one TCP connection, so every packet arrives, in order, whatever transfer
## mode it was sent with.
##
## Use: create_room(url) on the host, join_room(url, code) on joiners, then set it as
## multiplayer.multiplayer_peer. room_code is set once the relay has answered; error holds the
## reason if it refused or the connection dropped.

const HEADER := 6  ## int32 target/source, u8 channel, u8 transfer mode
const MAX_PACKET := 256 * 1024 - HEADER

## The room's code once the relay has made (host) or let us into (joiner) the room; "" before.
var room_code := ""
## Why the connection ended, in words for the player ("" while all is well).
var error := ""

var _ws := WebSocketPeer.new()
var _hello: Dictionary = {}
var _status := CONNECTION_DISCONNECTED
var _id := 0
var _server := false
var _refusing := false
var _target := 0
var _channel := 0
var _mode := TRANSFER_MODE_RELIABLE
var _incoming: Array = []  ## [source, channel, mode, payload] oldest first
var _open := false


## Host: opens the connection and asks the relay for a new room of up to max_players.
func create_room(url: String, max_players: int) -> Error:
	_server = true
	return _connect(url, {"op": "create", "max": max_players})


## Joiner: opens the connection and asks to enter the room with this code.
func join_room(url: String, code: String) -> Error:
	_server = false
	return _connect(url, {"op": "join", "code": code.strip_edges().to_upper()})


func _connect(url: String, hello: Dictionary) -> Error:
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	_ws.max_queued_packets = 8192
	var err := _ws.connect_to_url(url)
	if err != OK:
		error = "Couldn't reach the game server"
		return err
	_hello = hello
	_status = CONNECTION_CONNECTING
	return OK


# ---------------------------------------------------------------- MultiplayerPeer
func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _open:
		_open = true
		_ws.send_text(JSON.stringify(_hello))
	while _ws.get_available_packet_count() > 0:
		var pkt := _ws.get_packet()
		if _ws.was_string_packet():
			_on_control(pkt.get_string_from_utf8())
		elif pkt.size() >= HEADER and _status == CONNECTION_CONNECTED:
			_incoming.append([pkt.decode_s32(0), pkt[4], pkt[5], pkt.slice(HEADER)])
	if state == WebSocketPeer.STATE_CLOSED and _status != CONNECTION_DISCONNECTED:
		if error == "":
			error = "Lost the connection to the game server" if _status == CONNECTION_CONNECTED \
				else "Couldn't reach the game server"
		_drop()


func _on_control(text: String) -> void:
	var msg: Variant = JSON.parse_string(text)
	if not msg is Dictionary:
		return
	match str(msg.get("op", "")):
		"created", "joined":
			room_code = str(msg.get("code", ""))
			_id = int(msg.get("id", 0))
			_status = CONNECTION_CONNECTED
			if not _server:
				peer_connected.emit(1)
		"peer_joined":
			peer_connected.emit(int(msg["id"]))
		"peer_left":
			peer_disconnected.emit(int(msg["id"]))
		"error":
			error = str(msg.get("reason", "The game server refused"))
			_ws.close()


## Connection gone: tells the game the other side left, as the Wi-Fi peer does.
func _drop() -> void:
	var was := _status
	_status = CONNECTION_DISCONNECTED
	_incoming.clear()
	if was == CONNECTION_CONNECTED and not _server:
		peer_disconnected.emit(1)


func _close() -> void:
	if _status != CONNECTION_DISCONNECTED:
		_ws.close()
	_status = CONNECTION_DISCONNECTED
	_incoming.clear()


func _disconnect_peer(p_peer: int, _p_force: bool) -> void:
	if _server and _status == CONNECTION_CONNECTED:
		_ws.send_text(JSON.stringify({"op": "kick", "id": p_peer}))


func _put_packet_script(p_buffer: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var head := PackedByteArray()
	head.resize(HEADER)
	head.encode_s32(0, _target)
	head[4] = _channel
	head[5] = _mode
	return _ws.put_packet(head + p_buffer)


func _get_packet_script() -> PackedByteArray:
	return _incoming.pop_front()[3] if not _incoming.is_empty() else PackedByteArray()


func _get_available_packet_count() -> int:
	return _incoming.size()


func _get_packet_peer() -> int:
	return _incoming[0][0] if not _incoming.is_empty() else 0


func _get_packet_channel() -> int:
	return _incoming[0][1] if not _incoming.is_empty() else 0


func _get_packet_mode() -> TransferMode:
	return _incoming[0][2] if not _incoming.is_empty() else TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return MAX_PACKET


func _get_connection_status() -> ConnectionStatus:
	return _status


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _server


## The host passes packets between joiners (Godot's server relay), like the Wi-Fi peer.
func _is_server_relay_supported() -> bool:
	return true


func _set_target_peer(p_peer: int) -> void:
	_target = p_peer


func _set_transfer_channel(p_channel: int) -> void:
	_channel = p_channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(p_mode: TransferMode) -> void:
	_mode = p_mode


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_refuse_new_connections(p_enable: bool) -> void:
	_refusing = p_enable


func _is_refusing_new_connections() -> bool:
	return _refusing
