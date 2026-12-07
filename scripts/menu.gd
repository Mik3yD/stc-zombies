extends Control
## Start menu: pick a gamer tag (first time, or the Gamer Tag button), play alone, host a game on the Wi-Fi or join one, or play online with a room code
## (production/multiplayer-plan.md).
## Joiners see the games announced on their Wi-Fi and tap one; typing the host's address is the
## fallback for networks that block the announcement.

const ChatBoxScript := preload("res://scripts/chat_box.gd")

var title: Label
var status: Label
var buttons: VBoxContainer
var games_box: VBoxContainer
var ip_field: LineEdit
var code_field: LineEdit
var tag_field: LineEdit
## The lobby's chat and voice panel (scripts/chat_box.gd), shown once we're in a lobby.
var chat: Control
var col: VBoxContainer
var _view := "main"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	col = VBoxContainer.new()
	col.custom_minimum_size = Vector2(520, 0)
	_place_col(false)
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	title = _label(col, "STC ZOMBIES", 64, Color(0.8, 0.08, 0.08))
	status = _label(col, "", 22, Color(0.9, 0.85, 0.8))
	buttons = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)
	games_box = VBoxContainer.new()
	games_box.add_theme_constant_override("separation", 8)
	col.add_child(games_box)
	chat = ChatBoxScript.new(false)
	chat.anchor_left = 0.5
	chat.anchor_right = 1.0
	chat.anchor_top = 0.0
	chat.anchor_bottom = 1.0
	chat.offset_left = 10
	chat.offset_top = 30
	chat.offset_right = -30
	chat.offset_bottom = -30
	chat.visible = false
	add_child(chat)
	Game.net.lobby_changed.connect(_refresh)
	Game.net.games_found.connect(_on_games)
	Game.net.connection_lost.connect(func(reason: String):
		_show_main()
		status.text = reason)
	if Game.net.is_online() and not Game.net.in_session:
		_refresh()  # back from a game with the lobby still up
	else:
		Game.net.leave()
		if Game.comms.gamer_tag == "":
			_show_tag()
		else:
			_show_main()


## The menu column: in the middle, or on the left in the lobby (the chat takes the right side).
func _place_col(lobby: bool) -> void:
	col.anchor_left = 0.25 if lobby else 0.5
	col.anchor_right = col.anchor_left
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -260
	col.offset_right = 260
	col.offset_top = -320
	col.offset_bottom = -320


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(text: String, f: Callable, parent: Node = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(f)
	(parent if parent else buttons).add_child(b)
	return b


func _clear() -> void:
	for c in buttons.get_children():
		c.queue_free()
	for c in games_box.get_children():
		c.queue_free()
	ip_field = null
	code_field = null
	tag_field = null
	chat.visible = false
	_place_col(false)


func _show_main() -> void:
	_view = "main"
	_clear()
	Game.net.stop_listening()
	var web := OS.has_feature("web")
	status.text = "Playing as %s
Up to 4 players: online with a room code%s" % [Game.comms.gamer_tag,
		"" if web else ", or on the same Wi-Fi"]
	_button("Play Solo", func():
		Game.net.leave()
		Game.restart())
	_button("Play Online", _show_online)
	if not web:  # a browser can't host or find games on the Wi-Fi (no UDP): online only
		_button("Host a Wi-Fi Game", _host)
		_button("Join a Wi-Fi Game", _show_join)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	buttons.add_child(row)
	var gfx := _button("", func(): pass, row)
	gfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx.add_theme_font_size_override("font_size", 22)
	gfx.pressed.connect(func():
		var names: Array = Game.QUALITY_NAMES
		Game.set_quality(names[(names.find(Game.quality) + 1) % names.size()])
		gfx.text = _quality_text())
	gfx.text = _quality_text()
	var fps := _button("", func(): pass, row)
	fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps.add_theme_font_size_override("font_size", 22)
	fps.pressed.connect(func():
		Game.set_show_fps(not Game.show_fps)
		fps.text = _fps_text())
	fps.text = _fps_text()
	_button("Gamer Tag: %s" % Game.comms.gamer_tag, _show_tag)
	if not web:
		_button("Quit", func(): get_tree().quit())


## Pick the gamer tag the other players see (in the lobby, the chat and over your head in game).
func _show_tag() -> void:
	_view = "tag"
	_clear()
	status.text = "Choose your gamer tag"
	tag_field = LineEdit.new()
	tag_field.placeholder_text = "Gamer tag"
	tag_field.text = Game.comms.gamer_tag
	tag_field.max_length = int(Game.comms.cfg["tag_max"])
	tag_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_field.custom_minimum_size = Vector2(0, 64)
	tag_field.add_theme_font_size_override("font_size", 32)
	tag_field.text_submitted.connect(func(_t: String): _save_tag())
	buttons.add_child(tag_field)
	_button("Save", _save_tag)
	if Game.comms.gamer_tag != "":
		_button("Back", _show_main)
	tag_field.grab_focus.call_deferred()


func _save_tag() -> void:
	if tag_field == null or Game.comms.set_gamer_tag(tag_field.text) == "":
		status.text = "Type a gamer tag first"
		return
	_show_main()


func _quality_text() -> String:
	return "Graphics: %s" % Game.quality.capitalize()


func _fps_text() -> String:
	return "FPS counter: %s" % ("On" if Game.show_fps else "Off")


func _host() -> void:
	var err := Game.net.host_game()
	if err != OK:
		status.text = "Couldn't host (error %d). Is another game using port %d?" % [err, Game.net.PORT]
		return
	_view = "lobby"
	_refresh()


## Online: make a room (and share its code) or type a friend's code.
func _show_online() -> void:
	_view = "online"
	_clear()
	status.text = "Play with friends anywhere: one makes a room, the others type its code"
	_button("Create a Room", _host_online)
	code_field = LineEdit.new()
	code_field.placeholder_text = "Room code"
	code_field.max_length = 8
	code_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_field.custom_minimum_size = Vector2(0, 64)
	code_field.add_theme_font_size_override("font_size", 32)
	code_field.text_changed.connect(func(t: String):
		var up := t.to_upper()
		if up != t:
			var at := code_field.caret_column
			code_field.text = up
			code_field.caret_column = at)
	code_field.text_submitted.connect(func(_t: String): _join_code())
	buttons.add_child(code_field)
	_button("Join with Code", _join_code)
	_button("Back", _show_main)


func _host_online() -> void:
	var err := Game.net.host_online()
	if err != OK:
		status.text = "Couldn't reach the game server (error %d)" % err
		return
	_view = "lobby"
	_refresh()


func _join_code() -> void:
	var code := code_field.text.strip_edges().to_upper() if code_field else ""
	if code == "":
		status.text = "Type the room code your friend sees"
		return
	var err := Game.net.join_online(code)
	if err != OK:
		status.text = "Couldn't reach the game server (error %d)" % err
		return
	_view = "lobby"
	_clear()
	status.text = "Joining room %s..." % code
	_button("Leave", func():
		Game.net.leave()
		_show_main())


func _show_join() -> void:
	_view = "join"
	_clear()
	status.text = "Looking for games on this Wi-Fi..."
	Game.net.listen_for_games()
	ip_field = LineEdit.new()
	ip_field.placeholder_text = "Or type the host's address (e.g. 192.168.1.20)"
	ip_field.custom_minimum_size = Vector2(0, 52)
	ip_field.add_theme_font_size_override("font_size", 22)
	buttons.add_child(ip_field)
	_button("Join that address", func():
		if ip_field.text.strip_edges() != "":
			_join(ip_field.text.strip_edges()))
	_button("Back", _show_main)


func _on_games(games: Array) -> void:
	if _view != "join":
		return
	for c in games_box.get_children():
		c.queue_free()
	status.text = "Tap a game to join it" if not games.is_empty() else "Looking for games on this Wi-Fi..."
	for g: Dictionary in games:
		var full := int(g.get("players", 0)) >= int(g.get("max", 4))
		var b := _button("%s  —  %d/%d players%s" % [g.get("name", "Game"), int(g.get("players", 0)),
			int(g.get("max", 4)), "  (full)" if full else ""], _join.bind(String(g["ip"])), games_box)
		b.disabled = full


func _join(ip: String) -> void:
	var err := Game.net.join_game(ip)
	if err != OK:
		status.text = "Couldn't join %s (error %d)" % [ip, err]
		return
	_view = "lobby"
	_clear()
	status.text = "Joining %s..." % ip
	_button("Leave", func():
		Game.net.leave()
		_show_main())


## The lobby: who's in, and (for the host) the Start button.
func _refresh() -> void:
	if _view != "lobby" and not (Game.net.is_online() and not Game.net.in_session):
		return
	_view = "lobby"
	_clear()
	chat.visible = true
	_place_col(true)
	var names: Array = []
	var slots: Array = Game.net.roster.values().map(func(e): return int(e["slot"]))
	slots.sort()
	for s: int in slots:
		names.append("%s%s" % [Game.net.name_of_slot(s), " (you)" if s == Game.net.my_slot else ""])
	if Game.net.is_host() and Game.net.is_relay():
		var code: String = Game.net.room_code()
		if code == "":
			status.text = "Making a room..."
		else:
			status.text = "ROOM CODE: %s\nFriends pick Play Online and type it\nPlayers: %s" % [code, ", ".join(names)]
			_button("Start (%d player%s)" % [names.size(), "" if names.size() == 1 else "s"], Game.net.start_session)
	elif Game.net.is_host():
		var addr: String = Game.net.lan_address()
		status.text = "Hosting on this Wi-Fi. Players: %s\nOthers pick \"Join a Wi-Fi Game\"%s" % [", ".join(names),
			(" (address: %s)" % addr) if addr != "" else ""]
		_button("Start (%d player%s)" % [names.size(), "" if names.size() == 1 else "s"], Game.net.start_session)
	else:
		status.text = "Joined! Players: %s\nWaiting for the host to start..." % ", ".join(names)
	_button("Leave", func():
		Game.net.leave()
		_show_main())
